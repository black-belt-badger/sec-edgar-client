module BootstrapSpec (spec) where

import SEC.Edgar.Client ()
import Test.Hspec (Spec, describe, it, shouldReturn)

spec :: Spec
spec = describe "package bootstrap" $
  it "links a consumer of the exposed client module" $
    pure () `shouldReturn` ()
