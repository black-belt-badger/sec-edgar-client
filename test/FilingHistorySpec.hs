{-# LANGUAGE OverloadedStrings #-}

module FilingHistorySpec (spec) where

import Control.Concurrent (newEmptyMVar, putMVar, takeMVar)
import Control.Concurrent.Async (AsyncCancelled(..), cancel, waitCatch, withAsync)
import Control.Exception (fromException, throwIO)
import qualified Data.ByteString.Lazy as Bytes
import Data.Word (Word64)
import Network.HTTP.Client (HttpException(..), HttpExceptionContent(..), path)
import Network.HTTP.Types.Status (Status, status200, status404, status503)
import SEC.Edgar (accession, documentUrl, form, parseCik)
import SEC.Edgar.Client
import SEC.Edgar.Client.Internal (clientWithTransport)
import SEC.Edgar.Operations (OperationError(..))
import System.Timeout (timeout)
import Test.Hspec
import FilingHistory
import RecordedSession

spec :: Spec
spec = describe "filingHistory" $ do
  it "misses the target in recent rows, then reads both advertised files on the same client" $ do
    Just cik <- pure (parseCik "829224")
    root <- success historyRoot
    first <- success firstFile
    second <- success secondFile
    (client, finish) <- scripted [root, root, first, second]
    recent <- expectRight =<< recentFilings client cik
    let target = "0000829224-20-000001"
    map accession recent `shouldBe` ["0000829224-25-000114", "0000829224-24-000057"]
    map accession recent `shouldNotContain` [target]
    rows <- expectRight =<< filingHistory client cik
    take 2 rows `shouldBe` recent
    map accession (drop 2 rows) `shouldBe` ["0000829224-23-000001", "0000000123-20-000002", target]
    map documentUrl (drop 2 rows) `shouldBe`
      [ Just "https://www.sec.gov/Archives/edgar/data/829224/000082922423000001/annual.htm"
      , Just "https://www.sec.gov/Archives/edgar/data/829224/000000012320000002/amended.htm"
      , Nothing
      ]
    finish `shouldReturn` [0, 125000000, 250000000, 375000000]

  it "returns just the recent rows with one GET for an explicit empty file list" $ do
    Just cik <- pure (parseCik "123")
    root <- success noHistory
    (client, finish) <- scripted [root]
    rows <- expectRight =<< filingHistory client cik
    map accession rows `shouldBe` ["0000000123-26-000001"]
    finish `shouldReturn` [0]

  it "returns recent rows in source order without a files field (R00)" $ do
    Just cik <- pure (parseCik "829224")
    root <- success recentEightKRoute
    (client, finish) <- scripted [root]
    rows <- expectRight =<< recentFilings client cik
    map accession rows `shouldBe`
      [ "0000000001-26-000005", "0000000001-26-000004", "0000000001-26-000003"
      , "0000000001-26-000001", "0000000001-26-000002"
      ]
    finish `shouldReturn` [0]

  it "retains overlapping rows and repeated descriptors in advertised order" $ do
    Just cik <- pure (parseCik "829224")
    let (root, earlier, later) = repeatedHistory
    (client, finish) <- scripted [root, earlier, later, earlier]
    rows <- expectRight =<< filingHistory client cik
    map accession rows `shouldBe`
      [ "0000829224-23-000001", "0000829224-23-000001", "0000829224-22-000001"
      , "0000829224-23-000001", "0000829224-23-000001", "0000829224-22-000001"
      ]
    map form rows `shouldBe` ["10-K", "10-K/A", "10-Q", "8-K", "10-K/A", "10-Q"]
    finish `shouldReturn` [0, 125000000, 250000000, 375000000]

  it "does not treat an omitted files field as an empty list" $ do
    Just cik <- pure (parseCik "829224")
    root <- success recentEightKRoute
    (client, finish) <- scripted [root]
    result <- filingHistory client cik
    case result of
      Left (SubmissionsIndexError (ResponseError (InvalidPayload _))) -> pure ()
      other -> expectationFailure (show other)
    finish `shouldReturn` [0]

  it "preserves the root's HTTP failure without reading files (R05)" $ do
    Just cik <- pure (parseCik "829224")
    (client, finish) <- scripted [(historyRoot, (status503, "unavailable"))]
    result <- filingHistory client cik
    case result of
      Left (SubmissionsIndexError (ResponseError err)) -> err `shouldBe` UnsuccessfulStatus status503
      other -> expectationFailure (show other)
    finish `shouldReturn` [0]

  it "after a successful 017, stops on 001's 404 before the repeated 017 (R07)" $ do
    Just cik <- pure (parseCik "829224")
    let (root, earlier, _) = repeatedHistory
    (client, finish) <- scripted [root, earlier, (firstFile, (status404, "missing"))]
    result <- filingHistory client cik
    case result of
      Left (HistoricalFileError name (ResponseError err)) -> do
        name `shouldBe` "CIK0000829224-submissions-001.json"
        err `shouldBe` UnsuccessfulStatus status404
      other -> expectationFailure (show other)
    finish `shouldReturn` [0, 125000000, 250000000]

  it "fails on the second file's 404 without decoding the error body or returning partial rows" $
    failureOnSecond (status404, "<html>missing</html>") (`shouldBe` UnsuccessfulStatus status404)

  it "rejects a second file with a missing document cell instead of truncating the rows" $ do
    short <- fixture shortFile
    failureOnSecond (status200, short) $ \err -> case err of
      InvalidPayload message -> message `shouldContain` "different lengths"
      other -> expectationFailure (show other)

  it "preserves a transport failure on the first file and stops before the second" $ do
    Just cik <- pure (parseCik "829224")
    clock <- virtualClock
    replies <- mapM success [historyRoot, firstFile]
    (send, finish) <- replay clock replies
    let failing request started = do
          response <- send request started
          if path request == "/submissions/CIK0000829224-submissions-001.json"
            then throwIO (HttpExceptionRequest request ConnectionTimeout)
            else pure response
    client <- expectRight =<< clientWithTransport exampleIdentity clock failing
    result <- filingHistory client cik
    case result of
      Left (HistoricalFileError name (TransportError (HttpExceptionRequest _ ConnectionTimeout))) ->
        name `shouldBe` "CIK0000829224-submissions-001.json"
      other -> expectationFailure (show other)
    finish `shouldReturn` [0, 125000000]

  it "propagates cancellation in file 001 and consumes its pacing slot without starting 002" $ do
    Just cik <- pure (parseCik "829224")
    clock <- virtualClock
    replies <- mapM success [historyRoot, firstFile, historyRoot]
    (send, finish) <- replay clock replies
    entered <- newEmptyMVar
    release <- newEmptyMVar
    let blocking request started = do
          response <- send request started
          if path request == "/submissions/CIK0000829224-submissions-001.json"
            then putMVar entered () >> takeMVar release
            else pure response
    client <- expectRight =<< clientWithTransport exampleIdentity clock blocking
    outcome <- timeout 5000000 $ do
      withAsync (filingHistory client cik) $ \worker -> do
        takeMVar entered
        cancel worker
        result <- waitCatch worker
        case result of
          Left err -> fromException err `shouldBe` Just AsyncCancelled
          Right other -> expectationFailure (show other)
      _ <- expectRight =<< recentFilings client cik
      finish `shouldReturn` [0, 125000000, 250000000]
    outcome `shouldBe` Just ()

type Reply = (Route, (Status, Bytes.ByteString))

repeatedHistory :: (Reply, Reply, Reply)
repeatedHistory =
  ( (historyRoot, (status200, root))
  , (earlier, (status200, earlierRows))
  , (firstFile, (status200, row "8-K"))
  )
  where
    root = "{\"cik\":\"829224\",\"filings\":{\"recent\":" <> row "10-K" <>
           ",\"files\":[{\"name\":\"CIK0000829224-submissions-017.json\"},\
           \{\"name\":\"CIK0000829224-submissions-001.json\"},\
           \{\"name\":\"CIK0000829224-submissions-017.json\"}]}}"
    row kind = "{\"accessionNumber\":[\"0000829224-23-000001\"],\"form\":[\"" <> kind <>
               "\"],\"filingDate\":[\"2023-11-20\"],\"primaryDocument\":[\"\"]}"
    earlier = Route "data.sec.gov" "/submissions/CIK0000829224-submissions-017.json" ""
    earlierRows = "{\"accessionNumber\":[\"0000829224-23-000001\",\"0000829224-22-000001\"],\
                  \\"form\":[\"10-K/A\",\"10-Q\"],\"filingDate\":[\"2023-11-20\",\"2022-10-12\"],\
                  \\"primaryDocument\":[\"\",\"\"]}"

success :: Route -> IO Reply
success route = do
  body <- fixture route
  pure (route, (status200, body))

scripted :: [Reply] -> IO (Client, IO [Word64])
scripted replies = do
  clock <- virtualClock
  (send, finish) <- replay clock replies
  client <- expectRight =<< clientWithTransport exampleIdentity clock send
  pure (client, finish)

expectRight :: Show e => Either e a -> IO a
expectRight = either (fail . show) pure

failureOnSecond :: (Status, Bytes.ByteString) -> (OperationError -> Expectation) -> Expectation
failureOnSecond reply check = do
  Just cik <- pure (parseCik "829224")
  root <- success historyRoot
  first <- success firstFile
  (client, finish) <- scripted [root, first, (secondFile, reply)]
  result <- filingHistory client cik
  case result of
    Left (HistoricalFileError name (ResponseError err)) -> do
      name `shouldBe` "CIK0000829224-submissions-002.json"
      check err
    other -> expectationFailure (show other)
  finish `shouldReturn` [0, 125000000, 250000000]
