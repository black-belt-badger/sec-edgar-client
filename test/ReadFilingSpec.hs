{-# LANGUAGE OverloadedStrings #-}

module ReadFilingSpec (spec) where

import Control.Exception (throwIO)
import qualified Data.ByteString.Lazy as Bytes
import Data.List (find)
import Data.Word (Word64)
import Network.HTTP.Client (HttpException(..), HttpExceptionContent(..), host, path)
import Network.HTTP.Types.Status (Status, status200, status403, status503)
import ReadFiling (firstEightK)
import RecordedSession
import SEC.Edgar (accession, parseCik)
import SEC.Edgar.Client
import SEC.Edgar.Client.Internal (clientWithTransport)
import SEC.Edgar.Operations (OperationError(..), prepareTickerTable)
import Test.Hspec

spec :: Spec
spec = describe "reading primary documents" $ do
  it "takes the first readable 8-K in source order and shares request policy with a prepared GET" $ do
    cik <- expectJust (parseCik "829224")
    recent <- fixture recentEightK
    document <- fixture archive
    (client, finish) <- scripted
      [(recentEightK, (status200, recent)), (archive, (status200, document)), (tickerRoute, (status200, "{}"))]
    result <- expectRight =<< firstEightK client cik
    result `shouldBe` Just document
    _ <- expectRight =<< execute client prepareTickerTable
    finish `shouldReturn` [0, 125000000, 250000000]

  it "returns no document without contacting the archive for a filing with an empty primary document" $ do
    cik <- expectJust (parseCik "829224")
    recent <- fixture recentEightK
    (client, finish) <- scripted [(recentEightK, (status200, recent))]
    filings <- expectRight =<< recentFilings client cik
    filing <- expectJust (find ((== "0000000001-26-000003") . accession) filings)
    result <- expectRight =<< readPrimaryDocument client filing
    result `shouldBe` Nothing
    finish `shouldReturn` [0]

  it "returns no document when the walkthrough finds no readable 8-K" $ do
    cik <- expectJust (parseCik "829224")
    (client, finish) <- scripted [(recentEightK, (status200, singleFiling "[\"\"]"))]
    result <- expectRight =<< firstEightK client cik
    result `shouldBe` Nothing
    finish `shouldReturn` [0]

  it "returns the submissions decoder's errors and stops before archive retrieval" $ do
    cik <- expectJust (parseCik "829224")
    let examples =
          [ ("{", \err -> case err of
                InvalidJson diagnostic -> diagnostic `shouldNotBe` ""
                other -> expectationFailure (show other))
          , (singleFiling "[]", \err -> case err of
                InvalidPayload diagnostic -> diagnostic `shouldContain` "different lengths"
                other -> expectationFailure (show other))
          ]
    mapM_ (\(body, check) -> do
      (client, finish) <- scripted [(recentEightK, (status200, body))]
      expectResponseError check =<< firstEightK client cik
      finish `shouldReturn` [0]) examples

  it "returns unsuccessful statuses for either GET, including an HTML error body" $ do
    cik <- expectJust (parseCik "829224")
    recent <- fixture recentEightK
    let failures =
          [ ([(recentEightK, (status503, "<html>try again</html>"))], status503, [0])
          , ([(recentEightK, (status200, recent)), (archive, (status403, "<html>denied</html>"))],
              status403, [0, 125000000])
          ]
    mapM_ (\(replies, status, starts) -> do
      (client, finish) <- scripted replies
      expectResponseError (`shouldBe` UnsuccessfulStatus status) =<< firstEightK client cik
      finish `shouldReturn` starts) failures

  it "returns the original archive transport exception" $ do
    cik <- expectJust (parseCik "829224")
    clock <- virtualClock
    recent <- fixture recentEightK
    (send, finish) <- replay clock
      [(recentEightK, (status200, recent)), (archive, (status200, ""))]
    let failArchive request started = do
          response <- send request started
          case archive of
            Route destination route _
              | host request == destination && path request == route ->
                  throwIO (HttpExceptionRequest request ConnectionTimeout)
            _ -> pure response
    client <- expectRight =<< clientWithTransport exampleIdentity clock failArchive
    result <- firstEightK client cik
    case result of
      Left (TransportError (HttpExceptionRequest request ConnectionTimeout)) ->
        path request `shouldBe` "/Archives/edgar/data/829224/000000000126000001/sample.htm"
      _ -> expectationFailure (show result)
    finish `shouldReturn` [0, 125000000]

recentEightK, archive :: Route
recentEightK = Route "data.sec.gov" "/submissions/CIK0000829224.json" "recent-eight-k.json"
archive = Route "www.sec.gov" "/Archives/edgar/data/829224/000000000126000001/sample.htm" "primary-eight-k.htm"

singleFiling :: Bytes.ByteString -> Bytes.ByteString
singleFiling documents =
  "{\"cik\":829224,\"filings\":{\"recent\":{\"accessionNumber\":[\"0000000001-26-000003\"],"
  <> "\"form\":[\"8-K\"],\"filingDate\":[\"2026-03-03\"],\"primaryDocument\":" <> documents <> "}}}"

scripted :: [(Route, (Status, Bytes.ByteString))] -> IO (Client, IO [Word64])
scripted replies = do
  clock <- virtualClock
  (send, finish) <- replay clock replies
  client <- expectRight =<< clientWithTransport exampleIdentity clock send
  pure (client, finish)

expectRight :: Show e => Either e a -> IO a
expectRight = either (fail . show) pure

expectJust :: Maybe a -> IO a
expectJust = maybe (fail "Expected Just") pure

expectResponseError :: (OperationError -> Expectation) -> Either ClientError a -> Expectation
expectResponseError check (Left (ResponseError err)) = check err
expectResponseError _ (Left other) = expectationFailure (show other)
expectResponseError _ (Right _) = expectationFailure "Expected ResponseError"
