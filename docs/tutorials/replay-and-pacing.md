# Replay a session and check shared request pacing

Take the two-request [annual filing lookup](latest-annual-filing.md). Before running it live, you want to know whether it sends the right requests, attaches the configured identity on both hosts, and waits before starting a second request. A recorded transport lets you observe those things on a developer machine or in CI.

### Replay the success

Use one client with a recording transport and a monotonic clock under test control. Supply a synthetic printable identity. Capture the method, host, path, identifying header and virtual send time when the transport starts each request. Match fixture responses by method, host and path. An unexpected or extra request should fail the test, even if a fixture remains in the queue.

| Expected request, in order | Response to return |
| --- | --- |
| GET `www.sec.gov/files/company_tickers.json` | HTTP 200, [company_tickers.json](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/company_tickers.json) |
| GET `data.sec.gov/submissions/CIK0000829224.json` | HTTP 200, [submissions.json](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/submissions.json) |

1. Pass the recording client to the same `latestAnnual client "SBUX"` used by the application.
2. Assert that the accession is `0000829224-25-000114`, the trace has exactly those two requests in order, and both requests have the synthetic identity exactly once.
3. Replace the first response with an empty catalogue (`{}`). You should see `Right UnknownTicker` and exactly one request. Repeat with a synthetic two-CIK collision and check that both candidates reach the caller.
4. Restore the first response. Return HTTP 429 on the second request. Expect a status error after two sends. An automatic retry would appear as a third send.

### Inspect the recorded exchange today

From the pinned API checkout in the [tutorial index](README.md#what-you-can-run-today), open its library REPL:

```bash
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib
```

Paste the following commands at the GHCi prompt. The success patterns here are assertions about the two known captures. The application version handles all lookup outcomes in [the first tutorial](latest-annual-filing.md).

```ghci
:set -XOverloadedStrings
import qualified Data.ByteString.Lazy as B
import Network.HTTP.Client (getUri)
import Network.HTTP.Types.Status (status200)
import SEC.Edgar (accession)
import SEC.Edgar.Operations
tickerBody <- B.readFile "examples/responses/company_tickers.json"
let Right table = interpretResponse prepareTickerTable status200 tickerBody
let UniqueMatch issuer = lookupTicker "SBUX" table
let submissions = prepareSubmissions (issuerCik issuer)
print (getUri (operationRequest submissions))
filingBody <- B.readFile "examples/responses/submissions.json"
print (map accession <$> interpretResponse submissions status200 filingBody)
```

Expect a URL ending in `/submissions/CIK0000829224.json` and two accessions, first `0000829224-25-000114` and then `0000829224-24-000057`. This exercise runs the real decoder. Observing client send times requires the future transport described below.

### Make two callers contend for the same client

The older filing client spaces request starts by 125 ms. Use that as the proposed per-client default. A single shared manager and scheduler serve both hosts and all operations. Each process or separately constructed client has its own state. The interval is a local design choice, and an operator must account for other traffic sharing the same network identity. [Existing filing client](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/src/SEC/Edgar.hs)

Start virtual time at zero. Release two ready callers together, one requesting Company Facts and the other Frames, using the same client. Hold the first response open. Let the scheduler advance virtual time when waiting and record the instant each send begins.

| Observation | Expected result for the proposed client |
| --- | --- |
| First send | Starts immediately on an idle client |
| Second send | Starts at least 125 ms after the first, even across different operations |
| First response is still open | Second request may start when its pacing interval expires |
| Order under contention | Either caller may acquire the first slot |

A real thread sleep makes this test both slower and harder to interpret. Measure the transport starts with the fake clock. Checking only that a delay function was called would miss two concurrent requests starting together. The shape of the test-only constructor is an implementation decision. The public example continues to take an ordinary `Client`.

Once the client exists, run the shared examples through Hspec from `./scripts/verify.sh`, with the fake transport and clock. Today that command runs the bootstrap smoke test. To inspect the recorded operation payloads today, use the [working upstream command](README.md#what-you-can-run-today).
