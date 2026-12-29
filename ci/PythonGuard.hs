module Main (main) where

import Control.Monad (unless)
import System.Directory (doesFileExist)
import System.Environment (getArgs, lookupEnv)
import System.Exit (die)
import System.FilePath ((</>))
import System.Process (callProcess, readProcess)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [work, cabal, stack] -> verify work cabal stack
    _ -> die "Usage: runghc ci/PythonGuard.hs WORK CABAL_SDIST STACK_SDIST"

verify :: FilePath -> FilePath -> FilePath -> IO ()
verify work cabal stack = do
  target <- lookupEnv "PYTHON_GUARD_BASE"
  ci <- lookupEnv "GITHUB_ACTIONS"
  base <- case target of
    Just sha | not (null sha) -> pure sha
    Nothing | ci /= Just "true" -> gitLine ["rev-parse", "HEAD"]
    _ -> die "Expected PYTHON_GUARD_BASE to identify the comparison commit"
  putStrLn ("Checking Python inventory against " ++ base)
  -- The only pre-policy base is the reviewed main tip. Local validation
  -- alone would let the adopting PR approve its own additions.
  mode <- if base == "9b86b1cd06f3aa89965686680adedcead46517c4"
    then do
      callProcess "git" ["--no-replace-objects", "cat-file", "-e", base ++ "^{commit}"]
      blob <- gitLine ["rev-parse", "--verify", ":.python-guard.jsonl"]
      unless (blob == "e5e97ff4107b3b0552dc9866619c8de53c70e678") $
        die "Initial Python policy differs from the reviewed .python-guard.jsonl"
      pure ["validate", "."]
    else pure ["check", ".", base]
  let plan = ["--stack-yaml", "ci/python-guard/stack.yaml", "--system-ghc",
              "--no-install-ghc", "--lock-file", "error-on-write"]
  snapshot <- readProcess "stack" (plan ++ ["path", "--snapshot-install-root"]) "" >>= oneLine
  let guard = snapshot </> "bin" </> "python-guard"
  -- Reuse only this locked snapshot's binary. Rebuilding an installed
  -- executable-only extra dependency can download the whole Hackage index.
  installed <- doesFileExist guard
  unless installed $ callProcess "stack" (plan ++ ["build", "--no-copy-bins", "python-guard"])
  observed <- readProcess guard (mode ++ archives cabal stack) ""
  writeFile (work </> "python-guard.jsonl") observed
  where
    gitLine args = readProcess "git" ("--no-replace-objects" : args) "" >>= oneLine

oneLine :: String -> IO String
oneLine value = case lines value of
  [x] | not (null x) -> pure x
  _ -> die "Expected one nonempty output line"

archives :: FilePath -> FilePath -> [String]
archives cabal stack = ["--archive", "cabal", cabal, "--archive", "stack", stack]
