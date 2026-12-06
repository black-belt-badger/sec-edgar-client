{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (forM)
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text.IO as Text
import Network.HTTP.Types.Status (status200, status429)
import System.Exit (die)
import SEC.Edgar.Client (execute)
import SEC.Edgar.Client.Internal (clientWithTransport)
import SEC.Edgar.Operations (Frame(frameRows), Issuer(issuerCik), TickerMatch(..), frameCik,
                             parseFramePeriod, prepareTickerTable)
import CompanyConcept (assetsAtYearEnd)
import CompanyFacts (catalogue, companyMeasures, income2024, shares2024)
import Failures (callerMessage)
import Frames (assetsFrame, comparison, sourceFiling)
import LatestAnnual (FilingLookup(..), latestAnnual, reportLines)
import RecordedSession
import TickerLookup (watchlist)

main :: IO ()
main = do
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
