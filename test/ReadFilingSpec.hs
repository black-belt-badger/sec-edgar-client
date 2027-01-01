{-# LANGUAGE OverloadedStrings #-}

module ReadFilingSpec (spec) where

import Control.Monad (forM_)
import Data.Aeson (encode, object, (.=))
import qualified Data.ByteString.Char8 as ASCII
import Data.Text (Text)
import qualified Data.Text as Text
import Control.Exception (AsyncException(ThreadKilled), throwIO)
import System.Environment (lookupEnv)
import qualified SEC.Edgar.Submission as Submission
import qualified Data.ByteString.Lazy as Bytes
import Data.List (find)
import Data.Word (Word64)
import Network.HTTP.Client (HttpException(..), HttpExceptionContent(..), host, path)
import Network.HTTP.Types.Status (Status, status200, status206, status403, status404, status503)
import ReadFiling (firstEightK)
import RecordedSession
import SEC.Edgar (Filing, accession, parseCik)
import SEC.Edgar.Client
import SEC.Edgar.Client.Internal (clientWithTransport)
import SEC.Edgar.Operations (OperationError(..), interpretResponse, prepareSubmissions, preparePrimaryDocumentIndex, prepareTickerTable)
import Test.Hspec

spec :: Spec
spec = describe "reading primary documents" $ do
  -- Expected paths come from the five sequence-1 index links in API issue 65.
  forM_ legacyCases $ \(issuer, acc, typ, date, archivePath) ->
    it ("reads the recorded primary document in one GET for " ++ archivePath) $ do
      filing <- filingRow issuer acc typ date "0001.txt"
      let route = Route "www.sec.gov" ("/Archives/edgar/data/" <> ASCII.pack archivePath) ""
      (client, finish) <- scripted [(route, (status200, "document bytes"))]
      result <- expectRight =<< readPrimaryDocument client filing
      result `shouldBe` Just "document bytes"
      finish `shouldReturn` [0]

  it "returns the legacy document's 404 without a fallback GET" $ do
    filing <- filingRow "829224" "0000017283-01-000271" "SC 13G/A" "2001-02-12" "0001.txt"
    let route = Route "www.sec.gov" "/Archives/edgar/data/17283/000001728301000271/0000017283-01-000271-0001.txt" ""
    (client, finish) <- scripted [(route, (status404, "missing"))]
    expectResponseError (`shouldBe` UnsuccessfulStatus status404) =<< readPrimaryDocument client filing
    finish `shouldReturn` [0]

  it "returns present empty bytes for a known URL after one GET" $ do
    filing <- filingRow "829224" "0000000001-26-000001" "8-K" "2026-03-03" "sample.htm"
    (client, finish) <- scripted [(primaryEightKRoute, (status200, ""))]
    result <- expectRight =<< readPrimaryDocument client filing
    result `shouldBe` Just Bytes.empty
    finish `shouldReturn` [0]

  forM_ ["0001032210-99-001374-d1.html", "nested/file.htm"] $ \name ->
    it ("preserves the primary document path " ++ name) $ do
      filing <- filingRow "789019" "0001032210-99-001374" "DEF 14A" "1999-09-28" (Text.pack name)
      let route = Route "www.sec.gov" ("/Archives/edgar/data/789019/000103221099001374/" <> ASCII.pack name) ""
      (client, finish) <- scripted [(route, (status200, "proxy"))]
      result <- expectRight =<< readPrimaryDocument client filing
      result `shouldBe` Just "proxy"
      finish `shouldReturn` [0]

  it "sends no GET for the December 1996 Starbucks 10-K" $ do
    filing <- filingRow "829224" "0000887557-96-000023" "10-K" "1996-12-26" ""
    (client, finish) <- scripted []
    result <- expectRight =<< readPrimaryDocument client filing
    result `shouldBe` Nothing
    finish `shouldReturn` []

  it "reads an unlisted legacy document after explicit index verification" $ do
    filing <- filingRow "21344" "0000021344-00-000025" "10-Q" "2000-07-27" "0001.txt"
    op <- expectJust (preparePrimaryDocumentIndex filing)
    let directory = "/Archives/edgar/data/21344/000002134400000025/"
        index = Route "www.sec.gov" (directory <> "0000021344-00-000025-index.htm") "legacy-index.htm"
        document = Route "www.sec.gov" (directory <> "0000021344-00-000025-0001.txt") ""
    html <- fixture index
    (client, finish) <- scripted [(index, (status200, html)), (document, (status200, "verified"))]
    verified <- expectRight =<< execute client op
    result <- expectRight =<< readPrimaryDocument client verified
    result `shouldBe` Just "verified"
    finish `shouldReturn` [0, 125000000]
    (invalidClient, invalidFinish) <- scripted [(index, (status200, "<html></html>"))]
    expectResponseError (\err -> case err of
      InvalidPayload _ -> pure ()
      other -> expectationFailure (show other)) =<< execute invalidClient op
    invalidFinish `shouldReturn` [0]

  it "takes the first readable 8-K in source order and shares request policy with a prepared GET" $ do
    cik <- expectJust (parseCik "829224")
    recent <- fixture recentEightKRoute
    document <- fixture primaryEightKRoute
    (client, finish) <- scripted
      [(recentEightKRoute, (status200, recent)), (primaryEightKRoute, (status200, document)), (tickerRoute, (status200, "{}"))]
    result <- expectRight =<< firstEightK client cik
    result `shouldBe` Just document
    _ <- expectRight =<< execute client prepareTickerTable
    finish `shouldReturn` [0, 125000000, 250000000]

  it "returns no document without contacting the archive for a filing with an empty primary document" $ do
    cik <- expectJust (parseCik "829224")
    recent <- fixture recentEightKRoute
    (client, finish) <- scripted [(recentEightKRoute, (status200, recent))]
    filings <- expectRight =<< recentFilings client cik
    filing <- expectJust (find ((== "0000000001-26-000003") . accession) filings)
    result <- expectRight =<< readPrimaryDocument client filing
    result `shouldBe` Nothing
    finish `shouldReturn` [0]

  it "returns no document when the walkthrough finds no readable 8-K" $ do
    cik <- expectJust (parseCik "829224")
    (client, finish) <- scripted [(recentEightKRoute, (status200, singleFiling "[\"\"]"))]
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
      (client, finish) <- scripted [(recentEightKRoute, (status200, body))]
      expectResponseError check =<< firstEightK client cik
      finish `shouldReturn` [0]) examples

  it "returns unsuccessful statuses for either GET, including an HTML error body" $ do
    cik <- expectJust (parseCik "829224")
    recent <- fixture recentEightKRoute
    let failures =
          [ ([(recentEightKRoute, (status503, "<html>try again</html>"))], status503, [0])
          , ([(recentEightKRoute, (status200, recent)), (primaryEightKRoute, (status403, "<html>denied</html>"))],
              status403, [0, 125000000])
          ]
    mapM_ (\(replies, status, starts) -> do
      (client, finish) <- scripted replies
      expectResponseError (`shouldBe` UnsuccessfulStatus status) =<< firstEightK client cik
      finish `shouldReturn` starts) failures

  it "returns the original archive transport exception" $ do
    cik <- expectJust (parseCik "829224")
    clock <- virtualClock
    recent <- fixture recentEightKRoute
    (send, finish) <- replay clock
      [(recentEightKRoute, (status200, recent)), (primaryEightKRoute, (status200, ""))]
    let failArchive request started = do
          response <- send request started
          case primaryEightKRoute of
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

  describe "complete submissions" $ do
    let acc = "0000887557-96-000023"
        directory = "/Archives/edgar/data/829224/000088755796000023/"
        index = Route "www.sec.gov" (directory <> "0000887557-96-000023-index.htm") ""
        document = Route "www.sec.gov" (directory <> "0000887557-96-000023.txt") ""
        filing = filingRow "829224" acc "10-K" "1996-12-26" ""
        fixturePair = do
          -- A local corpus can supply the original 152,901 bytes and unmodified index.
          corpus <- lookupEnv "EDGAR_REPLAY_DIR"
          let (indexFile, textFile) = case corpus of
                Just dir -> (dir ++ "/0000887557-96-000023-index.htm", dir ++ "/0000887557-96-000023.txt")
                Nothing -> ("test/fixtures/complete/starbucks.htm", "test/fixtures/complete/starbucks.txt")
          (,) <$> Bytes.readFile indexFile <*> Bytes.readFile textFile
        invalid (InvalidPayload _) = pure ()
        invalid err = expectationFailure (show err)
    it "reads the blank-name 1996 filing in two paced GETs and preserves all nine documents" $ do
      row <- filing
      (html, bytes) <- fixturePair
      (client, finish) <- scripted [(index,(status200,html)), (document,(status200,bytes))]
      result <- expectRight =<< readCompleteSubmission client row
      completeFiling result `shouldBe` row
      completeUrl result `shouldBe` "https://www.sec.gov/Archives/edgar/data/829224/000088755796000023/0000887557-96-000023.txt"
      completeBytes result `shouldBe` bytes
      sub <- expectRight (Submission.parseSubmission (accession (completeFiling result)) (completeBytes result))
      map Submission.sequenceNumber (Submission.submissionDocuments sub) `shouldBe` [1..9]
      fmap Submission.documentType (Submission.selectDocument 1 sub) `shouldBe` Just "10-K"
      finish `shouldReturn` [0,125000000]
    it "uses a flat complete-text route advertised by the index even with a named primary" $ do
      row <- filingRow "829224" acc "10-K" "1996-12-26" "annual.htm"
      html <- Bytes.readFile "test/fixtures/complete/starbucks.htm"
      bytes <- Bytes.readFile "test/fixtures/complete/starbucks.txt"
      let filename = "0000887557-96-000023.txt"
          nested = directory <> filename
          flat = "/Archives/edgar/data/829224/" <> filename
          (indexPrefix, fromLink) = ASCII.breakSubstring nested (Bytes.toStrict html)
          indexWithFlatLink = Bytes.fromStrict (indexPrefix <> flat <> ASCII.drop (ASCII.length nested) fromLink)
          flatDocument = Route "www.sec.gov" flat ""
      (client, finish) <- scripted [(index,(status200,indexWithFlatLink)), (flatDocument,(status200,bytes))]
      result <- expectRight =<< readCompleteSubmission client row
      completeFiling result `shouldBe` row
      completeUrl result `shouldBe` "https://www.sec.gov/Archives/edgar/data/829224/0000887557-96-000023.txt"
      completeBytes result `shouldBe` bytes
      finish `shouldReturn` [0,125000000]
    it "stops at a partial or unrelated index and retains HTTP or validation failures on the text GET" $ do
      row <- filing
      (html, bytes) <- fixturePair
      (partial, finishIndex) <- scripted [(index,(status206,html))]
      expectResponseError invalid =<< readCompleteSubmission partial row
      finishIndex `shouldReturn` [0]
      (unrelated, finishUnrelated) <- scripted [(index,(status200,"<html>other filing</html>"))]
      expectResponseError invalid =<< readCompleteSubmission unrelated row
      finishUnrelated `shouldReturn` [0]
      forM_ [(status403,bytes,(\e -> e `shouldBe` UnsuccessfulStatus status403)),
             (status206,bytes,invalid),(status200,Bytes.drop 1 bytes,invalid)] $ \(status,body,check) -> do
        (client, finish) <- scripted [(index,(status200,html)), (document,(status,body))]
        expectResponseError check =<< readCompleteSubmission client row
        finish `shouldReturn` [0,125000000]
    it "propagates index cancellation before requesting the complete text (R18)" $ do
      row <- filing
      (html, _) <- fixturePair
      clock <- virtualClock
      (send, finish) <- replay clock [(index, (status200, html))]
      let interrupted req started = send req started >> throwIO ThreadKilled
      client <- expectRight =<< clientWithTransport exampleIdentity clock interrupted
      readCompleteSubmission client row `shouldThrow` (== ThreadKilled)
      finish `shouldReturn` [0]
    it "propagates cancellation and preserves an archive transport error on the second request" $ do
      row <- filing
      (html, _) <- fixturePair
      let failingClient raise = do
            clock <- virtualClock
            (send, finish) <- replay clock [(index,(status200,html)), (document,(status200,""))]
            let transport req started = do
                  reply <- send req started
                  if path req == directory <> "0000887557-96-000023.txt" then raise req else pure reply
            client <- expectRight =<< clientWithTransport exampleIdentity clock transport
            pure (client, finish)
      (cancelled, finishCancel) <- failingClient (const (throwIO ThreadKilled))
      readCompleteSubmission cancelled row `shouldThrow` (== ThreadKilled)
      finishCancel `shouldReturn` [0,125000000]
      (failed, finishFail) <- failingClient (\req -> throwIO (HttpExceptionRequest req ConnectionTimeout))
      failure <- readCompleteSubmission failed row
      case failure of
        Left (TransportError (HttpExceptionRequest req ConnectionTimeout)) ->
          path req `shouldBe` directory <> "0000887557-96-000023.txt"
        _ -> expectationFailure (show failure)
      finishFail `shouldReturn` [0,125000000]

