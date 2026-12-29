# Move a caller to live HTTPS

To use the annual filing example with live data, construct its client with `Client.newClient`. Supply an identifying User-Agent for your application, including an organization name and a monitored contact email. The SEC data routes use public information and require no API key.
[SEC EDGAR access and fair access guidance](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data)

### Construct one client at startup

The constructor is `newClient :: ByteString -> IO (Either ClientError Client)`. Read the identity from deployment configuration. Here `SEC_USER_AGENT` is an application convention. Set it in the application's environment. Replace both placeholders with
your organization's identifying name and a monitored address before a live run.

```sh
export SEC_USER_AGENT='Example Organization contact@example.invalid'
```

The [compiled example](../examples/LiveSetup.hs) distinguishes an absent
setting from a rejected value.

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

The constructor rejects blank values and bytes outside printable ASCII before any SEC request. The operator supplies accurate contact information. Store the resulting client in the application environment and reuse it across calls and threads. Use the same client for `Client.execute`, `Client.recentFilings`, `Client.filingHistory`, and `Client.readPrimaryDocument`.

### Make the first live run explicit

After opting into live mode, call `openConfiguredClient`. On `Right client`, pass it to `latestAnnual client "SBUX"`. Print the filing date, accession and document URL if a recent annual report is found. The two requests go to `www.sec.gov` and `data.sec.gov`. For document bytes, pass that same client and a CIK to the [`firstEightK` example](read-filing.md). A newer live filing than the recorded example is a valid result.

The [offline tutorial runner](../README.md#read-a-filing-offline) uses recordings. To make live requests, call [`openConfiguredClient`](../examples/LiveSetup.hs) from your application. When live operation is selected, a missing configuration or failed request should be visible to the caller. Creating a fresh client for every ticker would create independent pacing state. If several services or agent processes fetch SEC data, coordinate that traffic at the application level. A single client’s local scheduler can only see its own sends. [Pacing walkthrough](replay-and-pacing.md) · [Handle an HTTP failure](failures.md)
