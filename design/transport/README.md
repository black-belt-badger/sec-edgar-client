# Client transport and error outcomes

The [Quint model](Transport.qnt) covers CLIENT-01 and CLIENT-03–06 from the
[approved requirements](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983)
under [BBB #148](https://github.com/black-belt-badger/black-belt-badger/issues/148),
carrying forward the transport evidence from
[Client #67](https://github.com/black-belt-badger/sec-edgar-client/pull/67).
The [pacing model and replay](../pacing/README.md) own CLIENT-02 and the
slot accounting portion of CLIENT-11. That includes 125 ms spacing across
hosts, cancellation before start publication and retention of a published
start. Transport begins at the GET here. Its cancellation cases check the
exception and response lifetime after the GET.

## Bounds

Each case starts with a fresh observation and covers construction alone or
one public execution. The ordinary transition relation runs the 19 cases
in order so a single trace witnesses every terminal observation. The reset
between cases belongs to the test driver. The model represents one GET event
with its identifying User-Agent count, at most two interim statuses, one
final response or a dropped connection, and cancellation at either of two
blocked reads. Closure means releasing an acquired response; the model has
no socket pool. `interpretedPayload` tracks entry to API JSON or payload
handling. The API can produce `UnsuccessfulStatus` without doing either.

Hspec owns printable ASCII and exact header values, raw HTTP and transfer
framing, case and whitespace normalization, actual gzip bytes and member
trailers, diagnostics, and exception delivery and cleanup on scripted
connections. The gzip success class includes a valid concatenation of
members. The gzip tail transition must validate a complete stream before
releasing decoded bytes to the interpreter. The failure classes distinguish
a damaged later member and bytes after the last member. Charset, HTTP
upgrades, live TLS and SEC exchanges, arbitrary status sequences, timing,
scheduling and retrieval are outside this model.

## Cases and public witnesses

The names below refer to [ClientSpec](../../test/ClientSpec.hs). Wire examples
refer to the `wire bodies through execute` group. Every scripted wire case
using the shared response helper checks zero writes during injected client
construction and one GET with exactly the configured User-Agent value.
Public `newClient` witnesses validation and successful construction. The wire
counter uses the private injection seam since public `newClient` constructs
its own manager.

| Case | Requirement | Expected public outcome and Hspec witness |
| --- | --- | --- |
| T00 | CLIENT-01 | `Left InvalidIdentity`, zero GETs in the model. “rejects empty, space-only and non-printable identities” covers the input class. |
| T01 | CLIENT-01 | Successful construction with zero GETs. “accepts a printable non-space byte next to a space” and the shared wire setup check. |
| T02 | CLIENT-01, 03, 05 | One identifying User-Agent and `Right` with the expected ticker lookup in “accepts an unencoded body”. |
| T03 | CLIENT-05 | `Right` with the expected lookup in “accepts explicit identity”. |
| T04 | CLIENT-05 | `Right` with the expected lookup in “accepts the complete gzip control” and “accepts concatenated gzip members”. |
| T05 | CLIENT-03, 04 | 103 then 102 then 200 gives the final body and one GET in “reads the final 200 body with one GET”. |
| T06 | CLIENT-03, 04 | `ResponseError (UnsuccessfulStatus 302)`, one GET. The redirect half of “returns redirects as status errors and disables replay on a reused connection” checks the status and connection writes. |
| T07 | CLIENT-03, 04 | 103 then 102 then 429 gives `ResponseError (UnsuccessfulStatus 429)`, closes the response and sends one GET in “returns the final 429 with one GET and no replay”. “preserves the wire 429 status and reason phrase” also supplies invalid gzip and unsupported coding on 429. |
| T08 | CLIENT-03, 06 | The stale-connection half of the redirect/replay test observes `TransportError` with `NoResponseDataReceived` and one new GET on the reused connection. |
| T09 | CLIENT-05, 06 | `TransportError` in “rejects repeated Content-Encoding fields”. |
| T10 | CLIENT-05, 06 | `TransportError` in “rejects an unsupported content coding”. |
| T11 | CLIENT-05, 06 | `TransportError` in “rejects a following member with a corrupt trailer”, even though the decoded prefix could complete the JSON. |
| T12 | CLIENT-05, 06 | `TransportError` in “rejects trailing junk” and “rejects trailing gzip padding”. |
| T13 | CLIENT-05, 06 | `ResponseError (InvalidJson …)` for complete gzip in “distinguishes a truncated gzip member from malformed JSON in a valid member”. Its truncated control gives `TransportError`. |
| T14 | CLIENT-06 | `ResponseError (InvalidPayload …)` for a decoded body with the wrong filer in “returns InvalidPayload from execute after valid gzip decoding”. |
| T15 | CLIENT-06 | `AsyncCancelled` escapes `execute` in “propagates cancellation while waiting for the final status”. The model records no final response acquisition. |
| T16 | CLIENT-06 | `AsyncCancelled` escapes `execute` and the acquired response closes in “propagates cancellation while waiting for the gzip trailer and closes the response”. |
| T17–T18 | CLIENT-04 | “reads the 299 body and returns 300 without reading its body” checks the upper success boundary, including the typed status at 300. |

## Run and read the checks

Use the [pinned pacing tools](../pacing/README.md) and run from the Git
checkout. The transport mode invokes only the transport model.

```sh
quint typecheck design/transport/Transport.qnt
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-pacing --transport
stack --system-ghc --no-install-ghc --lock-file error-on-write test \
  --test-arguments='--seed=9124 --match Client'
```

The exact-SHA command requires a clean checkout. CI runs it for the PR head,
the proposed merge and the triggering main push revision. Use the
[offline verifier](../../CONTRIBUTING.md#verify-and-reproduce-ci) for full
Hspec and archive checks.

The `step` search must finish with 127 generated and 127 distinct states
and an empty queue. `noWireDuringCreation` checks the pre-execution states.
`statusBeforeBody` requires a successful final status before entering a
body route or API payload handling. `exactObservations` checks the entire
terminal record against the case oracle, including ordered interim codes,
selected status, GET and header counts, route, payload interpretation,
acquisition, release and typed outcome. The separate `noCompleteReplay`
query deliberately excludes the last terminal state. TLC must exit 12 for
that invariant and return the ordered T00–T18 terminal records from the
ordinary trace.

Each control changes one decision in the same transitions. TLC must exit 12
for `exactObservations`, with the named step, case and distinguishing terminal
fields below. An unexpected invariant, missing trace or unrelated error
fails the runner.

| Control step | First differing case | Expected faulty observation |
| --- | --- | --- |
| `duplicateAgentStep` | T02 | Two User-Agent fields |
| `retryRedirectStep` | T06 | Two GETs, final 302 |
| `interimFinalStep` | T05 | 103 reported as `UnsuccessfulStatus` |
| `decodeStatusStep` | T06 | Gzip processing on 302 yields `TransportError` |
| `acceptRepeatedStep` | T09 | Repeated coding takes plain route and succeeds |
| `acceptUnsupportedStep` | T10 | Unsupported coding takes plain route and succeeds |
| `acceptLateStep` | T11 | Damaged later gzip member returns success |
| `acceptJunkStep` | T12 | Gzip with trailing bytes returns success |
| `collapseErrorStep` | T13 | API interpretation occurs, then `TransportError` replaces `InvalidJson` |
| `swallowCancelStep` | T16 | Closed response and returned `TransportError` |
| `leakResponseStep` | T16 | `Cancelled` with an acquired response left open |

The results cover the explicit finite cases. The controls demonstrate
specific detectable mistakes in the model. The Hspec observations provide
separate evidence about the Haskell implementation.
