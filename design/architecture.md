# Package boundaries

The [public API guide](https://github.com/black-belt-badger/sec-edgar-api/blob/8add567aad7d500335524f9a0f35ea761e9e9bc7/manual/README.md#choose-an-operation)
describes pure request preparation, response interpretation and filing
URL construction in `sec-edgar-api`. The Client façade keeps HTTP
execution separate and presents the prepared operation's result type
in `IO (Either ClientError a)`. For [full history](../manual/filing-history.md),
the Client sequences the API's index and historical operations through
`execute` and wraps failures in `HistoryError` with the source that failed.
The API validates issuer-bound filenames and filing columns.

One client shares its manager, User-Agent and monotonic scheduler across
the data and archive hosts. The scheduler hands off at the transport
start, so slow responses can overlap while the client spaces request
starts. Disabling redirects and automatic retries keeps each call within
this pacing model. Application code decides when to issue another call.

The production transport uses `http-client` for HTTP framing. With its
automatic content decoding disabled, the client validates gzip with zlib
while the response is open. It returns buffered bytes to the API interpreter
or document caller only after the body reader and gzip decoder reach their
terminators. Unsuccessful responses are closed after
their headers and preserve the original status. See the
[response encoding and failure policy](../manual/failures.md).

The private `client-internal` Cabal sublibrary holds the implementation
and the transport and clock injection used by the
[tutorial executable](../app/edgar-tutorials/Main.hs) and Hspec. The
[filing helper](../examples/ReadFiling.hs) and other tutorial functions
compose public operations. Test setup lives in
[`RecordedSession`](../examples/RecordedSession.hs).

The [verification workflow](../CONTRIBUTING.md#verify-and-reproduce-ci)
checks the façade with an installed-package consumer of each archive.
The [downstream Cabal application](../manual/downstream.md) shows how
an application decodes recordings without private imports.
