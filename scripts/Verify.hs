{-# LANGUAGE CPP #-}

module Main (main) where

import Control.Exception (try)
import Control.Monad (forM_, unless, when)
import qualified Data.ByteString as Bytes
import qualified Data.ByteString.Char8 as ASCII
import Data.List (isInfixOf, isPrefixOf, isSuffixOf, sort)
import Numeric (readOct)
import System.Directory
import System.Environment (getArgs, lookupEnv, setEnv, unsetEnv)
import System.Exit (ExitCode(..), die)
import System.FilePath
import System.IO (IOMode(..), hFileSize, hSeek, hTell, SeekMode(..), withBinaryFile)
import System.Posix.Temp (mkdtemp)
import System.Process (callProcess, readProcess, readProcessWithExitCode, createProcess, proc, waitForProcess, StdStream(..), std_out)

main :: IO ()
main = do
  root <- canonicalizePath (takeDirectory __FILE__ </> "..")
  setCurrentDirectory root
  setEnv "GHC_ENVIRONMENT" "-"
  mapM_ unsetEnv ["GHC_PACKAGE_PATH", "STACK_YAML", "TAR_OPTIONS", "GZIP"]
  args <- getArgs
  version <- case args of
    [] -> pure "9.10.3"
    [v] | v `elem` supported -> pure v
    _ -> die ("Usage: runghc scripts/Verify.hs [" ++ unwords supported ++ "]")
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
  stack ["--hpack-force", "sdist", "--ignore-check", "--tar-dir", stackDir]
  generated <- Bytes.readFile cabalFile
  require (generated == manifest) ("Regenerate " ++ cabalFile ++ " with Hpack 0.39.6")
  callProcess "cabal" ["sdist", "--output-directory=" ++ cabalDir]
  expectedFiles <- map (dropDotSlash . normalise) . lines <$> output "cabal" ["sdist", "--list-only"]
  stack testArgs
  config <- lines <$> readFile project
  let packagePath = if version == "9.10.3" then "." else "../.."
      packageEntry = "  - " ++ packagePath
  require (length (filter (== packageEntry) config) == 1) "Unexpected Stack project package path"
  forM_ [stackDir, cabalDir] $ \dir -> do
    archives <- filter (".tar.gz" `isSuffixOf`) <$> listDirectory dir
    archive <- case archives of
      [name] -> pure (dir </> name)
      _ -> die ("Expected one source archive in " ++ dir)
    let name = dropExtension (dropExtension (takeFileName archive))
        src = dir </> name
        archiveProject = dir </> "stack.yaml"
        unpackedStack = callProcess "stack" . (stackArgs archiveProject ++)
        askStack = output "stack" . (stackArgs archiveProject ++)
    require ((package ++ "-") `isPrefixOf` name) ("Unexpected archive name " ++ archive)
    callProcess "sha256sum" [archive]
    unpackArchive archive name expectedFiles dir
    forM_ expectedFiles $ \file -> callProcess "cmp" [root </> file, src </> file]
    when (dir == stackDir) (checkDamagedArchives work archive name expectedFiles)
    writeFile archiveProject (unlines [if line == packageEntry then "  - " ++ name else line | line <- config])
    copyFile (project ++ ".lock") (archiveProject ++ ".lock")
    withCurrentDirectory dir $ unpackedStack testArgs
    docs <- askStack ["--haddock", "--no-haddock-deps", "--no-haddock-hyperlink-source", "path", "--local-doc-root"]
    documented <- doesFileExist (docs </> name </> "index.html")
    require documented ("Missing Haddock for " ++ name ++ " under " ++ docs)
    snapshotDB <- askStack ["path", "--snapshot-pkg-db"]
    installedDB <- askStack ["path", "--local-pkg-db"]
    installRoot <- askStack ["path", "--local-install-root"]
    verifyConsumer dir src [snapshotDB, installedDB] installRoot
  putStrLn ("Verified both archive consumers at Git revision " ++ revision)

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

-- GNU tar validates headers and member types. Check the full gzip stream and
-- walk tar blocks separately because tar can list archives with absent trailers.
unpackArchive :: FilePath -> FilePath -> [FilePath] -> FilePath -> IO ()
unpackArchive archive top expectedFiles destination = do
  let raw = destination </> "archive.tar"
  decompress archive raw
  _ <- checkTarEnd raw
  names <- map dropTrailingPathSeparator . lines <$> output "tar" ["-tf", raw]
  kinds <- map (take 1) . lines <$> output "tar" ["-tvf", raw]
  let files = [name | (name, "-") <- zip names kinds]
      expected = map (top </>) expectedFiles
      directories = top : concatMap (init . scanl1 (</>) . splitDirectories) expected
  require (length names == length kinds && sort files == sort expected &&
           all (validMember expected directories) (zip names kinds) &&
           length names == length (unique (sort names))) ("Unexpected archive members in " ++ archive)
  callProcess "tar" ["-xf", raw, "-C", destination, "--no-same-owner", "--no-same-permissions"]
  removeFile raw
  where
    validMember files _ (name, "-") = name `elem` files
    validMember _ dirs (name, "d") = name `elem` dirs
    validMember _ _ _ = False
    unique (x:y:rest) | x == y = unique (y:rest)
    unique (x:rest) = x : unique rest
    unique [] = []

decompress :: FilePath -> FilePath -> IO ()
decompress archive raw = withBinaryFile raw WriteMode $ \handle -> do
  (_, _, _, child) <- createProcess (proc "gzip" ["-cd", "--", archive]) { std_out = UseHandle handle }
  code <- waitForProcess child
  require (code == ExitSuccess) ("Invalid gzip stream in " ++ archive)

checkTarEnd :: FilePath -> IO Integer
checkTarEnd raw = withBinaryFile raw ReadMode $ \handle -> do
  size <- hFileSize handle
  let block = 512
      zero = Bytes.replicate block 0
      readBlock = Bytes.hGet handle block
      validateTail remaining
        | remaining == 0 = pure ()
        | otherwise = do
            bytes <- readBlock
            require (bytes == zero) "Unexpected data after tar end marker"
            validateTail (remaining - fromIntegral block)
      walk remaining = do
        require (remaining >= fromIntegral block) "Missing tar end marker"
        header <- readBlock
        if header == zero
          then do
            require (remaining >= 2 * fromIntegral block) "Missing tar end marker"
            firstEnd <- hTell handle
            validateTail (remaining - fromIntegral block)
            pure firstEnd
          else do
            let field = ASCII.unpack (Bytes.take 12 (Bytes.drop 124 header))
            case readOct (dropWhile (== ' ') field) of
              [(n, suffix)] | not (null suffix) && all (`elem` ['\0', ' ']) suffix -> do
                let payload = ((n + 511) `div` 512) * 512
                require (payload <= remaining - 512) "Truncated tar member"
                hSeek handle RelativeSeek payload
                walk (remaining - 512 - payload)
              _ -> fail "Invalid tar member size"
  require (size `mod` fromIntegral block == 0) "Incomplete tar block"
  walk size

checkDamagedArchives :: FilePath -> FilePath -> FilePath -> [FilePath] -> IO ()
checkDamagedArchives work archive top expectedFiles = do
  let fixtureDir = work </> "archive-fixtures"
      gzipPath = fixtureDir </> "bad.tar.gz"
      raw = fixtureDir </> "valid.tar"
  createDirectory fixtureDir
  original <- Bytes.readFile archive
  let crc = Bytes.length original - 8
      (payload, trailer) = Bytes.splitAt crc original
      badCrc = payload <> Bytes.cons (Bytes.head trailer + 1) (Bytes.tail trailer)
  decompress archive raw
  tarBytes <- Bytes.readFile raw
  -- Strip end padding and leave exactly one zero block after the last member.
  -- Locate the end using member sizes so a file that ends in zeros stays intact.
  firstEnd <- checkTarEnd raw
  let tarWithoutSecondEnd = Bytes.take (fromIntegral firstEnd) tarBytes
  forM_ [("crc", badCrc), ("trailer", payload)] $ \(label, damaged) -> do
    Bytes.writeFile gzipPath damaged
    reject label "Invalid gzip stream" gzipPath
  Bytes.writeFile (fixtureDir </> "bad.tar") tarWithoutSecondEnd
  withBinaryFile gzipPath WriteMode $ \handle -> do
    (_, _, _, child) <- createProcess (proc "gzip" ["-c", "--", fixtureDir </> "bad.tar"]) { std_out = UseHandle handle }
    waitForProcess child >>= \code -> require (code == ExitSuccess) "Could not compress tar fixture"
  reject "tar-end" "Missing tar end marker" gzipPath
  putStrLn "Rejected corrupt gzip checksum, missing gzip trailer and missing second tar end block"
  where
    reject label diagnostic damaged = do
      let destination = work </> "archive-fixtures" </> label
      createDirectory destination
      result <- try (unpackArchive damaged top expectedFiles destination) :: IO (Either IOError ())
      case result of
        Left err -> require (diagnostic `isInfixOf` show err) (show err)
        Right () -> fail ("Accepted damaged " ++ label ++ " archive")
      extracted <- doesPathExist (destination </> top)
      require (not extracted) ("Extracted damaged " ++ label ++ " archive")

verifyConsumer :: FilePath -> FilePath -> [FilePath] -> FilePath -> IO ()
verifyConsumer dir source dbs installRoot = do
  let consumer = dir </> "consumer"
      ghcArgs = ["-package-env", "-", "-clear-package-db", "-global-package-db", "-hide-all-packages", "-i"]
        ++ concatMap (\db -> ["-package-db", db]) dbs
      enabled = concatMap (\name -> ["-package", name])
        ["base", package, "sec-edgar-api", "bytestring", "http-types", "text"]
  callProcess (installRoot </> "bin/edgar-tutorials") []
  createDirectory consumer
  copyFile (source </> "scripts/Consumer.hs") (consumer </> "Main.hs")
  withCurrentDirectory consumer $ do
    callProcess "ghc" (ghcArgs ++ enabled ++ ["-Wall", "-Wcompat", "-Werror",
      "--make", "Main.hs", "-outputdir", "objects", "-o", "consume"])
    callProcess "./consume" [source </> "examples/responses/company_tickers.json"]
    writeFile "Hidden.hs" "module Hidden where\nimport SEC.Edgar.Client.Internal ()\n"
    (code, out, err) <- readProcessWithExitCode "ghc" (ghcArgs ++ enabled ++ ["-fno-code", "Hidden.hs"]) ""
    require (code /= ExitSuccess && all (`isInfixOf` err) ["hidden", "SEC.Edgar.Client.Internal"]) (out ++ err)
