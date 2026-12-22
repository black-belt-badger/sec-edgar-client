{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import qualified Data.ByteString.Lazy as Bytes
import Data.List (find)
import Data.Maybe (isJust)
import Network.HTTP.Types.Status (Status, status200, status503, statusCode)
import SEC.Edgar (Filing, accession, documentUrl, form, parseCik)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations (Operation, OperationError(..), interpretResponse, prepareSubmissions)
import System.Environment (getArgs)

firstReadable :: Operation [Filing] -> Status -> Bytes.ByteString
              -> Either OperationError (Maybe Filing)
firstReadable submissions status body =
  find (\filing -> form filing == "8-K" && isJust (documentUrl filing))
    <$> interpretResponse submissions status body

main :: IO ()
main = do
  [recentFile, documentFile, annualFile] <- getArgs
  cik <- maybe (fail "Invalid fixture CIK") pure (parseCik "829224")
  let submissions = prepareSubmissions cik
  recent <- Bytes.readFile recentFile
  annual <- Bytes.readFile annualFile

  -- Match the selected archive URL to its recorded body.
  case firstReadable submissions status200 recent of
    Right (Just filing)
      | documentUrl filing ==
          Just "https://www.sec.gov/Archives/edgar/data/829224/000000000126000001/sample.htm" -> do
          document <- Bytes.readFile documentFile
          putStrLn ("Read " ++ show (Bytes.length document) ++ " fixture bytes")
    other -> fail ("Unexpected filing selection: " ++ show other)

  case firstReadable submissions status200 annual of
    Right Nothing -> putStrLn "No readable 8-K"
    other -> fail ("Expected no readable 8-K: " ++ show other)

  case firstReadable submissions status503 "<html>try again</html>" of
    Left (UnsuccessfulStatus status) -> putStrLn ("Recorded HTTP " ++ show (statusCode status))
    other -> fail ("Expected an unsuccessful status: " ++ show other)

  -- Exercise the Client's no-request path using a filing with an empty document.
  filings <- either (fail . show) pure (interpretResponse submissions status200 recent)
  case find ((== "0000000001-26-000003") . accession) filings of
    Just filing | documentUrl filing == Nothing -> do
      client <- Client.newClient "Example Organization contact@example.invalid"
        >>= either (fail . show) pure
      result <- Client.readPrimaryDocument client filing
      case result of
        Right Nothing -> putStrLn "Missing primary document: no archive request"
        other -> fail ("Expected a missing primary document: " ++ show other)
    _ -> fail "Expected an 8-K with no primary document"
