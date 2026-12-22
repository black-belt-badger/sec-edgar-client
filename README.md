# sec-edgar-client

A Haskell client for executing the five operations prepared by `sec-edgar-api` and fetching filing documents. Reuse one `SEC.Edgar.Client.Client` to share an HTTPS manager, an identifying User-Agent and request pacing across data and archive requests.

Contributors use AI-assisted software engineering (AI4SE) to develop and
review changes. Humans and assistants follow the same issue, build and
verification steps in the [contributor workflow](CONTRIBUTING.md).

## Select packages

Use both `sec-edgar-api` and `sec-edgar-client` in `build-depends` when
importing the prepared contracts and the managed client. The client
requires `sec-edgar-api >= 0.1.0.0 && < 0.2`. Before publication,
place the two candidate archives beside your Cabal file and use:

```cabal
packages: . sec-edgar-api-0.1.0.0.tar.gz sec-edgar-client-0.1.0.0.tar.gz
constraints:
  text-iso8601 >= 0.1.1.2,
  crypton-x509 >= 1.9.1,
  crypton-x509-validation >= 1.9.1
```

The X.509 constraints select versions with the certificate validation fix.
[HSEC-2026-0008](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0008.html)

In a directory containing only the archives and project file, omit the
`.` package entry. Run the packaged offline tutorial with
`cabal run edgar-tutorials`.

## Run the tutorials offline

Use GHC 9.10.3 and Stack 3.11.1. The first run downloads the public
API and other dependencies using the [locked build plan](CONTRIBUTING.md#build-prerequisites).

```sh
runghc scripts/Tutorials.hs
```

The runner reads bundled [response excerpts](examples/responses/README.md). It starts with the SBUX 10-K filed on 2025-11-14, then shows ticker matches, assets with filing provenance, income and shares, the frame comparison and its source filing, a recorded HTTP 429 and virtual send times. It makes no SEC requests.

Start with [the annual filing tutorial](manual/latest-annual-filing.md) or browse [all eight tutorials](manual/README.md).

## Fetch a filing on demand

The [`firstEightK` example](examples/ReadFiling.hs) reads recent submissions and
fetches the first 8-K with a primary document in the SEC's source order. The
result contains the document bytes. To try the example with your own identifying
User-Agent, load the test component with the same GHC and Stack versions
as the offline tutorials.

Run the following command from the Client checkout root.

```console
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-client:test:spec
```

```haskell
:set -XOverloadedStrings
import SEC.Edgar (parseCik)
import qualified SEC.Edgar.Client as Client
import qualified Data.ByteString.Lazy as Bytes
import ReadFiling (firstEightK)
Right client <- Client.newClient "Your Organization you@example.com"
Just starbucks <- pure (parseCik "829224")
result <- firstEightK client starbucks
print (fmap (fmap Bytes.length) result)
```

Replace the example contact with your organization and monitored email before
making a live request and reuse the client for request pacing.
See [live setup](manual/live-setup.md) for identification and pacing requirements.
Use `Client.recentFilings` to inspect filing metadata
before calling `Client.readPrimaryDocument` for a specific filing. A missing
primary document returns `Right Nothing` without an archive request.

### Migrating from the filing client in `SEC.Edgar`

Keep importing `Cik`, `Filing`, and their accessors from `SEC.Edgar`. Import
`Client`, `newClient`, `recentFilings`, and `readPrimaryDocument` from
`SEC.Edgar.Client`. Tests in this repository inject a transport and clock
through the private client test support.

Handle `Either ClientError` inside the returned `IO`. Invalid User-Agent
configuration is `InvalidIdentity`. An HTTP transport exception is
`TransportError`. An unsuccessful HTTP status from either request is
`ResponseError (UnsuccessfulStatus status)`. Malformed submissions are
`ResponseError (InvalidJson diagnostic)` or
`ResponseError (InvalidPayload diagnostic)`. The original HTTP exception is
available for callers that need its details. Asynchronous cancellation still
propagates.

## Package boundary

Import `SEC.Edgar.Client` from the main Cabal library. The public examples in
`examples/` use that façade. The Hspec suite and the `edgar-tutorials` example
executable share those examples and use `RecordedSession` to supply reply and
clock fixtures. The tutorial command runs the bundled offline lessons.

The [package architecture](design/architecture.md) describes the private
`client-internal` sublibrary and how the sibling components share it.

## Verify

Install the [build prerequisites](CONTRIBUTING.md#build-prerequisites)
and run from the checkout root.

```sh
runghc ci/Verify.hs
```

The verifier builds with warnings treated as errors and runs offline tests,
tutorials and installed-package checks from both source archives. See the
[CI reproduction steps](CONTRIBUTING.md#verify-and-reproduce-ci) and
[source archive rehearsal](CONTRIBUTING.md#review-a-source-archive).

[Development changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) ·
[Security reporting](SECURITY.md) · [MIT licence](LICENSE)
