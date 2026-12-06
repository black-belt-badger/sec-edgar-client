module Main (main) where

import SEC.Edgar.Client ()
import Test.Hspec (describe, hspec, it, shouldReturn)

main :: IO ()
main = hspec $ describe "package bootstrap" $
  it "links a consumer of the exposed client module" $
    pure () `shouldReturn` ()