legacyCases :: [(Text, Text, Text, Text, String)]
legacyCases =
  [ ("21344", "0000021344-00-000024", "10-Q", "2000-07-27", "21344/000002134400000024/0000021344-00-000024-0001.txt")
  , ("51143", "0001005477-00-005771", "10-Q", "2000-08-14", "51143/000100547700005771/0001005477-00-005771-0001.txt")
  , ("789019", "0001032210-00-500038", "10-Q", "2000-11-14", "789019/000103221000500038/0001032210-00-500038-0001.txt")
  , ("320193", "0000950144-01-000951", "SC 13G/A", "2001-01-10", "320193/000095014401000951/0000950144-01-000951-0001.txt")
  , ("829224", "0000017283-01-000271", "SC 13G/A", "2001-02-12", "17283/000001728301000271/0000017283-01-000271-0001.txt")
  ]

filingRow :: Text -> Text -> Text -> Text -> Text -> IO Filing
filingRow issuer acc typ date name = do
  cik <- expectJust (parseCik issuer)
  let cols = object ["accessionNumber" .= [acc], "form" .= [typ],
                     "filingDate" .= [date], "primaryDocument" .= [name]]
      payload = encode (object ["cik" .= issuer, "filings" .= object ["recent" .= cols]])
  [filing] <- expectRight (interpretResponse (prepareSubmissions cik) status200 payload)
  pure filing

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
