# sec-edgar-client

A Haskell client for executing the five operations prepared by `sec-edgar-api` and fetching filing documents. Reuse one `SEC.Edgar.Client.Client` to share an HTTPS manager, an identifying User-Agent and request pacing across data and archive requests.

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

Use GHC 9.10.3, Stack 3.11.1 and Git access to the private API repository. The API revision is pinned in [stack.yaml](stack.yaml) and [stack.yaml.lock](stack.yaml.lock). The initial build may download dependencies.

```sh
runghc scripts/Tutorials.hs
```

The runner reads bundled [response excerpts](examples/responses/README.md). It starts with the SBUX 10-K filed on 2025-11-14, then shows ticker matches, assets with filing provenance, income and shares, the frame comparison and its source filing, a recorded HTTP 429 and virtual send times. It makes no SEC requests.

Start with [the annual filing tutorial](docs/tutorials/latest-annual-filing.md) or browse [all eight tutorials](docs/tutorials/README.md).

## Fetch a filing on demand

The [`firstEightK` example](examples/ReadFiling.hs) reads recent submissions and
fetches the first 8-K with a primary document in the SEC's source order. The
result contains the document bytes. To try the example with your own identifying
User-Agent, start a REPL from this checkout.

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
making a live request. Use `Client.recentFilings` to inspect filing metadata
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
clock fixtures. The existing tutorial command runs the bundled offline lessons.

`client-internal` is a private Cabal sublibrary. Its `exposed-modules` entry
makes `SEC.Edgar.Client.Internal` visible to sibling components with an explicit
dependency. The façade, test suite and example executable link the same `Client`
implementation, so a client built with the injected transport or clock runs
through the public operations. Downstream Cabal packages can depend on the main
library and cannot select the private sublibrary.

## Verify

```sh
runghc scripts/Verify.hs
```

The suite builds with warnings treated as errors and exercises the runnable examples with injected transport and time, including the primary-document walkthrough.
See the [source archive rehearsal](WORKFLOW.md#review-a-source-archive)
for archive verification and installed-package checks.


The [implementation issue](https://github.com/black-belt-badger/sec-edgar-client/issues/1) stops at a local review candidate with passing offline tutorials, tests, source archive and consumer build. Before integration, check GitHub Actions at the proposed head, including authenticated fetch of the pinned API repository. See [AGENTS.md](AGENTS.md).

Use cabal-install 3.16.1.0, GNU tar, gzip and coreutils for the full check.
CI uses Ubuntu 24.04 with GHC 9.2.8, 9.4.8, 9.6.7, 9.8.4, 9.10.3 and
9.12.4. It checks the exact PR head and the proposed merge commit on
each compiler. Push and manual jobs check the triggering commit. To
replay a job, check out its SHA, put the matching GHC and Haddock first
on `PATH`, and run:

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" runghc scripts/Verify.hs 9.4.8
```

With no argument the verifier uses GHC 9.10.3 and `stack.yaml`. The
other versions use `ci/stack/` plans with checked-in locks and the same
API revision. If the pin is available only in a local API clone, Git
can read it using a command-scoped URL rewrite:

```sh
GIT_CONFIG_COUNT=1 \
GIT_CONFIG_KEY_0=url.file:///absolute/path/to/sec-edgar-api.insteadOf \
GIT_CONFIG_VALUE_0=https://github.com/black-belt-badger/sec-edgar-api.git \
runghc scripts/Verify.hs
```

The verifier runs the seeded offline suite in the checkout and in
independent builds of the Stack and Cabal archives. It builds Haddocks,
runs the packaged tutorials, then builds a clean consumer of both
installed library packages. The printed `.stack-work/verification`
subdirectory retains both archives, Haddocks and consumer binaries.
The archive builds use the locked Stack dependency plan.

Integrate the matching API revision before the Client matrix. If the
API squash changes its SHA, update all six Client plans and regenerate
their lockfiles before rerunning verification. The released Hackage
dependency, selected license and package metadata are tracked in
[issue #4](https://github.com/black-belt-badger/sec-edgar-client/issues/4).
The Stack sdist package check is skipped for this rehearsal while the
package still declares `license: NONE`.
The [candidate checklist](https://github.com/black-belt-badger/sec-edgar-client/issues/4)
covers the tested examples and the dependency on the released API.
[Publication](https://github.com/black-belt-badger/sec-edgar-client/issues/5)
follows separate approval and an API-first release.

[Development changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) ·
[Security reporting](SECURITY.md) · [MIT licence](LICENSE)
