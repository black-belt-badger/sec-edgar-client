{-# LANGUAGE CPP #-}

-- Keep the existing runghc entry point for archive review.
module Main (main) where

import System.Environment (getArgs)
import System.Exit (exitWith)
import System.FilePath ((</>), takeDirectory)
import System.Process (rawSystem)

main :: IO ()
main = do
  args <- getArgs
  exitWith =<< rawSystem "bash" ((takeDirectory __FILE__ </> "review-archive") : args)
