{-# LANGUAGE CPP #-}

-- Compatibility entry point for callers using the scripts/ layout.
module Main (main) where

import System.Environment (getArgs)
import System.Exit (exitWith)
import System.FilePath ((</>), takeDirectory)
import System.Process (rawSystem)

main :: IO ()
main = do
  args <- getArgs
  let ci = takeDirectory __FILE__ </> ".." </> "ci"
  exitWith =<< rawSystem "runghc" (["-package=zlib", "-i" ++ ci, ci </> "ReviewArchive.hs"] ++ args)
