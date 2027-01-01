# Client filing history and document retrieval

[BBB #148](https://github.com/black-belt-badger/black-belt-badger/issues/148)
covers CLIENT-07–12 here, following the [approved requirements](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983)
and [Client #68](https://github.com/black-belt-badger/sec-edgar-client/pull/68).
The [behavior inventory](../../ci/liquid/behaviors.tsv) links the obligations
to the model and offline public calls.

## Bounds

[Retrieval.qnt](Retrieval.qnt) follows one operation at a time on a single
Client. The driver resets its state between 23 fixed cases. Within a case,
each request has a ready state, one abstract GET start and a response or
cancellation. A successful root or index can schedule a later GET. History
holds at most three descriptors and appends their batches in order. A failure
or cancellation finishes the operation with only that outcome and the GETs
already started. The GET labels stand for prepared URLs and the returned
row, filing, URI, cause and byte labels stand for exact identities within
the examples. Only the successful history examples expose row order
and multiplicity. Request labels 017, 001 and 002 abbreviate issuer-bound
historical filenames.

The inputs represent replies at the boundary with published
`sec-edgar-api` 0.1.3.1 and the Client transport. The model uses decoded
metadata, validated links and classified failures as inputs. Hspec uses the
actual API decoder with the recorded or synthetic fixtures in the checkout.
The complete-submission replay supplies decoded entity bytes and compares
the entire returned submission, including the original filing and advertised
URL. Its separate parse of the nine-document fixture is a caller operation.

The cancellation cases study the application outcome after a GET starts.
History interrupts a blocked injected transport with `AsyncCancelled`.
The complete-submission examples inject `ThreadKilled` at the selected GET.
Pacing admission, cancellation before start publication and timestamp
recovery are covered by the [pacing evidence](../pacing/README.md).
The [transport evidence](../transport/README.md) covers HTTP decisions and
physical response cleanup, including closure while a gzip trailer is
outstanding. Each GET here is one logical operation attempt. The model has
no clocks, competing callers, HTTP framing, gzip implementation or
physical resource state. The bounded checks and Hspec replays cover their
respective cases. They give no equivalence claim for all schedules or inputs.

## Public offline replay

[FilingHistorySpec](../../test/FilingHistorySpec.hs) and
[ReadFilingSpec](../../test/ReadFilingSpec.hs) call the public Client functions.
Their [scripted transport](../../examples/RecordedSession.hs) rejects an
extra, missing or out-of-order request. The virtual times observe the shared
Client at each start. The case IDs below identify observations within the
named examples, including where an example exercises more than one call.

| Case | Expected observation | Hspec example or input |
| --- | --- | --- |
| R00 | Recent rows with omitted files, one root GET | “returns recent rows in source order without a files field” |
| R01 | Recent rows with advertised files, one root GET | Recent call in “misses the target in recent rows, then reads both advertised files on the same client” |
| R02 | Recent rows from an explicit empty file list, one root GET | “returns just the recent rows with one GET for an explicit empty file list” |
| R03 | Root, 017, 001, 017. Stable batches with overlapping accessions and repeated rows | “retains overlapping rows and repeated descriptors in advertised order” |
| R04 | Root `InvalidPayload` for missing files | “does not treat an omitted files field as an empty list” |
| R05 | Root HTTP 503 | “preserves the root's HTTP failure without reading files” |
| R06 | File 001 connection timeout, no file 002 | “preserves a transport failure on the first file and stops before the second” |
| R07 | File 001 HTTP 404 after 017 succeeds, no repeated 017 or partial rows | “after a successful 017, stops on 001's 404 before the repeated 017” |
| R08 | File 002 `InvalidPayload` for unequal columns after 001 succeeds | “rejects a second file with a missing document cell instead of truncating the rows” |
| R09 | Cancellation while reading 001, no file 002 | “propagates cancellation in file 001 and consumes its pacing slot without starting 002” |
| R10 | No GET, `Nothing` | “sends no GET for the December 1996 Starbucks 10-K” |
| R11 | One primary GET, `Just` empty bytes | “returns present empty bytes for a known URL after one GET” |
| R12 | One primary GET, `Just` intact bytes | Archive call in “takes the first readable 8-K in source order and shares request policy with a prepared GET” |
| R13 | One legacy primary GET, HTTP 404, no fallback | “returns the legacy document's 404 without a fallback GET” |
| R14 | Primary GET preserves original transport failure | Archive call in “returns the original archive transport exception” |
| R15 | Index, advertised nested text. Blank-name filing, URI and entire bytes | “reads the blank-name 1996 filing in two paced GETs and preserves all nine documents” |
| R16 | Index, advertised flat text. Named-primary filing, URI and entire bytes | “uses a flat complete-text route advertised by the index even with a named primary” |
| R17 | `InvalidPayload` after only the index GET | Unrelated index in “stops at a partial or unrelated index and retains HTTP or validation failures on the text GET” |
| R18 | Index cancellation escapes after one GET | “propagates index cancellation before requesting the complete text” |
| R19–R20 | Index then text, preserving HTTP 403 or text validation failure | 403 and truncated 200 in “stops at a partial or unrelated index and retains HTTP or validation failures on the text GET” |
| R21–R22 | Index then text, preserving connection timeout or cancellation | “propagates cancellation and preserves an archive transport error on the second request” |

## Check the model

Use the [pinned tools and launcher](../pacing/README.md) from the Git
checkout. The retrieval mode checks the retrieval model alone. CI checks
the exact PR head, proposed merge and main push. The exact-SHA command
requires a clean checkout.

```sh
quint typecheck design/retrieval/Retrieval.qnt
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-pacing --retrieval
stack --system-ghc --no-install-ghc --lock-file error-on-write test \
  --test-arguments='--seed=9124'
```

The ordinary search must exhaust 98 generated and 98 distinct states with
zero queued. `requestPrefixes` checks GET order while the operation runs,
`noEarlyResult` checks that nothing has been returned before completion,
and `exactObservations` compares the entire terminal observation with the
separate oracle. `noCompleteReplay` deliberately denies the last terminal
driver state. TLC must exit 12 for that invariant and show every terminal
case R00–R22 in order under the ordinary transitions.

Each control changes a decision in those transitions. TLC must exit 12 for
`exactObservations` and return the specified terminal case, complete GET
trace and result. The checker rejects other errors and unrelated traces.

| Control step | Case | Faulty terminal observation |
| --- | --- | --- |
| `dropRepeatsStep` | R03 | GETs end at 001 and the last 017 batch is missing |
| `collapseRowsStep` | R03 | All GETs occur but only rows `r1, a2` remain |
| `hideMissingStep` | R04 | The root succeeds with recent rows |
| `continueHistoryStep` | R07 | After failing 001, a second 017 GET and a successful result containing both 017 batches |
| `swallowCancelStep` | R09 | A returned connection timeout instead of cancellation |
| `conflateEmptyStep` | R11 | One primary GET returns absence |
| `fallbackStep` | R13 | The legacy 404 triggers a fallback GET and returns different bytes |
| `synthesizeUrlStep` | R16 | The GET and result use the nested URI despite the flat link |
| `extractDocumentStep` | R15 | A selected document replaces the complete bytes |
