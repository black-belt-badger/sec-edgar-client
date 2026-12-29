{-# LANGUAGE CPP #-}

module Main (main) where

import Control.Exception (bracket, finally)
import Control.Monad (forM_, unless, when)
import qualified Data.ByteString as Bytes
import Data.List (isInfixOf, isPrefixOf, isSuffixOf)
import System.Directory
import System.Environment (getArgs, getEnv, lookupEnv, setEnv, unsetEnv)
import System.Exit (ExitCode(..), die, exitSuccess)
import System.FilePath
import System.IO (BufferMode(NoBuffering), IOMode(WriteMode), hClose, hSetBuffering, readFile', withBinaryFile)
import System.Posix.Temp (mkdtemp)
import System.Process
  ( CreateProcess(std_err, std_out), StdStream(UseHandle), callProcess, createPipe, proc
  , readProcess, readProcessWithExitCode, waitForProcess, withCreateProcess
  )

main :: IO ()
main = do
  root <- canonicalizePath (takeDirectory __FILE__ </> "..")
  setCurrentDirectory root
  setEnv "GHC_ENVIRONMENT" "-"
  mapM_ unsetEnv ["GHC_PACKAGE_PATH", "STACK_YAML", "TAR_OPTIONS", "GZIP"]
  args <- getArgs
  let guardOnly = args == ["--python-guard"]
  version <- case args of
    [] -> pure "9.10.3"
    ["--python-guard"] -> pure "9.10.3"
    [v] | v `elem` supported -> pure v
    _ -> die ("Usage: runghc ci/Verify.hs [--python-guard | " ++ unwords supported ++ "]")
  forM_ [("ghc", version), ("stack", "3.11.1"), ("cabal", "3.16.1.0")] $ \(tool, wanted) -> do
    actual <- output tool ["--numeric-version"]
    require (actual == wanted) ("Expected " ++ tool ++ " " ++ wanted ++ ", found " ++ actual)
  hpack <- output "stack" ["--hpack-numeric-version"]
  require (hpack == "0.39.6") ("Expected bundled Hpack 0.39.6, found " ++ hpack)
  revision <- output "git" ["rev-parse", "HEAD"]
  expected <- lookupEnv "EXPECTED_SHA"
  forM_ expected $ \sha -> do
    require (sha == revision) ("Expected Git revision " ++ sha ++ ", found " ++ revision)
    dirty <- output "git" ["status", "--porcelain"]
    require (null dirty) "Exact revision verification requires a clean checkout"
  let project = root </> if version == "9.10.3" then "stack.yaml" else "ci/stack" </> version <.> "yaml"
      stack = callProcess "stack" . (stackArgs project ++)
      workDir = root </> ".stack-work/verification"
  putStrLn ("Verifying " ++ package ++ " at " ++ revision ++ " with GHC " ++ version)
  createDirectoryIfMissing True workDir
  work <- mkdtemp (workDir </> version ++ "-")
  putStrLn ("Verification artifacts in " ++ work)

  let cabalFile = package <.> "cabal"
  manifest <- Bytes.readFile cabalFile
  -- Stack runs its pinned Hpack with --hpack-force before creating the archive.
  let stackDir = work </> "stack"
      cabalDir = work </> "cabal"
  mapM_ createDirectory [stackDir, cabalDir]
  stack ["--hpack-force", "sdist", "--tar-dir", stackDir]
  generated <- Bytes.readFile cabalFile
  require (generated == manifest) ("Regenerate " ++ cabalFile ++ " with Hpack 0.39.6")
  callProcess "cabal" ["check"]
  unless guardOnly $
    callProcess "python3" ["-B", "ci/check-filing-plan.py", "--self-test"]
  callProcess "cabal" ["sdist", "--output-directory=" ++ cabalDir]
  expectedFiles <- map (dropDotSlash . normalise) . lines <$> output "cabal" ["sdist", "--list-only"]
  let inventory = work </> "expected-files.txt"
  writeFile inventory (unlines expectedFiles)
  cabalArchive <- oneArchive cabalDir
  stackArchive <- oneArchive stackDir
  let archiveChecker = work </> "review-archive"
  stack ["exec", "--package", "zlib", "--", "ghc", "--make", "-Wall", "-Wcompat", "-Werror",
         "-package=zlib", "-ici", "-outputdir", work </> "archive-checker-objects",
         "-o", archiveChecker, "ci/ReviewArchive.hs"]
  let archives = [stackArchive, cabalArchive]
      top = dropExtension . dropExtension . takeFileName
  forM_ archives $ \archive -> do
    let name = top archive
        staged = takeDirectory archive </> "staged"
    require ((package ++ "-") `isPrefixOf` name) ("Unexpected archive name " ++ archive)
    callProcess "sha256sum" [archive]
    callProcess archiveChecker ["--check-source", root, name, inventory, archive, staged]
  when (version == "9.10.3") $
    callProcess "runghc" ["ci/PythonGuard.hs", work, cabalArchive, stackArchive]
  when guardOnly exitSuccess
  callProcess archiveChecker ["--self-test"]
  verifyArchiveReads root archiveChecker inventory cabalArchive
  stack testArgs
  config <- lines <$> readFile project
  let packagePath = if version == "9.10.3" then "." else "../.."
      packageEntry = "  - " ++ packagePath
  require (length (filter (== packageEntry) config) == 1) "Unexpected Stack project package path"
  forM_ archives $ \archive -> do
    let dir = takeDirectory archive
        name = top archive
        staged = dir </> "staged"
        src = staged </> name
        archiveProject = dir </> "stack.yaml"
        unpackedStack = callProcess "stack" . (stackArgs archiveProject ++)
        askStack = output "stack" . (stackArgs archiveProject ++)
    writeFile archiveProject (unlines [if line == packageEntry then "  - staged/" ++ name else line | line <- config])
    copyFile (project ++ ".lock") (archiveProject ++ ".lock")
    withCurrentDirectory dir $ unpackedStack testArgs
    docs <- askStack ["--haddock", "--no-haddock-deps", "--no-haddock-hyperlink-source", "path", "--local-doc-root"]
    documented <- doesFileExist (docs </> name </> "index.html")
    require documented ("Missing Haddock for " ++ name ++ " under " ++ docs)
    snapshotDB <- askStack ["path", "--snapshot-pkg-db"]
    installedDB <- askStack ["path", "--local-pkg-db"]
    installRoot <- askStack ["path", "--local-install-root"]
    verifyConsumer dir src snapshotDB installedDB installRoot
  putStrLn ("Verified both archive consumers at Git revision " ++ revision)

oneArchive :: FilePath -> IO FilePath
oneArchive dir = do
  archives <- filter (".tar.gz" `isSuffixOf`) <$> listDirectory dir
  case archives of
    [name] -> pure (dir </> name)
    _ -> die ("Expected one source archive in " ++ dir)

-- Build the shared harness with its own compiler, independently of the
-- matrix compiler used to review the candidate package and its archives.
verifyArchiveReads :: FilePath -> FilePath -> FilePath -> FilePath -> IO ()
verifyArchiveReads root reviewer inventory archive = do
  path <- getEnv "PATH"
  compilerBin <- lookupEnv "SEC_EDGAR_VERIFY_TOOLS_GHC_BIN"
  let toolsPath = maybe path (\bin -> bin ++ [searchPathSeparator] ++ path) compilerBin
      project = root </> "ci/archive-read/stack.yaml"
      tools = callProcess "env" . (["PATH=" ++ toolsPath, "stack"] ++) . (stackArgs project ++)
      top = dropExtension (dropExtension (takeFileName archive))
  tools ["build", "archive-read-check"]
  tools ["exec", "check-archive-reads", "--", reviewer, root, top, inventory, archive]

supported :: [String]
supported = ["9.2.8", "9.4.8", "9.6.7", "9.8.4", "9.10.3", "9.12.4"]

package :: String
package = "sec-edgar-client"

stackArgs :: FilePath -> [String]
stackArgs project = ["--stack-yaml", project, "--system-ghc", "--no-install-ghc", "--lock-file", "error-on-write"]

testArgs :: [String]
testArgs = ["test", "--run-tests", "--rerun-tests", "--haddock", "--no-haddock-deps", "--no-haddock-hyperlink-source",
            "--ghc-options=-Wall -Wcompat -Werror", "--ta", "--seed=9124"]

output :: FilePath -> [String] -> IO String
output cmd args = dropWhileEndNewline <$> readProcess cmd args ""
  where dropWhileEndNewline = reverse . dropWhile (== '\n') . reverse

require :: Bool -> String -> IO ()
require ok message = unless ok (fail message)

dropDotSlash :: FilePath -> FilePath
dropDotSlash ('.':'/':rest) = rest
dropDotSlash path = path

verifyConsumer :: FilePath -> FilePath -> FilePath -> FilePath -> FilePath -> IO ()
verifyConsumer dir source snapshotDB installedDB installRoot = do
  let registered field = words <$> output "ghc-pkg"
        ["--no-user-package-db", "--package-db=" ++ installedDB, "field", package, field, "--simple-output"]
  unitIds <- registered "id"
  publicUnit <- case unitIds of
    [unitId] -> pure unitId
    _ -> fail ("Expected one installed public Client library, found " ++ show unitIds)
  exposed <- registered "exposed-modules"
  require (exposed == ["SEC.Edgar.Client"]) ("Unexpected Client exports: " ++ show exposed)
  let consumer = dir </> "consumer"
      ghcArgs = ["-package-env", "-", "-clear-package-db", "-global-package-db", "-hide-all-packages", "-i",
                 "-package-db", snapshotDB, "-package-db", installedDB]
      -- Name-based lookup can select the private sublibrary on older GHCs.
      enabled = ["-package-id", publicUnit] ++ concatMap (\name -> ["-package", name])
        ["base", "sec-edgar-api", "bytestring", "http-types", "text"]
  verifyTutorial dir (installRoot </> "bin/edgar-tutorials")
  createDirectory consumer
  copyFile (source </> "ci/Consumer.hs") (consumer </> "Main.hs")
  withCurrentDirectory consumer $ do
    callProcess "ghc" (ghcArgs ++ enabled ++ ["-Wall", "-Wcompat", "-Werror",
      "--make", "Main.hs", "-outputdir", "objects", "-o", "consume"])
    callProcess "./consume" [source </> "examples/responses/company_tickers.json"]
    writeFile "Hidden.hs" "module Hidden where\nimport SEC.Edgar.Client.Internal ()\n"
    (code, out, err) <- readProcessWithExitCode "ghc" (ghcArgs ++ enabled ++ ["-fno-code", "Hidden.hs"]) ""
    require (code /= ExitSuccess && all (`isInfixOf` err) ["hidden", "SEC.Edgar.Client.Internal"]) (out ++ err)

verifyTutorial :: FilePath -> FilePath -> IO ()
verifyTutorial dir tutorial = do
  callProcess tutorial []
  let diagnostic = dir </> "tutorial-stderr.txt"
      run sink command = withBinaryFile diagnostic WriteMode $ \errors ->
        withCreateProcess command {std_out = UseHandle sink, std_err = UseHandle errors} $
          \_ _ _ child -> waitForProcess child
      refused sink = do
        code <- run sink (proc tutorial [])
        message <- readFile' diagnostic
        require (code == ExitFailure 1 && "stdout" `isInfixOf` message)
          ("Expected edgar-tutorials to report refused stdout, got " ++ show code ++ " and " ++ show message)
      withPipe = bracket createPipe (\(reader, writer) -> hClose reader `finally` hClose writer)
  withBinaryFile "/dev/full" WriteMode refused
  withPipe $ \(reader, writer) -> hClose reader >> refused writer
  -- Keep the reader open but idle. A retry of a buffered write at shutdown
  -- would require the watchdog's SIGKILL instead of exiting on SIGINT.
  withPipe $ \(_, writer) -> do
    hSetBuffering writer NoBuffering
    let chunk = Bytes.replicate 65536 0
        fill = do
          remaining <- Bytes.hPutNonBlocking writer chunk
          unless (Bytes.length remaining == Bytes.length chunk) fill
    fill
    code <- run writer (proc "timeout" ["--preserve-status", "--signal=INT", "--kill-after=3s", "1s", tutorial])
    require (code == ExitFailure 130) ("Expected Ctrl-C to stop the blocked tutorial, got " ++ show code)
