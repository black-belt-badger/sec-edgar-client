{-# LANGUAGE OverloadedStrings #-}

module ClientSpec (spec) where

import Control.Concurrent (newEmptyMVar, putMVar, takeMVar)
import Control.Concurrent.Async (AsyncCancelled(..), cancel, wait, waitCatch, withAsync)
import Control.Exception (Exception, SomeException, fromException, throwIO)
import Control.Monad (when)
import qualified Data.ByteString as BS
import Data.IORef (atomicModifyIORef', modifyIORef', newIORef, readIORef, writeIORef)
import Network.HTTP.Client
  ( HttpException(..), HttpExceptionContent(..), ManagerSettings(..), host, managerSetProxy,
    newManager, noProxy
  )
import Network.HTTP.Client.Internal (makeConnection)
import Network.HTTP.Types.Status (mkStatus, status200, status302, statusCode, statusMessage)
import qualified Network.TLS as TLS
import SEC.Edgar (parseCik)
import SEC.Edgar.Client (Client, ClientError(..), execute, newClient)
import SEC.Edgar.Client.Internal (Clock(..), Transport, clientManagerSettings, clientWithTransport, sendHttp)
import SEC.Edgar.Operations (OperationError(..), prepareSubmissions, prepareTickerTable)
import System.IO.Error (eofErrorType, mkIOError)
import System.Timeout (timeout)
import Test.Hspec
import Failures (callerMessage)
import LatestAnnual (latestAnnual)
import RecordedSession

spec :: Spec
spec = do
  describe "newClient" $
    it "rejects empty, space-only and non-printable identities" $
      mapM_ (\agent -> newClient agent >>= expectFailure (\err -> case err of
        InvalidIdentity -> pure ()
        other -> expectationFailure (show other)))
        ["", "   ", "a\tb", "a\nb", "a\rb", BS.pack [65, 127], BS.pack [65, 128]]

  describe "execute failures" $ do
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

    it "preserves the wire 429 status and reason phrase even if its body is unreadable" $ within $ do
      let limited = "HTTP/1.1 429 Rate limit from fixture\r\n"
          replies =
            [ "Content-Length: 6\r\n\r\n<html>"
            , "Content-Length: 99\r\n\r\n<html>"
            , "Content-Encoding: gzip\r\nContent-Length: 6\r\n\r\nabcdef"
            ]
      mapM_ (\reply -> do
        client <- clientWithHttpResponse (limited <> reply) (pure "") (pure ())
        execute client prepareTickerTable >>= expectFailure (\err -> case err of
          ResponseError (UnsuccessfulStatus status) -> do
            statusCode status `shouldBe` 429
            statusMessage status `shouldBe` "Rate limit from fixture"
          other -> expectationFailure (show other))) replies

    it "retains the original socket I/O error from a successful response body" $
      expectBodyException (mkIOError eofErrorType "fixture socket read" Nothing Nothing)

    it "retains the original TLS error from a successful response body" $
      expectBodyException (TLS.Terminated True "fixture TLS read" TLS.Error_EOF)

    it "propagates cancellation during an HTTP body read and closes the response" $ within $ do
      reading <- newEmptyMVar
      release <- newEmptyMVar
      closed <- newIORef False
      let readRest = putMVar reading () >> takeMVar release
      client <- clientWithHttpResponse partialSuccess readRest (writeIORef closed True)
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
      manager <- newManager settings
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
        [warm, failed, resent] -> do
          failed `shouldBe` warm
          resent `shouldBe` failed
        _ -> expectationFailure "Expected one request per execute call"
      readIORef connections `shouldReturn` 2

  describe "shared pacing" $ do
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
            when (count == 0) (putMVar waiting duration >> takeMVar holdWait)
            delay clock duration}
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

-- Supply raw HTTP bytes to the production adapter without using the network.
clientWithHttpResponse :: BS.ByteString -> IO BS.ByteString -> IO () -> IO Client
clientWithHttpResponse initial readRest close = do
  clock <- virtualClock
  let open _ _ _ = do
        firstRead <- newIORef (Just initial)
        let readChunk = atomicModifyIORef' firstRead (\chunk -> (Nothing, chunk)) >>= maybe readRest pure
        makeConnection readChunk (const (pure ())) close
      settings = managerSetProxy noProxy clientManagerSettings {managerTlsConnection = pure open}
  manager <- newManager settings
  expectRight =<< clientWithTransport exampleIdentity clock (sendHttp manager)

expectBodyException :: (Exception e, Eq e) => e -> Expectation
expectBodyException expected = within $ do
  client <- clientWithHttpResponse partialSuccess (throwIO expected) (pure ())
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
