# SEC EDGAR client manual

Start with [Read the first available 8-K](read-filing.md). It shows the
three filing outcomes using recorded responses. The tutorial suite begins
with that walkthrough and continues with these lessons.

| If you want to… | Read |
| --- | --- |
| Find an older accession across advertised files | [Filing history](filing-history.md) |
| Start with a ticker and find an annual report | [Latest annual filing](latest-annual-filing.md) |
| Resolve several tickers with a single download | [Ticker lookup](ticker-lookup.md) |
| Trace one reported balance through several filings | [Company Concept](company-concept.md) |
| Discover measures and units for one company | [Company Facts](company-facts.md) |
| Compare companies and trace a row to its source filing | [Frames](frames.md) |
| Decide what to tell the caller when a request fails | [Handling failures](failures.md) |
| Reproduce a session and check traffic control offline | [Replay and pacing](replay-and-pacing.md) |
| Configure the same caller for live HTTPS | [Live setup](live-setup.md) |

Use the [offline runner](../README.md#read-a-filing-offline) for the recorded
session. Live setup is an opt-in application step.

## Public interface

Import `SEC.Edgar.Client` from the main `sec-edgar-client` library. Import
`Cik`, `Filing` and their accessors from `SEC.Edgar`. The [public API
guide at the pinned revision](https://github.com/black-belt-badger/sec-edgar-api/blob/7707a70e6a41b6a02dab1a6e03d5d5cfc7d0e51f/manual/README.md#choose-an-operation)
describes the prepared operations in `SEC.Edgar.Operations`.
Preparation, response interpretation and filing URL construction are pure.

| Client export | What it does |
| --- | --- |
| `Client`, `newClient` | Construct and reuse a managed HTTPS client with a configured User-Agent and shared pacing state. |
| `execute` | Send the GET from an `Operation a` and interpret the response as `Either ClientError a` inside `IO`. |
| `recentFilings` | Execute `prepareSubmissions` for one CIK and return the recent filings in SEC source order. |
| `filingHistory` | Read recent rows and every advertised historical file for one CIK in source order, preserving overlaps. |
| `HistoryError` | Identify a failed index or historical filename and preserve the underlying `ClientError`. |
| `readPrimaryDocument` | Fetch the validated document URL and return the document bytes. If the filing has no URL, return `Right Nothing` without sending a request. |
| `readCompleteSubmission` | Read the index and advertised text explicitly, even with no primary URL. See [the offline comparison](../derived/user/documents.md). |
| `CompleteSubmission` | Hold the successful result for a single filing. |
| `completeFiling` | Recover the original filing. |
| `completeUrl` | Read the advertised complete submission URL. |
| `completeBytes` | Read the whole content-decoded body before parsing. |
| `ClientError` | Distinguish invalid identity, transport errors and response errors. See [Handling failures](failures.md). |

All sending functions attach the configured identity and use the same
125 ms minimum interval between transport starts on one client. Each GET
makes one attempt with redirects disabled. See [Live setup](live-setup.md)
for identification and application-wide traffic coordination.

The exported names above are library functions and types. `firstEightK`
and `latestAnnual` are tutorial helpers that compose the public functions.
`RecordedSession` and the private `client-internal` sublibrary supply test
transport and time to the packaged runner and Hspec. A downstream program
can replay responses through `interpretResponse` using [public imports
only](downstream.md).

## Haddock

Open the generated package's module index and select `SEC.Edgar.Client`.
The module page links to the operation guide and describes the Client
functions and error constructors. See the [contributor verification
command](../CONTRIBUTING.md#verify-and-reproduce-ci) to generate local
Haddock and find its output directory.
