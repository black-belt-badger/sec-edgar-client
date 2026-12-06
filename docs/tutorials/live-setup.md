# Move a caller to live HTTPS

To use the annual filing example with live data, construct its client with `Client.newClient`. Supply an identifying User-Agent for your application, including an organization name and a monitored contact email. The SEC data routes use public information and require no API key. [SEC access guidance and references](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/README.md)

### Construct one client at startup

The constructor is `newClient :: ByteString -> IO (Either ClientError Client)`. Read the identity from deployment configuration. Here `SEC_USER_AGENT` is an application convention. This fragment keeps it out of source control and preserves the distinction between a missing setting and a value the constructor rejects.

```haskell
import qualified Data.Text as Text
import Data.Text.Encoding (encodeUtf8)
import System.Environment (lookupEnv)
import qualified SEC.Edgar.Client as Client

openConfiguredClient :: IO (Either String Client.Client)
openConfiguredClient = do
  configured <- lookupEnv "SEC_USER_AGENT"
  case configured of
    Nothing -> pure (Left "Set SEC_USER_AGENT to your organization and contact email.")
    Just value -> do
      opened <- Client.newClient (encodeUtf8 (Text.pack value))
      pure $ case opened of
        Left _ -> Left "Could not initialize the SEC client. Check the identifying User-Agent."
        Right client -> Right client
```

The constructor rejects blank values and bytes outside printable ASCII before any SEC request. The operator supplies accurate contact information. Store the resulting client in the application environment and reuse it across calls and threads. The existing `SEC.Edgar.newClient` constructs the older filing-specific client. Import the new module qualified to make the choice explicit.

### Make the first live run explicit

After opting into live mode, call `openConfiguredClient`. On `Right client`, pass it to `latestAnnual client "SBUX"`. Print the filing date, accession and document URL if a recent annual report is found. The two requests go to `www.sec.gov` and `data.sec.gov`. A newer live filing than the recorded example is a valid result.

`stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials` uses recordings. To make live requests, call [`openConfiguredClient`](../../examples/LiveSetup.hs) from your application. When live operation is selected, a missing configuration or failed request should be visible to the caller. Creating a fresh client for every ticker would create independent pacing state. If several services or agent processes fetch SEC data, coordinate that traffic at the application level. A single client’s local scheduler can only see its own sends. [Pacing walkthrough](replay-and-pacing.md) · [Handle an HTTP failure](failures.md)
