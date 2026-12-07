{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import qualified Data.ByteString.Lazy as Bytes
import Network.HTTP.Types.Status (status200)
import SEC.Edgar (renderCik)
import SEC.Edgar.Client (ClientError(InvalidIdentity), newClient)
import SEC.Edgar.Operations (Issuer(issuerCik), TickerMatch(UniqueMatch), interpretResponse, lookupTicker, prepareTickerTable)
import System.Environment (getArgs)

main :: IO ()
main = do
  [fixture] <- getArgs
  Left InvalidIdentity <- newClient ""
  bytes <- Bytes.readFile fixture
  table <- either (fail . show) pure (interpretResponse prepareTickerTable status200 bytes)
  UniqueMatch issuer <- pure (lookupTicker "SBUX" table)
  if renderCik (issuerCik issuer) == "0000829224"
    then putStrLn "Installed EDGAR libraries resolved SBUX and rejected a missing User-Agent offline"
    else fail "Unexpected SBUX CIK"
