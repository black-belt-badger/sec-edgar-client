{-# LANGUAGE OverloadedStrings #-}

module TickerLookup (watchlist) where

import Data.Text (Text)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

watchlist :: Client.Client -> [Text] -> IO (Either Client.ClientError [(Text, TickerMatch)])
watchlist client symbols = do
  result <- Client.execute client prepareTickerTable
  pure $ do
    table <- result
    pure [(symbol, lookupTicker symbol table) | symbol <- symbols]
