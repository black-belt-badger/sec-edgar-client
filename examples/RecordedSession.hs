{-# LANGUAGE OverloadedStrings #-}

module RecordedSession
  ( Route(..)
  , tickerRoute, submissionsRoute, conceptRoute, factsRoute, frameRoute
  , recentEightKRoute, primaryEightKRoute
  , fixture, exampleIdentity, virtualClock, replay
  ) where

import Data.ByteString (ByteString)
import qualified Data.ByteString.Lazy as Lazy
import Data.IORef (atomicModifyIORef', modifyIORef', newIORef, readIORef)
import Data.Word (Word64)
import Network.HTTP.Client (host, method, path, port, queryString, redirectCount, requestHeaders, secure)
import Network.HTTP.Types.Header (hUserAgent)
import Network.HTTP.Types.Status (Status)
import Paths_sec_edgar_client (getDataFileName)
import SEC.Edgar.Client.Internal (Clock(..), Transport)

data Route = Route ByteString ByteString FilePath
  deriving (Eq, Show)

tickerRoute, submissionsRoute, conceptRoute, factsRoute, frameRoute :: Route
tickerRoute = Route "www.sec.gov" "/files/company_tickers.json" "company_tickers.json"
submissionsRoute = Route "data.sec.gov" "/submissions/CIK0000829224.json" "submissions.json"
conceptRoute = Route "data.sec.gov" "/api/xbrl/companyconcept/CIK0000829224/us-gaap/Assets.json" "companyconcept.json"
factsRoute = Route "data.sec.gov" "/api/xbrl/companyfacts/CIK0000829224.json" "companyfacts.json"
frameRoute = Route "data.sec.gov" "/api/xbrl/frames/us-gaap/Assets/USD/CY2024Q3I.json" "frames.json"

recentEightKRoute, primaryEightKRoute :: Route
recentEightKRoute = Route "data.sec.gov" "/submissions/CIK0000829224.json" "recent-eight-k.json"
primaryEightKRoute = Route "www.sec.gov" "/Archives/edgar/data/829224/000000000126000001/sample.htm" "primary-eight-k.htm"

fixture :: Route -> IO Lazy.ByteString
fixture (Route _ _ file) = getDataFileName ("examples/responses/" ++ file) >>= Lazy.readFile

exampleIdentity :: ByteString
exampleIdentity = "EDGAR tutorial fixture runner"

virtualClock :: IO Clock
virtualClock = do
  time <- newIORef 0
  pure (Clock (readIORef time) (modifyIORef' time . flip (+)))

-- | Consume the exact script, rejecting an extra or out-of-order request.
replay :: Clock -> [(Route, (Status, Lazy.ByteString))] -> IO (Transport, IO [Word64])
replay clock script = do
  remaining <- newIORef script
  starts <- newIORef []
  let send :: Transport
      send request started = do
        next <- atomicModifyIORef' remaining $ \pending -> case pending of
          [] -> ([], Nothing)
          entry : rest -> (rest, Just entry)
        case next of
          Just (Route destination route _, response)
            | method request == "GET"
            , secure request && port request == 443
            , redirectCount request == 0
            , host request == destination && path request == route && queryString request == ""
            , [exampleIdentity] == [value | (name, value) <- requestHeaders request, name == hUserAgent] -> do
                now <- monotonicTime clock
                modifyIORef' starts (now :)
                started
                pure response
          _ -> fail ("Unexpected recorded request: " ++ show (method request, host request, path request))
      finish = do
        pending <- readIORef remaining
        case pending of
          [] -> reverse <$> readIORef starts
          _ -> fail ("Missing recorded requests: " ++ show (map fst pending))
  pure (send, finish)
