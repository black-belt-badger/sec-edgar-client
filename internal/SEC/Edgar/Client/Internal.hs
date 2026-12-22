module SEC.Edgar.Client.Internal
  ( Client
  , ClientError(..)
  , newClient
  , execute
  , recentFilings
  , readPrimaryDocument
  , Clock(..)
  , Transport
  , clientWithTransport
  , clientManagerSettings
  , sendHttp
  ) where

import Control.Concurrent (MVar, newMVar, putMVar, takeMVar, threadDelay)
import Control.Exception (finally, mask, mask_, try)
import Control.Monad (unless, when)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as Lazy
import Data.IORef (atomicModifyIORef', newIORef)
import qualified Data.Text as Text
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import Network.HTTP.Client
import Network.HTTP.Client.Internal (mWrapException)
import Network.HTTP.Client.TLS (tlsManagerSettings)
import Network.HTTP.Types.Header (hUserAgent)
import Network.HTTP.Types.Status (Status, statusIsSuccessful)
import SEC.Edgar (Cik, Filing, documentUrl)
import SEC.Edgar.Operations
  (Operation, OperationError(UnsuccessfulStatus), interpretResponse, operationRequest, prepareSubmissions)

-- | An HTTPS client with a shared manager, User-Agent and request scheduler.
-- Reuse it across requests and threads.
newtype Client = Client (Request -> IO (Status, Lazy.ByteString))

-- | Configuration, HTTP transport and operation response failures.
data ClientError
  = InvalidIdentity               -- ^ The User-Agent is blank or contains bytes outside printable ASCII.
  | TransportError HttpException  -- ^ The underlying HTTP exception, including failures while reading a body.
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
      manager <- newManager clientManagerSettings
      Right <$> makeClient agent systemClock (sendHttp manager)
  | otherwise = pure (Left InvalidIdentity)

clientManagerSettings :: ManagerSettings
clientManagerSettings = tlsManagerSettings {managerRetryableException = const False}

sendHttp :: Manager -> Transport
sendHttp manager request started = do
  started
  withResponse request manager $ \response -> do
    let status = responseStatus response
    -- http-client applies the manager's wrapper when opening the response.
    -- Apply it here too so socket and TLS failures during reads are typed.
    body <- if statusIsSuccessful status
      then mWrapException manager request $
        Lazy.fromChunks <$> brConsume (responseBody response)
      else pure Lazy.empty
    pure (status, body)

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
-- successful response body to the API interpreter. Asynchronous cancellation
-- propagates to the caller.
execute :: Client -> Operation a -> IO (Either ClientError a)
execute client operation =
  executeRequest client (pure (operationRequest operation)) (interpretResponse operation)

-- | Execute the prepared submissions request for one CIK. Return the filings
-- in the order of the SEC's recent submissions rows.
recentFilings :: Client -> Cik -> IO (Either ClientError [Filing])
recentFilings client = execute client . prepareSubmissions

-- | Fetch the document at the validated archive URL. A successful response
-- returns @Right (Just bytes)@ without interpreting the body. A filing without
-- a primary document returns @Right Nothing@ without a request. An
-- unsuccessful status returns 'ResponseError' with 'UnsuccessfulStatus'.
readPrimaryDocument :: Client -> Filing -> IO (Either ClientError (Maybe Lazy.ByteString))
readPrimaryDocument client filing = case documentUrl filing of
  Nothing -> pure (Right Nothing)
  Just url -> executeRequest client (parseRequest (Text.unpack url)) $ \status body ->
    if statusIsSuccessful status
      then Right (Just body)
      else Left (UnsuccessfulStatus status)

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
  elapsed <- subtract lastTime <$> monotonicTime clock
  let interval = 125000000
  when (elapsed < interval) $ do
    delay clock (interval - elapsed)
    waitForSlot clock previous
