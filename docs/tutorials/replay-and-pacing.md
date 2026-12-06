# Replay a session and check shared request pacing

Take the two-request [annual filing lookup](latest-annual-filing.md). Before running it live, you can check which requests it sends, which identity it attaches on both hosts and how it paces the sends. Run `stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials` for the recorded session or `stack --system-ghc --no-install-ghc --lock-file error-on-write test --ghc-options=-Werror` for the Hspec assertions.

### Replay the success

The recording transport checks the method, host, path and identifying header against its script and records the virtual send time. For `latestAnnual client "SBUX"`, it expects two GETs.

| Expected request, in order | Response to return |
| --- | --- |
| GET `www.sec.gov/files/company_tickers.json` | HTTP 200, [company_tickers.json](../../examples/responses/company_tickers.json) |
| GET `data.sec.gov/submissions/CIK0000829224.json` | HTTP 200, [submissions.json](../../examples/responses/submissions.json) |

The result contains accession `0000829224-25-000114`. Both requests carry the same synthetic identity exactly once. The Hspec version also returns an empty catalogue for `Right UnknownTicker`, gives two distinct issuer choices for a collision and returns a status error when the submissions request gets HTTP 429. [Replay support](../../examples/RecordedSession.hs) · [Tutorial tests](../../test/TutorialSpec.hs)

### Make two callers contend for the same client

One manager and one monotonic scheduler serve both hosts and all operations. The minimum interval of 125 ms applies to transport starts. A response can remain open when the next request starts. A new process or a separately constructed client has independent pacing state. Coordinate traffic across clients at the application level when they share a network identity. [Live setup](live-setup.md)

Hspec holds a ticker response open while a separate caller starts a submissions request. The test drives time through the injected clock and checks actual transport entries. It also cancels a caller during pacing and during response handling, then checks that the next request can start on schedule. [Client tests](../../test/ClientSpec.hs)
