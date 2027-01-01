{-# LANGUAGE OverloadedStrings #-}

module ClientSpec (spec) where

import Control.Concurrent (newEmptyMVar, putMVar, takeMVar)
import Control.Concurrent.Async (AsyncCancelled(..), cancel, wait, waitCatch, withAsync)
import Control.Exception (Exception, SomeException, fromException, throwIO)
import Control.Monad (forM_, when)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BS8
import qualified Data.ByteString.Lazy as Lazy
import Data.Char (toLower)
import Data.IORef (atomicModifyIORef', modifyIORef', newIORef, readIORef, writeIORef)
import Data.List (find)
import Network.HTTP.Client
  ( HttpException(..), HttpExceptionContent(..), ManagerSettings(..), host, managerSetProxy,
    noProxy
  )
import Network.HTTP.Client.Internal (makeConnection)
import Network.HTTP.Types.Status (mkStatus, status200, status302, statusCode, statusMessage)
import qualified Network.TLS as TLS
import SEC.Edgar (accession, parseCik)
import SEC.Edgar.Client (Client, ClientError(..), execute, newClient, readPrimaryDocument)
import SEC.Edgar.Client.Internal (Clock(..), Transport, newClientManager, clientManagerSettings, clientWithTransport, sendHttp)
import SEC.Edgar.Operations (OperationError(..), TickerMatch(NoMatch), interpretResponse, lookupTicker,
                            prepareSubmissions, prepareTickerTable)
import System.IO.Error (eofErrorType, mkIOError)
import System.Timeout (timeout)
import Test.Hspec
import Failures (callerMessage)
import LatestAnnual (latestAnnual)
import RecordedSession

spec :: Spec
spec = do
  describe "newClient" $ do
    it "rejects empty, space-only and non-printable identities" $
      mapM_ (\agent -> newClient agent >>= expectFailure (\err -> case err of
        InvalidIdentity -> pure ()
        other -> expectationFailure (show other)))
        ["", "   ", "a\tb", "a\nb", "a\rb", BS.pack [65, 127], BS.pack [65, 128]]

    it "accepts a printable non-space byte next to a space" $ do
      _ <- expectRight =<< newClient " ~"
      pure ()

  describe "wire bodies through execute" $
    wireBodySpec (`execute` prepareTickerTable) (\table -> lookupTicker "TEST" table `shouldBe` NoMatch)
  describe "wire bodies through readPrimaryDocument" $
    wireBodySpec readFixtureDocument (`shouldBe` Just "{}")

  describe "execute failures" $ do
    -- T17–T18: only the 2xx response reaches the successful body path.
    it "reads the 299 body and returns 300 without reading its body" $ within $ do
      let success = "HTTP/1.1 299 Success\r\nContent-Length: 2\r\n\r\n"
          failure = "HTTP/1.1 300 Multiple Choices\r\nContent-Encoding: gzip\r\nContent-Length: 4\r\n\r\n"
      withHttpResponse success (pure "{}") (pure ()) $ \client -> do
        table <- expectRight =<< execute client prepareTickerTable
        lookupTicker "TEST" table `shouldBe` NoMatch
      withHttpResponse failure (fail "Read the 300 response body") (pure ()) $ \client ->
        execute client prepareTickerTable >>= expectFailure (\err -> case err of
          ResponseError (UnsuccessfulStatus status) -> statusCode status `shouldBe` 300
          other -> expectationFailure (show other))

    -- T15: cancel after an interim header, before a final response is acquired.
    it "propagates cancellation while waiting for the final status" $ within $ do
      reading <- newEmptyMVar
      release <- newEmptyMVar
      let readRest = putMVar reading () >> takeMVar release
      withHttpResponse "HTTP/1.1 103 Early Hints\r\n\r\n" readRest (pure ()) $ \client ->
        withAsync (execute client prepareTickerTable) $ \inFlight -> do
          takeMVar reading
          cancel inFlight
          expectCancelled =<< waitCatch inFlight

    it "preserves the original HTTP exception and paces the next attempt" $ do
      clock <- virtualClock
      times <- newIORef []
      let send :: Transport
          send request started = do
            now <- monotonicTime clock
            seen <- atomicModifyIORef' times (\previous -> (now : previous, previous))
            started
            case seen of
              [] -> throwIO (HttpExceptionRequest request ConnectionTimeout)
              _ -> pure (status200, "{}")
      client <- expectRight =<< clientWithTransport exampleIdentity clock send
      latestAnnual client "SBUX" >>= expectFailure (\err -> case err of
        TransportError (HttpExceptionRequest request ConnectionTimeout) -> do
          host request `shouldBe` "www.sec.gov"
          callerMessage err `shouldBe` "The request could not be completed."
        other -> expectationFailure (show other))
      _ <- expectRight =<< execute client prepareTickerTable
      readIORef times `shouldReturn` [125000000, 0]

    it "interprets 429 before HTML decoding and never attempts a third request" $ do
      clock <- virtualClock
      body <- fixture tickerRoute
      let limited = mkStatus 429 "Recorded rate limit"
      (send, finish) <- replay clock
        [(tickerRoute, (status200, body)), (submissionsRoute, (limited, "<html>slow down</html>"))]
      client <- expectRight =<< clientWithTransport exampleIdentity clock send
      result <- latestAnnual client "SBUX"
      expectFailure (\err -> case err of
        ResponseError (UnsuccessfulStatus status) -> do
          status `shouldBe` limited
          statusMessage status `shouldBe` "Recorded rate limit"
          callerMessage err `shouldBe` "SEC returned HTTP 429"
        other -> expectationFailure (show other)) result
      finish `shouldReturn` [0, 125000000]

    it "retains the original socket I/O error from a successful response body" $
      expectBodyException (mkIOError eofErrorType "fixture socket read" Nothing Nothing)

    it "retains the original TLS error from a successful response body" $
      expectBodyException (TLS.Terminated True "fixture TLS read" TLS.Error_EOF)

    it "propagates cancellation during an HTTP body read and closes the response" $ within $ do
      reading <- newEmptyMVar
      release <- newEmptyMVar
      closed <- newIORef False
      let readRest = putMVar reading () >> takeMVar release
      withHttpResponse partialSuccess readRest (writeIORef closed True) $ \client ->
        withAsync (execute client prepareTickerTable) $ \inFlight -> do
          takeMVar reading
          cancel inFlight
          expectCancelled =<< waitCatch inFlight
      readIORef closed `shouldReturn` True

    it "distinguishes malformed JSON from a decoded response for another issuer" $ do
      clock <- virtualClock
      body <- fixture tickerRoute
      let wrongFiler = "{\"cik\":\"1\",\"filings\":{\"recent\":{}}}"
          replies = [(tickerRoute, (status200, "{")), (tickerRoute, (status200, body)),
                     (submissionsRoute, (status200, wrongFiler))]
      (send, finish) <- replay clock replies
      client <- expectRight =<< clientWithTransport exampleIdentity clock send
      latestAnnual client "SBUX" >>= expectFailure (\err -> case err of
        ResponseError (InvalidJson diagnostic) -> diagnostic `shouldNotBe` ""
        other -> expectationFailure (show other))
      latestAnnual client "SBUX" >>= expectFailure (\err -> case err of
        ResponseError (InvalidPayload diagnostic) -> diagnostic `shouldContain` "unexpected filer CIK"
        other -> expectationFailure (show other))
      finish `shouldReturn` [0, 125000000, 250000000]

    it "distinguishes a truncated gzip member from malformed JSON in a valid member" $ within $ do
      let run body check =
            checkWireReply True gzipHeader body (\client -> execute client prepareTickerTable >>= check)
      run (BS.init gzipOpenBrace) expectTransportFailure
      run gzipOpenBrace $ expectFailure $ \err -> case err of
        ResponseError (InvalidJson _) -> pure ()
        other -> expectationFailure (show other)

    -- T14: bytes were delivered successfully, but the operation rejects their payload.
    it "returns InvalidPayload from execute after valid gzip decoding" $ within $ do
      cik <- maybe (fail "Invalid fixture CIK") pure (parseCik "829224")
      withHttpResponse (wireHeaders gzipHeader gzipWrongFiler <> gzipWrongFiler) (pure "") (pure ()) $ \client ->
        execute client (prepareSubmissions cik) >>= expectFailure (\err -> case err of
          ResponseError (InvalidPayload diagnostic) -> diagnostic `shouldContain` "unexpected filer CIK"
          other -> expectationFailure (show other))

    it "returns redirects as status errors and disables replay on a reused connection" $ within $ do
      clock <- virtualClock
      connections <- newIORef (0 :: Int)
      writes <- newIORef []
      let success = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\n{}"
          redirect = "HTTP/1.1 302 Found\r\nLocation: https://data.sec.gov/other\r\nContent-Length: 0\r\n\r\n"
          open _ destination _ = do
            destination `shouldBe` "www.sec.gov"
            number <- atomicModifyIORef' connections (\n -> (n + 1, n))
            response <- newIORef $ case number of
              0 -> success
              _ -> redirect
            makeConnection (atomicModifyIORef' response (\bytes -> ("", bytes)))
              (\bytes -> modifyIORef' writes ((number, bytes) :)) (pure ())
          settings = managerSetProxy noProxy clientManagerSettings {managerTlsConnection = pure open}
          requests = filter (BS.isPrefixOf "GET /files/company_tickers.json HTTP/1.1\r\n" . snd)
      manager <- newClientManager settings
      client <- expectRight =<< clientWithTransport exampleIdentity clock (sendHttp manager)
      _ <- expectRight =<< execute client prepareTickerTable
      execute client prepareTickerTable >>= expectFailure (\err -> case err of
        TransportError (HttpExceptionRequest _ NoResponseDataReceived) -> pure ()
        other -> expectationFailure (show other))
      map fst . requests . reverse <$> readIORef writes `shouldReturn` [0, 0]
      execute client prepareTickerTable >>= expectFailure (\err -> case err of
        ResponseError (UnsuccessfulStatus status) -> status `shouldBe` status302
        other -> expectationFailure (show other))
      sent <- requests . reverse <$> readIORef writes
      map fst sent `shouldBe` [0, 0, 1]
      case map snd sent of
        [warm, failed, resent] ->
          -- Keep the request headers out of assertion failures.
          (failed == warm && resent == failed) `shouldBe` True
        _ -> expectationFailure "Expected one request per execute call"
      readIORef connections `shouldReturn` 2

  describe "shared pacing" $ do
    it "delays only for the remaining interval, including across clock wrap" $ within $ do
      let cases =
            [ (0, 124999999, [1], 125000000)
            , (0, 125000000, [], 125000000)
            , (0, 125000001, [], 125000001)
            , (maxBound - 5, 4, [124999990], 124999994)
            ]
      forM_ cases $ \(firstStart, nextTime, expectedDelays, nextStart) -> do
        now <- newIORef firstStart
        delays <- newIORef []
        starts <- newIORef []
        let clock = Clock (readIORef now) $ \duration -> do
              modifyIORef' delays (duration :)
              modifyIORef' now (+ duration)
            send :: Transport
            send _ started = do
              started
              time <- readIORef now
              modifyIORef' starts (time :)
              pure (status200, "{}")
        client <- expectRight =<< clientWithTransport exampleIdentity clock send
        _ <- expectRight =<< execute client prepareTickerTable
        writeIORef now nextTime
        _ <- expectRight =<< execute client prepareTickerTable
        readIORef delays `shouldReturn` expectedDelays
        readIORef starts `shouldReturn` [nextStart, firstStart]

    it "allows two clients to start together on one clock and paces each independently" $ within $ do
      clock <- virtualClock
      body <- fixture tickerRoute
      let session = do
            (send, finish) <- replay clock (replicate 2 (tickerRoute, (status200, body)))
            client <- expectRight =<< clientWithTransport exampleIdentity clock send
            pure (execute client prepareTickerTable >>= expectRight, finish)
      (first, firstStarts) <- session
      (second, secondStarts) <- session
      _ <- first
      _ <- second
      _ <- first
      _ <- second
      firstStarts `shouldReturn` [0, 125000000]
      secondStarts `shouldReturn` [0, 125000000]

    it "starts requests to both hosts 125 ms apart while the first response is held" $ within $ do
      clock <- virtualClock
      tickerBody <- fixture tickerRoute
      submissionsBody <- fixture submissionsRoute
      trace <- newEmptyMVar
      release <- newEmptyMVar
      let send :: Transport
          send request started = do
            now <- monotonicTime clock
            started
            putMVar trace (host request, now)
            if host request == "www.sec.gov"
              then takeMVar release >> pure (status200, tickerBody)
              else pure (status200, submissionsBody)
      client <- expectRight =<< clientWithTransport exampleIdentity clock send
      withAsync (latestAnnual client "SBUX") $ \annual -> do
        takeMVar trace `shouldReturn` ("www.sec.gov", 0)
        cik <- maybe (fail "Expected Starbucks CIK") pure (parseCik "829224")
        _ <- expectRight =<< execute client (prepareSubmissions cik)
        takeMVar trace `shouldReturn` ("data.sec.gov", 125000000)
        putMVar release ()
        _ <- expectRight =<< wait annual
        takeMVar trace `shouldReturn` ("data.sec.gov", 250000000)

    it "recovers when a caller is cancelled during its wait or in its response" $ within $ do
      clock <- virtualClock
      waiting <- newEmptyMVar
      holdWait <- newEmptyMVar
      responding <- newEmptyMVar
      holdResponse <- newEmptyMVar
      waits <- newIORef (0 :: Int)
      times <- newIORef []
      let controlledClock = clock {delay = \duration -> do
            count <- atomicModifyIORef' waits (\n -> (n + 1, n))
            -- Make cancellation time distinct from both the previous start
            -- and the next eligible start.
            if count == 0
              then do
                delay clock (duration `div` 2)
                putMVar waiting duration
                takeMVar holdWait
              else delay clock duration}
          send :: Transport
          send _ started = do
            now <- monotonicTime clock
            previous <- atomicModifyIORef' times (\seen -> (now : seen, seen))
            started
            case previous of
              [_] -> putMVar responding () >> takeMVar holdResponse
              _ -> pure ()
            pure (status200, "{}")
      client <- expectRight =<< clientWithTransport exampleIdentity controlledClock send
      let request = execute client prepareTickerTable
      _ <- expectRight =<< request
      withAsync request $ \blocked -> do
        takeMVar waiting `shouldReturn` 125000000
        monotonicTime clock `shouldReturn` 62500000
        cancel blocked
        expectCancelled =<< waitCatch blocked
      withAsync request $ \inFlight -> do
        takeMVar responding
        cancel inFlight
        expectCancelled =<< waitCatch inFlight
      _ <- expectRight =<< request
      readIORef times `shouldReturn` [250000000, 125000000, 0]

partialSuccess :: BS.ByteString
partialSuccess = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\n{"

wireBodySpec :: (Client -> IO (Either ClientError a)) -> (a -> Expectation) -> Spec
wireBodySpec request checkBody = do
  forM_ [("one wire read", False), ("one byte per body read", True)] $ \(label, split) ->
    describe label $ do
      forM_ successes $ \(name, headers, body) ->
        it ("accepts " ++ name) $ within $
          checkWireReply split headers body (\client -> request client >>= expectRight >>= checkBody)
      forM_ failures $ \(name, headers, body) ->
        it ("rejects " ++ name) $ within $
          checkWireReply split headers body (\client -> request client >>= expectTransportFailure)

  forM_ [("102", ""), ("103 then 102", "HTTP/1.1 103 Early Hints\r\n\r\n")] $ \(label, hints) ->
    describe ("after " ++ label) $ do
      let interim = hints <> "HTTP/1.1 102 Processing\r\nX-Progress: yes\r\n\r\n"
      it "reads the final 200 body with one GET" $ within $
        withHttpResponse (interim <> wireHeaders "" "{}" <> "{}") (pure "") (pure ()) $ \client ->
          request client >>= expectRight >>= checkBody
      it "returns the final 429 with one GET and no replay" $ within $ do
        let limited = "HTTP/1.1 429 Later\r\nRetry-After: 1\r\nContent-Length: 6\r\n\r\n"
        closed <- newIORef False
        withHttpResponse (interim <> limited) (fail "Read rate-limit body") (writeIORef closed True) $ \client ->
          request client >>= expectFailure (\err -> case err of
            ResponseError (UnsuccessfulStatus status) -> statusCode status `shouldBe` 429
            other -> expectationFailure (show other))
        readIORef closed `shouldReturn` True

  it "validates gzip in a chunked HTTP body through the terminating chunk" $ within $ do
    let headers = gzipHeader <> "Transfer-Encoding: chunked\r\n\r\n"
        chunk = "e\r\n" <> BS.take 14 gzipObject <> "\r\n8\r\n" <> BS.drop 14 gzipObject <> "\r\n"
        reply = "HTTP/1.1 200 OK\r\n" <> headers <> chunk
    withHttpResponse (reply <> "0\r\n\r\n") (pure "") (pure ()) $ \client ->
      request client >>= expectRight >>= checkBody
    withHttpResponse reply (pure "") (pure ()) $ \client ->
      request client >>= expectTransportFailure

  it "rejects a short identity body and closes the response" $ within $ do
    closed <- newIORef False
    withHttpResponse partialSuccess (pure "") (writeIORef closed True) $ \client ->
      request client >>= expectTransportFailure
    readIORef closed `shouldReturn` True

  it "preserves the wire 429 status and reason phrase without reading the error body" $ within $ do
    let limited = "HTTP/1.1 429 Rate limit from fixture\r\n"
        replies =
          [ "Content-Length: 6\r\n\r\n<html>"
          , "Content-Length: 99\r\n\r\n<html>"
          , gzipHeader <> "Content-Length: 6\r\n\r\nabcdef"
          , "Content-Encoding: br\r\nContent-Length: 6\r\n\r\nabcdef"
          ]
        unexpectedRead = fail "Read the unsuccessful response body"
    forM_ replies $ \reply -> do
      closed <- newIORef False
      withHttpResponse (limited <> reply) unexpectedRead (writeIORef closed True) $ \client ->
        request client >>= expectFailure (\err -> case err of
          ResponseError (UnsuccessfulStatus status) -> do
            statusCode status `shouldBe` 429
            statusMessage status `shouldBe` "Rate limit from fixture"
          other -> expectationFailure (show other))
      readIORef closed `shouldReturn` True

  it "propagates cancellation while waiting for the gzip trailer and closes the response" $ within $ do
    reading <- newEmptyMVar
    release <- newEmptyMVar
    closed <- newIORef False
    let initial = wireHeaders gzipHeader gzipObject <> BS.take 14 gzipObject
        readRest = putMVar reading () >> takeMVar release
    withHttpResponse initial readRest (writeIORef closed True) $ \client ->
      withAsync (request client) $ \inFlight -> do
        takeMVar reading
        cancel inFlight
        expectCancelled =<< waitCatch inFlight
    readIORef closed `shouldReturn` True
  where
    -- Together with gzipOpenBrace this makes a JSON object in two members.
    secondMember = BS.pack [31,139,8,0,0,0,0,0,2,255,171,5,0,12,226,182,252,1,0,0,0]
    namedMember = BS.take 3 gzipObject <> BS.singleton 8 <> BS.take 6 (BS.drop 4 gzipObject)
      <> "fixture\0" <> BS.drop 10 gzipObject
    successes =
      [ ("an unencoded body", "", "{}")
      , ("explicit identity", "Content-Encoding: IDENTITY\r\n", "{}")
      , ("the complete gzip control", gzipHeader, gzipObject)
      , ("mixed-case gzip with whitespace", "Content-Encoding: \tGZip \t\r\n", gzipObject)
      , ("a gzip member with an optional filename", gzipHeader, namedMember)
      , ("concatenated gzip members", gzipHeader, gzipOpenBrace <> secondMember)
      ]
    failures =
      [ ("an empty gzip entity", gzipHeader, "")
      , ("a truncated gzip header", gzipHeader, BS.take 9 gzipObject)
      , ("truncated compressed data", gzipHeader, BS.take 12 gzipObject)
      , ("a missing gzip trailer", gzipHeader, BS.take 14 gzipObject)
      , ("a partial gzip trailer", gzipHeader, BS.take 21 gzipObject)
      , ("an invalid gzip CRC", gzipHeader, BS.take 14 gzipObject <> "\0" <> BS.drop 15 gzipObject)
      , ("an invalid gzip length trailer", gzipHeader, BS.take 18 gzipObject <> "\3\0\0\0")
      , ("trailing gzip padding", gzipHeader, gzipObject <> "\0")
      , ("trailing junk", gzipHeader, gzipObject <> "junk")
      , ("a truncated following member", gzipHeader, gzipObject <> BS.take 1 secondMember)
      , ("a following member with a corrupt trailer", gzipHeader, gzipOpenBrace <> BS.init secondMember <> "\1")
      , ("an unsupported content coding", "Content-Encoding: br\r\n", "{}")
      , ("an empty Content-Encoding field", "Content-Encoding:\r\n", "{}")
      , ("a list of content codings", "Content-Encoding: gzip, identity\r\n", gzipObject)
      , ("repeated Content-Encoding fields", gzipHeader <> gzipHeader, gzipObject)
      ]

gzipObject :: BS.ByteString
gzipObject = BS.pack [31,139,8,0,0,0,0,0,2,255,171,174,5,0,67,191,166,163,2,0,0,0]

-- A complete gzip member whose decoded body consists only of '{'.
gzipOpenBrace :: BS.ByteString
gzipOpenBrace = "\31\139\8\0\0\0\0\0\2\255\171\6\0\57\71\213\21\1\0\0\0"

-- gzip -n -9 of {"cik":"1","filings":{"recent":{}}}
gzipWrongFiler :: BS.ByteString
gzipWrongFiler = BS.pack
  [31,139,8,0,0,0,0,0,2,3,171,86,74,206,204,86,178,82,50,84,210,81,74,203,204,201,
   204,75,47,86,178,170,86,42,74,77,78,205,43,1,178,106,107,107,1,143,140,19,132,35,0,0,0]

gzipHeader :: BS.ByteString
gzipHeader = "Content-Encoding: gzip\r\n"

wireHeaders :: BS.ByteString -> BS.ByteString -> BS.ByteString
wireHeaders headers body = "HTTP/1.1 200 OK\r\nConnection: close\r\n" <> headers
  <> "Content-Length: " <> BS8.pack (show (BS.length body)) <> "\r\n\r\n"

checkWireReply :: Bool -> BS.ByteString -> BS.ByteString -> (Client -> Expectation) -> Expectation
checkWireReply split headers body check = do
  let headBytes = wireHeaders headers body
      (initial, remaining) = if split then (headBytes, body) else (headBytes <> body, "")
  unread <- newIORef remaining
  closed <- newIORef False
  let readRest = atomicModifyIORef' unread (\bytes -> (BS.drop 1 bytes, BS.take 1 bytes))
  withHttpResponse initial readRest (writeIORef closed True) check
  readIORef closed `shouldReturn` True

readFixtureDocument :: Client -> IO (Either ClientError (Maybe Lazy.ByteString))
readFixtureDocument client = do
  cik <- maybe (fail "Invalid fixture CIK") pure (parseCik "829224")
  recent <- fixture recentEightKRoute
  filings <- either (fail . show) pure (interpretResponse (prepareSubmissions cik) status200 recent)
  filing <- maybe (fail "Missing fixture filing") pure (find ((== "0000000001-26-000001") . accession) filings)
  readPrimaryDocument client filing

expectTransportFailure :: Either ClientError a -> Expectation
expectTransportFailure = expectFailure $ \err -> case err of
  TransportError (HttpExceptionRequest _ _) -> pure ()
  other -> expectationFailure (show other)

-- Supply raw HTTP bytes to the production adapter without using the network.
withHttpResponse :: BS.ByteString -> IO BS.ByteString -> IO () -> (Client -> Expectation) -> Expectation
withHttpResponse initial readRest close check = do
  clock <- virtualClock
  gets <- newIORef (0 :: Int)
  -- Count request lines and check the identifying field without logging headers.
  let write bytes = when ("GET " `BS.isPrefixOf` bytes) $ do
        modifyIORef' gets (+ 1)
        let fields = map (BS8.break (== ':')) (drop 1 (BS8.lines bytes))
            agents = [BS8.dropWhileEnd (== '\r') (BS8.dropWhile (== ' ') (BS8.drop 1 value))
                     | (name, value) <- fields, BS8.map toLower name == "user-agent"]
        (agents == [exampleIdentity]) `shouldBe` True
      open _ _ _ = do
        firstRead <- newIORef (Just initial)
        let readChunk = atomicModifyIORef' firstRead (\chunk -> (Nothing, chunk)) >>= maybe readRest pure
        makeConnection readChunk write close
      settings = managerSetProxy noProxy clientManagerSettings {managerTlsConnection = pure open}
  manager <- newClientManager settings
  client <- expectRight =<< clientWithTransport exampleIdentity clock (sendHttp manager)
  readIORef gets `shouldReturn` 0
  check client
  readIORef gets `shouldReturn` 1

expectBodyException :: (Exception e, Eq e) => e -> Expectation
expectBodyException expected = within $ do
  withHttpResponse partialSuccess (throwIO expected) (pure ()) $ \client ->
    execute client prepareTickerTable >>= expectFailure (\err -> case err of
      TransportError (HttpExceptionRequest request (InternalException cause)) -> do
        host request `shouldBe` "www.sec.gov"
        fromException cause `shouldBe` Just expected
      other -> expectationFailure (show other))

expectFailure :: (ClientError -> Expectation) -> Either ClientError a -> Expectation
expectFailure check = either check (const (expectationFailure "Expected ClientError"))

expectRight :: Either ClientError a -> IO a
expectRight = either (fail . show) pure

expectCancelled :: Either SomeException a -> Expectation
expectCancelled result = case result of
  Left err -> fromException err `shouldBe` Just AsyncCancelled
  Right _ -> expectationFailure "Expected asynchronous cancellation"

within :: IO () -> IO ()
within action = timeout 5000000 action >>= (`shouldBe` Just ())
