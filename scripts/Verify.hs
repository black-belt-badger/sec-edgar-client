{-# LANGUAGE CPP #-}

module Main (main) where

import System.Directory (setCurrentDirectory)
import System.Exit (exitWith)
import System.FilePath (takeDirectory, (</>))
import System.Process (rawSystem)

main :: IO ()
main = do
  setCurrentDirectory (takeDirectory __FILE__ </> "..")
  result <- rawSystem "stack"
    [ "--system-ghc", "--no-install-ghc", "--lock-file", "error-on-write"
    , "test", "--ghc-options=-Werror"
    ]
  exitWith result
