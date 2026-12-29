# Find an accession beyond recent filings

For CIK `0000829224`, the [recorded root](../examples/responses/submissions-history.json)
has two recent filings. Neither has accession `0000829224-20-000001`.
Only the second advertised file contains it. This is the offline case for
[Client #30](https://github.com/black-belt-badger/sec-edgar-client/issues/30).
The [fixture notes](../examples/responses/README.md#filing-history) identify
the synthetic rows and the original SEC excerpt.

With the [build prerequisites](../CONTRIBUTING.md#build-prerequisites),
run this from the checkout or unpacked development archive.

```sh
runghc scripts/Tutorials.hs
```

Stack may download dependencies on first use. The [example](../examples/FilingHistory.hs)
replays every GET locally. It checks the following results and exits with
an error if a response or request differs.

```text
Recent filings
GET https://data.sec.gov/submissions/CIK0000829224.json
Missing from recent rows: 0000829224-20-000001

Filing history for CIK 0000829224
GET https://data.sec.gov/submissions/CIK0000829224.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-001.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-002.json
0000829224-25-000114
0000829224-24-000057
0000829224-23-000001
0000000123-20-000002
0000829224-20-000001
```

## Choose the scope

Use `recentFilings client cik` for one root GET. To search the full list
advertised by that issuer, pass the same configured client and CIK to
`filingHistory`. For example, an application can distinguish an absent
accession (`Right []`) from an incomplete search (`Left err`).

```haskell
import Data.Text (Text)
import SEC.Edgar (Cik, Filing, accession)
import SEC.Edgar.Client (Client, HistoryError, filingHistory)

findAccession :: Client -> Cik -> Text -> IO (Either HistoryError [Filing])
findAccession client cik number = do
  result <- filingHistory client cik
  pure (filter ((== number) . accession) <$> result)
```

The Client requests the root once, then reads each `filings.files` entry
in array order. It retains all rows in source order, recent first, including
overlapping accessions so callers can compare conflicting metadata. It
does no date sorting. An explicit empty list costs one GET, as shown for
CIK 123. A missing list fails index validation.

The [pinned API](https://github.com/black-belt-badger/sec-edgar-api/blob/8add567aad7d500335524f9a0f35ea761e9e9bc7/manual/README.md#read-advertised-submissions-files)
validates each name against the issuer and prepares its submissions URL.
The amendment in file 002 uses issuer `829224` in its document URL despite
the different accession prefix. No primary documents are downloaded.
Each operation goes through `execute` with the same identity, pacing and
response handling. The Client buffers the rows until all requests succeed.
Completeness covers the files advertised by this root. The separate GETs
do not provide an atomic snapshot.

## Recognize an incomplete search

The same command repeats the traversal twice, first substituting HTTP 404
for file 002, then returning HTTP 200 with [a short document column](../examples/responses/submissions-history-short.json).
Look for these two diagnostics among the GETs.

```text
CIK0000829224-submissions-002.json: HTTP 404
CIK0000829224-submissions-002.json: invalid payload (unequal column lengths)
```

Both calls return `Left (HistoricalFileError name cause)`. The first
cause is `ResponseError (UnsuccessfulStatus status)` and the second is
`ResponseError (InvalidPayload message)`. A failed root returns
`Left (SubmissionsIndexError cause)`. Processing stops on the first failure
and exposes no partial rows. Cancellation propagates as an exception.
See the [tests](../test/FilingHistorySpec.hs) and [downstream instructions](downstream.md#replay-history-from-the-development-archive)
for the development pin and published package boundary.
