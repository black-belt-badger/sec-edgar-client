{-# LANGUAGE OverloadedStrings #-}

module FilingHistory
  ( recordedHistory
  , historyRoot, firstFile, secondFile, shortFile, noHistory
  ) where

import Control.Monad (unless)
import qualified Data.ByteString.Lazy as Bytes
import qualified Data.Text.IO as Text
import Network.HTTP.Client (getUri)
import Network.HTTP.Types.Status (Status, status200, status404)
import SEC.Edgar (accession, documentUrl, form, parseCik, renderCik)
import SEC.Edgar.Client
  (Client, ClientError(ResponseError), HistoryError(..), filingHistory, recentFilings)
import SEC.Edgar.Client.Internal (clientWithTransport)
import SEC.Edgar.Operations (OperationError(..))
import System.Exit (die)
import RecordedSession

historyRoot, firstFile, secondFile, shortFile, noHistory :: Route
historyRoot = Route "data.sec.gov" "/submissions/CIK0000829224.json" "submissions-history.json"
firstFile = Route "data.sec.gov" "/submissions/CIK0000829224-submissions-001.json" "CIK0000829224-submissions-001.json"
secondFile = Route "data.sec.gov" "/submissions/CIK0000829224-submissions-002.json" "CIK0000829224-submissions-002.json"
shortFile = Route "data.sec.gov" "/submissions/CIK0000829224-submissions-002.json" "submissions-history-short.json"
noHistory = Route "data.sec.gov" "/submissions/CIK0000000123.json" "submissions-no-history.json"

recordedHistory :: IO ()
recordedHistory = do
  Just cik <- pure (parseCik "829224")
  root <- fixture historyRoot
  first <- fixture firstFile
  second <- fixture secondFile
  short <- fixture shortFile
  let target = "0000829224-20-000001"
      recentNumbers = ["0000829224-25-000114", "0000829224-24-000057"]
      index = (historyRoot, (status200, root))
      history reply = run [index, (firstFile, (status200, first)), (secondFile, reply)]
                          (\client -> filingHistory client cik)
  putStrLn "\nRecent filings"
  recent <- run [index] (\client -> recentFilings client cik) >>= either (die . show) pure
  unless (map accession recent == recentNumbers && target `notElem` map accession recent)
    (die "Expected a recent-only miss")
  Text.putStrLn ("Missing from recent rows: " <> target)

  Text.putStrLn ("\nFiling history for CIK " <> renderCik cik)
  rows <- history (status200, second) >>= either (die . show) pure
  unless (map accession rows == recentNumbers ++ ["0000829224-23-000001", "0000000123-20-000002", target])
    (die "Unexpected filing history")
  -- The accession prefix on the amendment differs from the issuer CIK.
  case filter ((== "10-K/A") . form) rows of
    [row] | documentUrl row == Just "https://www.sec.gov/Archives/edgar/data/829224/000000012320000002/amended.htm" -> pure ()
    _ -> die "Expected the amendment under issuer 829224"
  mapM_ (Text.putStrLn . accession) rows

  putStrLn "\nNo advertised files"
  Just other <- pure (parseCik "123")
  emptyIndex <- fixture noHistory
  single <- run [(noHistory, (status200, emptyIndex))] (\client -> filingHistory client other)
  case single of
    Right [row] | accession row == "0000000123-26-000001" -> Text.putStrLn (accession row)
    _ -> die "Expected only the recent filing"

  putStrLn "\nIncomplete history"
  missing <- history (status404, "not found")
  case missing of
    Left (HistoricalFileError name (ResponseError (UnsuccessfulStatus status)))
      | name == "CIK0000829224-submissions-002.json", status == status404 ->
          Text.putStrLn (name <> ": HTTP 404")
    _ -> die "Expected file 002 to be unavailable"
  malformed <- history (status200, short)
  case malformed of
    Left (HistoricalFileError name (ResponseError (InvalidPayload _)))
      | name == "CIK0000829224-submissions-002.json" ->
          Text.putStrLn (name <> ": invalid payload (unequal column lengths)")
    _ -> die "Expected malformed file 002 to fail"

run :: [(Route, (Status, Bytes.ByteString))] -> (Client -> IO a) -> IO a
run script action = do
  clock <- virtualClock
  (send, finish) <- replay clock script
  let traceGet request started = do
        putStrLn ("GET " ++ show (getUri request))
        send request started
  client <- clientWithTransport exampleIdentity clock traceGet >>= either (die . show) pure
  result <- action client
  _ <- finish
  pure result
