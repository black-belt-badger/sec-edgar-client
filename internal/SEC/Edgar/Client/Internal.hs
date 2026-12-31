{-# LANGUAGE OverloadedStrings #-}

module SEC.Edgar.Client.Internal
  ( Client
  , ClientError(..)
  , newClient
  , execute
  , recentFilings
  , filingHistory
  , HistoryError(..)
  , readPrimaryDocument, readCompleteSubmission
  , CompleteSubmission, completeFiling, completeUrl, completeBytes
  , Clock(..)
  , Transport
  , clientWithTransport
  , newClientManager
  , clientManagerSettings
  , sendHttp
  ) where

import qualified Codec.Compression.Zlib.Internal as Zlib
import Control.Concurrent (MVar, newMVar, putMVar, takeMVar, threadDelay)
import Control.Exception (finally, mask, mask_, throwIO, toException, try)
import Control.Monad (unless, when)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Char8 as BS8
import qualified Data.ByteString.Lazy as Lazy
import Data.Char (toLower)
import Data.IORef (atomicModifyIORef', newIORef, writeIORef)
import qualified Data.Text as Text
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import Network.HTTP.Client
import Network.HTTP.Client.Internal (mWrapException)
import qualified Network.HTTP.Client.Internal as HTTP
import Network.HTTP.Client.TLS (tlsManagerSettings)
import Network.HTTP.Types.Header (hContentEncoding, hUserAgent)
import Network.HTTP.Types.Status (Status, statusIsSuccessful)
import SEC.Edgar (Cik, Filing, documentUrl)
import SEC.Edgar.Operations
  ( Operation, OperationError(UnsuccessfulStatus), interpretResponse, operationRequest
  , historicalFileName, indexFiles, indexRecent, prepareHistoricalFile
  , prepareCompleteSubmissionIndex, completeSubmissionUrl, prepareCompleteSubmission
  , prepareSubmissions, prepareSubmissionsIndex
  )

-- | An HTTPS client with a shared manager, User-Agent and request scheduler.
-- Reuse it across requests and threads.
newtype Client = Client (Request -> IO (Status, Lazy.ByteString))

-- | Configuration, HTTP transport and operation response failures.
data ClientError
  = InvalidIdentity               -- ^ The User-Agent is blank or contains bytes outside printable ASCII.
  | TransportError HttpException  -- ^ An HTTP exception, including failures reading or validating a successful body.
  | ResponseError OperationError   -- ^ An unsuccessful status, invalid JSON or invalid operation payload.

instance Show ClientError where
  show InvalidIdentity = "InvalidIdentity"
  show (TransportError _) = "TransportError <HTTP exception>"
  show (ResponseError err) = "ResponseError (" ++ show err ++ ")"

-- | Monotonic time and delays, both in nanoseconds.
data Clock = Clock
  { monotonicTime :: IO Word64
  , delay :: Word64 -> IO ()
  }

-- | Call the start action synchronously at transport entry, before waiting for
-- a response. Starting completes the pacing hand-off to the next caller.
type Transport = Request -> IO () -> IO (Status, Lazy.ByteString)

-- | Construct one client per application environment. Supply a printable
-- ASCII User-Agent with an organization and monitored contact email.
-- Validating the identity and constructing the client send no SEC requests.
newClient :: ByteString -> IO (Either ClientError Client)
newClient agent
  | validIdentity agent = do
      manager <- newClientManager clientManagerSettings
      Right <$> makeClient agent systemClock (sendHttp manager)
  | otherwise = pure (Left InvalidIdentity)

clientManagerSettings :: ManagerSettings
clientManagerSettings = tlsManagerSettings {managerRetryableException = const False}

-- Both public operations send bodyless HTTPS GETs. Filter interim header
-- sections before http-client can release their connection back to the pool.
-- The manager still owns TLS, proxy setup, the header timeout and final body.
newClientManager :: ManagerSettings -> IO Manager
newClientManager settings = newManager settings
  { managerTlsConnection = do
      connect <- managerTlsConnection settings
      pure $ \addr name targetPort -> connect addr name targetPort >>= wrap
  , HTTP.managerTlsProxyConnection = do
      connect <- HTTP.managerTlsProxyConnection settings
      pure $ \tunnel check name addr proxyName targetPort ->
        connect tunnel check name addr proxyName targetPort >>= wrap
  }
  where
    wrap conn = do
      awaitingStatus <- newIORef False
      let write bytes = HTTP.connectionWrite conn bytes >> writeIORef awaitingStatus True
          readChunk = do
            firstRead <- atomicModifyIORef' awaitingStatus (\pending -> (False, pending))
            if firstRead then nextStatus conn (3 :: Int) else HTTP.connectionRead conn
      pure conn {HTTP.connectionRead = readChunk, HTTP.connectionWrite = write}

    nextStatus conn blankAllowance = do
      bytes <- HTTP.connectionRead conn
      if BS.null bytes then pure bytes else do
        line <- HTTP.connectionReadLineWith headerLimit conn bytes
        if BS.null line && blankAllowance > 0 then nextStatus conn (blankAllowance - 1)
        else if interim line then do
          -- Let http-client parse and limit the fields as an ordinary header
          -- section. Its special 100/103 handling could consume the next one.
          HTTP.connectionUnreadLine conn "HTTP/1.1 102 Processing"
          _ <- HTTP.parseStatusHeaders headerLimit (HTTP.managerMaxNumberHeaders settings)
                 conn Nothing (const (pure ())) Nothing
          nextStatus conn 3
        else pure (line <> "\r\n")

    headerLimit = HTTP.managerMaxHeaderLength settings
    interim line = case BS8.split ' ' line of
      version : rest | version == "HTTP/1.0" || version == "HTTP/1.1" ->
        case dropWhile BS.null rest of
          code : _ -> BS.length code == 3 && BS.head code == 49 && code /= "101"
                      && BS.all (\b -> b >= 48 && b <= 57) code
          _ -> False
      _ -> False

sendHttp :: Manager -> Transport
sendHttp manager original started = do
  started
  -- Keep http-client's transfer framing and read the encoded entity ourselves.
  let request = original {decompress = const False}
  withResponse request manager $ \response -> do
    let status = responseStatus response
    -- http-client applies the manager's wrapper when opening the response.
    -- Apply it here too so socket and TLS failures during reads are typed.
    body <- if statusIsSuccessful status
      then mWrapException manager request $
        readResponseBody request response
      else pure Lazy.empty
    pure (status, body)

readResponseBody :: Request -> Response BodyReader -> IO Lazy.ByteString
readResponseBody request response =
  case bodyCoding [value | (name, value) <- responseHeaders response, name == hContentEncoding] of
    IdentityBody -> readIdentity
    GzipBody -> collect [] (Zlib.decompressIO Zlib.gzipFormat params)
    UnsupportedBody -> invalid "Unsupported Content-Encoding"
  where
    reader = responseBody response
    readIdentity = Lazy.fromChunks <$> brConsume reader
    params = Zlib.defaultDecompressParams {Zlib.decompressAllMembers = True}
    invalid = throwIO . HttpExceptionRequest request . InternalException . toException . userError

    -- Drive the decoder through HTTP body EOF, every gzip trailer and any
    -- following member before handing decoded chunks to the caller.
    -- Protect zlib's state transitions, including finalizer registration,
    -- while keeping wire reads interruptible.
    collect chunks stream = case stream of
      Zlib.DecompressInputRequired supply -> do
        chunk <- brRead reader
        mask_ (supply chunk) >>= collect chunks
      Zlib.DecompressOutputAvailable chunk next -> mask_ next >>= collect (chunk : chunks)
      Zlib.DecompressStreamEnd unused
        | BS.null unused -> pure (Lazy.fromChunks (reverse chunks))
        | otherwise -> invalid "Data after the last gzip member"
      Zlib.DecompressStreamError err -> invalid ("Invalid gzip response: " ++ show err)

data BodyCoding = IdentityBody | GzipBody | UnsupportedBody

-- Discriminate the three routes for the field-count contract.
{-@ measure codingCountClass :: BodyCoding -> Int
    { codingCountClass IdentityBody = 0
    ; codingCountClass GzipBody = 1
    ; codingCountClass UnsupportedBody = 2
    }
  @-}

{-@ bodyCoding :: fields:[ByteString] -> {v:BodyCoding |
      (len fields == 0 => codingCountClass v == 0)
      && (len fields > 1 => codingCountClass v == 2)} @-}
bodyCoding :: [ByteString] -> BodyCoding
bodyCoding [] = IdentityBody
bodyCoding [value]
  | coding == "identity" = IdentityBody
  | coding == "gzip" = GzipBody
  | otherwise = UnsupportedBody
  where
    coding = BS8.map toLower (BS8.dropWhileEnd ows (BS8.dropWhile ows value))
    ows char = char == ' ' || char == '\t'
bodyCoding (_ : _ : _) = UnsupportedBody

systemClock :: Clock
systemClock = Clock getMonotonicTimeNSec $ \nanoseconds ->
  threadDelay (fromIntegral ((nanoseconds + 999) `div` 1000))

clientWithTransport :: ByteString -> Clock -> Transport -> IO (Either ClientError Client)
clientWithTransport agent clock transport
  | validIdentity agent = Right <$> makeClient agent clock transport
  | otherwise = pure (Left InvalidIdentity)

validIdentity :: ByteString -> Bool
validIdentity agent = BS.any (> 32) agent && BS.all (\byte -> byte >= 32 && byte <= 126) agent

makeClient :: ByteString -> Clock -> Transport -> IO Client
makeClient agent clock transport = do
  lastStart <- newMVar Nothing
  pure $ Client $ \request -> paced clock lastStart (transport (configureRequest request))
  where
    configureRequest request = request
      { requestHeaders = (hUserAgent, agent) : filter ((/= hUserAgent) . fst) (requestHeaders request)
      , redirectCount = 0
      , checkResponse = \_ _ -> pure ()
      }

-- | Execute the prepared request once and pass the original status and any
-- successful response body to the API interpreter. Successful bodies support
-- absent Content-Encoding or one identity or gzip coding (case-insensitive).
-- Every gzip member must validate and trailing data is rejected. Unsupported
-- encodings and invalid bodies return 'TransportError'. Asynchronous
-- cancellation propagates to the caller.
execute :: Client -> Operation a -> IO (Either ClientError a)
execute client operation =
  executeRequest client (pure (operationRequest operation)) (interpretResponse operation)

-- | Execute the prepared submissions request for one CIK. Return the filings
-- in the order of the SEC's recent submissions rows.
recentFilings :: Client -> Cik -> IO (Either ClientError [Filing])
recentFilings client = execute client . prepareSubmissions

-- | The first failed request in 'filingHistory', with its original cause.
data HistoryError
  = SubmissionsIndexError ClientError        -- ^ The issuer's root request failed.
  | HistoricalFileError Text.Text ClientError -- ^ The named historical file failed.
  deriving (Show)

-- | Fetch the recent rows followed by every file advertised by the issuer,
-- in descriptor order. Preserve source order and all overlapping accessions.
-- An empty file list costs one request. Each request uses 'execute' on the
-- same client. Stop at the first failure without returning partial rows.
-- Asynchronous cancellation propagates to the caller.
filingHistory :: Client -> Cik -> IO (Either HistoryError [Filing])
filingHistory client cik = do
  result <- execute client (prepareSubmissionsIndex cik)
  case result of
    Left err -> pure (Left (SubmissionsIndexError err))
    Right index -> fetch [indexRecent index] (indexFiles index)
  where
    fetch batches [] = pure (Right (foldr appendFilingBatch [] (reverse batches)))
    fetch batches (file : rest) = do
      result <- execute client (prepareHistoricalFile file)
      case result of
        Left err -> pure (Left (HistoricalFileError (historicalFileName file) err))
        Right rows -> fetch (rows : batches) rest

{-@ appendFilingBatch :: batch:[Filing] -> later:[Filing]
      -> {rows:[Filing] | len rows == len batch + len later} @-}
appendFilingBatch :: [Filing] -> [Filing] -> [Filing]
appendFilingBatch [] later = later
appendFilingBatch (row : rest) later = row : appendFilingBatch rest later

-- | Fetch the document at the validated archive URL. A successful response
-- returns @Right (Just bytes)@ after the same body validation and content
-- decoding as 'execute', without interpreting the document. A filing without
-- a primary document returns @Right Nothing@ without a request. An
-- unsuccessful status returns 'ResponseError' with 'UnsuccessfulStatus'.
readPrimaryDocument :: Client -> Filing -> IO (Either ClientError (Maybe Lazy.ByteString))
readPrimaryDocument client filing = case documentUrl filing of
  Nothing -> pure (Right Nothing)
  Just url -> executeRequest client (parseRequest (Text.unpack url)) $ \status body ->
    if statusIsSuccessful status
      then Right (Just body)
      else Left (UnsuccessfulStatus status)

-- | The requested filing, index-advertised source URL and all decoded bytes.
data CompleteSubmission = CompleteSubmission Filing Text.Text Lazy.ByteString
  deriving (Eq, Show)

-- | Filing whose accession was checked against the returned submission.
completeFiling :: CompleteSubmission -> Filing
completeFiling (CompleteSubmission filing _ _) = filing

-- | Verified complete-text URL from the filing index.
completeUrl :: CompleteSubmission -> Text.Text
completeUrl (CompleteSubmission _ url _) = url

-- | Content-decoded bytes, with original wrappers, exhibits and line endings.
completeBytes :: CompleteSubmission -> Lazy.ByteString
completeBytes (CompleteSubmission _ _ bytes) = bytes

-- | Retrieve the filing index, then the advertised complete submission. A
-- successful call makes two paced GETs even when the primary name is blank.
-- Stop at the first failure. Both requests use this client's normal identity,
-- decoding, cancellation and one-attempt policy.
readCompleteSubmission :: Client -> Filing -> IO (Either ClientError CompleteSubmission)
readCompleteSubmission client filing = do
  indexed <- execute client (prepareCompleteSubmissionIndex filing)
  case indexed of
    Left err -> pure (Left err)
    Right link -> do
      body <- execute client (prepareCompleteSubmission link)
      pure (CompleteSubmission filing (completeSubmissionUrl link) <$> body)

executeRequest
  :: Client
  -> IO Request
  -> (Status -> Lazy.ByteString -> Either OperationError a)
  -> IO (Either ClientError a)
executeRequest (Client send) request interpret = do
  result <- try (request >>= send)
  pure $ case result of
    Left exception -> Left (TransportError exception)
    Right (status, body) -> first ResponseError (interpret status body)

paced :: Clock -> MVar (Maybe Word64) -> (IO () -> IO a) -> IO a
paced clock lastStart send = mask $ \restore -> do
  released <- newIORef False
  previous <- takeMVar lastStart
  let release time = mask_ $ do
        alreadyReleased <- atomicModifyIORef' released (\done -> (True, done))
        unless alreadyReleased (putMVar lastStart time)
      started = monotonicTime clock >>= release . Just
  -- Cancellation before entry restores the old start. After entry, the next
  -- caller can proceed as soon as its interval elapses, even during this send.
  restore (waitForSlot clock previous >> send started) `finally` release previous

waitForSlot :: Clock -> Maybe Word64 -> IO ()
waitForSlot _ Nothing = pure ()
waitForSlot clock previous@(Just lastTime) = do
  -- Keep the clock subtraction in Word64, including its wraparound.
  elapsed <- subtract lastTime <$> monotonicTime clock
  let remaining = remainingDelay (toInteger elapsed)
  when (remaining > 0) $ do
    delay clock (fromInteger remaining)
    waitForSlot clock previous

-- This calculation starts after the clock subtraction. For the nonnegative
-- Word64 difference, the result fits in Word64 and can be passed to delay.
{-@ remainingDelay :: elapsed:{Integer | 0 <= elapsed} -> {v:Integer | 0 <= v && v <= 125000000
      && (elapsed < 125000000 => v + elapsed == 125000000)
      && (elapsed >= 125000000 => v == 0)} @-}
remainingDelay :: Integer -> Integer
remainingDelay elapsed
  | elapsed < interval = interval - elapsed
  | otherwise = 0
  where
    interval = 125000000
