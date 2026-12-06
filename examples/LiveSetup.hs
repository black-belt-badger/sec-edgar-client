{-# LANGUAGE OverloadedStrings #-}

module LiveSetup (openConfiguredClient) where

import qualified Data.Text as Text
import Data.Text.Encoding (encodeUtf8)
import System.Environment (lookupEnv)
import qualified SEC.Edgar.Client as Client

openConfiguredClient :: IO (Either String Client.Client)
openConfiguredClient = do
  configured <- lookupEnv "SEC_USER_AGENT"
  case configured of
    Nothing -> pure (Left "Set SEC_USER_AGENT to your organization and contact email.")
    Just value -> do
      opened <- Client.newClient (encodeUtf8 (Text.pack value))
      pure $ case opened of
        Left _ -> Left "Could not initialize the SEC client. Check the identifying User-Agent."
        Right client -> Right client
