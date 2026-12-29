{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (forM, unless)
import qualified Data.ByteString.Lazy as Bytes
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text.IO as Text
import Network.HTTP.Types.Status (status200, status403, status429)
import System.Exit (die)
import System.IO (BufferMode(NoBuffering), hFlush, hIsTerminalDevice, hSetBuffering, stdout)
import System.IO.Error (catchIOError, ioeGetHandle)
import SEC.Edgar (parseCik)
import SEC.Edgar.Client (ClientError(ResponseError), execute)
import SEC.Edgar.Client.Internal (clientWithTransport)
import SEC.Edgar.Operations (Frame(frameRows), Issuer(issuerCik), OperationError(UnsuccessfulStatus), TickerMatch(..), frameCik,
                             parseFramePeriod, prepareTickerTable)
import CompanyConcept (assetsAtYearEnd)
import CompanyFacts (catalogue, companyMeasures, income2024, shares2024)
import Failures (callerMessage)
import FilingHistory (recordedHistory)
import Frames (assetsFrame, comparison, sourceFiling)
import LatestAnnual (FilingLookup(..), latestAnnual, reportLines)
import ReadFiling (firstEightK)
import RecordedSession
import TickerLookup (watchlist)

main :: IO ()
main = tutorial `catchIOError` reportFailure
  where
    -- The runtime treats an uncaught broken pipe as a successful exit.
    reportFailure err
      | ioeGetHandle err == Just stdout = die (show err)
      | otherwise = ioError err

tutorial :: IO ()
tutorial = do
  -- Avoid retrying a blocked pipe flush during shutdown after Ctrl-C.
  terminal <- hIsTerminalDevice stdout
  unless terminal (hSetBuffering stdout NoBuffering)
  readRecordedFiling
  recordedHistory
  putStrLn "\nLatest annual filing"
  replies <- forM [tickerRoute, submissionsRoute, tickerRoute, conceptRoute, factsRoute, frameRoute, submissionsRoute] $
    \route -> do
      body <- fixture route
      pure (route, (status200, body))
  clock <- virtualClock
  (send, finish) <- replay clock (replies ++ [(tickerRoute, (status429, "<html>slow down</html>"))])
  client <- clientWithTransport exampleIdentity clock send >>= either (die . callerMessage) pure
  report <- latestAnnual client "SBUX" >>= either (die . callerMessage) pure
  case report of
    AnnualReport filing -> mapM_ Text.putStrLn (reportLines filing)
    UnknownTicker -> die "SBUX was absent from the ticker table"
    ChooseIssuer issuers -> die ("Choose a CIK from " ++ show (map issuerCik (NonEmpty.toList issuers)))
    NoRecentAnnualReport -> die "No recent 10-K"

  putStrLn "\nTicker watchlist"
  matches <- watchlist client ["sbux", "GOOG", "GOOGL", "UNKNOWN"] >>= either (die . callerMessage) pure
  mapM_ print matches
  cik <- case lookup "sbux" matches of
    Just (UniqueMatch issuer) -> pure (issuerCik issuer)
    _ -> die "Expected a unique Starbucks CIK"

  putStrLn "\nAssets on 2024-09-29 in USD, with filing provenance"
  assetsAtYearEnd client cik >>= either (die . callerMessage) (mapM_ print)

  putStrLn "\nCompany Facts catalogue, net income and shares"
  facts <- companyMeasures client cik >>= either (die . callerMessage) pure
  print (catalogue facts)
  print (income2024 facts)
  print (shares2024 facts)

  putStrLn "\nAssets frame with measurement dates"
  period <- maybe (die "Invalid frame period") pure (parseFramePeriod "CY2024Q3I")
  frame <- assetsFrame client period >>= either (die . callerMessage) pure
  mapM_ print (comparison frame)
  putStrLn "Source filing for the Starbucks row"
  case filter ((== cik) . frameCik) (frameRows frame) of
    [row] -> do
      filing <- sourceFiling client row >>= either (die . callerMessage) pure
      maybe (die "Missing source filing") (mapM_ Text.putStrLn . reportLines) filing
    _ -> die "Expected one Starbucks frame row"

  putStrLn "\nRecorded HTTP failure"
  result <- execute client prepareTickerTable
  either (putStrLn . callerMessage) (const (die "Expected a failed request")) result
  putStrLn "\nVirtual transport starts in milliseconds"
  print . map (`div` 1000000) =<< finish
  hFlush stdout

readRecordedFiling :: IO ()
readRecordedFiling = do
  recent <- fixture recentEightKRoute
  document <- fixture primaryEightKRoute
  annualOnly <- fixture submissionsRoute
  clock <- virtualClock
  (send, finish) <- replay clock
    [ (recentEightKRoute, (status200, recent))
    , (primaryEightKRoute, (status200, document))
    , (submissionsRoute, (status200, annualOnly))
    , (recentEightKRoute, (status200, recent))
    , (primaryEightKRoute, (status403, "<html>denied</html>"))
    ]
  client <- clientWithTransport exampleIdentity clock send >>= either (die . callerMessage) pure
  cik <- maybe (die "Invalid fixture CIK") pure (parseCik "829224")
  putStrLn "Read the first available 8-K"
  success <- firstEightK client cik
  case success of
    Right (Just body) | body == document -> putStrLn ("Read " ++ show (Bytes.length body) ++ " bytes")
    other -> die ("Expected the recorded primary document, got " ++ show other)
  missing <- firstEightK client cik
  case missing of
    Right Nothing -> putStrLn "No readable 8-K"
    other -> die ("Expected no readable 8-K, got " ++ show other)
  denied <- firstEightK client cik
  case denied of
    Left err@(ResponseError (UnsuccessfulStatus status)) | status == status403 ->
      putStrLn (callerMessage err)
    other -> die ("Expected HTTP 403, got " ++ show other)
  _ <- finish
  pure ()
