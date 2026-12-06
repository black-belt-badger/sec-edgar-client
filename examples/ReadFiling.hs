{-# LANGUAGE OverloadedStrings #-}

module ReadFiling (firstEightK) where

import qualified Data.ByteString.Lazy as Bytes
import Data.List (find)
import Data.Maybe (isJust)
import SEC.Edgar (Cik, documentUrl, form)
import qualified SEC.Edgar.Client as Client

firstEightK :: Client.Client -> Cik -> IO (Either Client.ClientError (Maybe Bytes.ByteString))
firstEightK client cik = do
  filings <- Client.recentFilings client cik
  case find readableEightK <$> filings of
    Left err -> pure (Left err)
    Right Nothing -> pure (Right Nothing)
    Right (Just filing) -> Client.readPrimaryDocument client filing
  where
    readableEightK filing = form filing == "8-K" && isJust (documentUrl filing)
