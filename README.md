# sec-edgar-client

Execute prepared SEC EDGAR requests and fetch filing documents from Haskell.
Reuse a client to share HTTPS connections, an identifying User-Agent and
request pacing across the SEC data and archive hosts.

## Read a filing offline

From a checkout or an unpacked source distribution, install the
[build prerequisites](CONTRIBUTING.md#build-prerequisites) and run this at
the package root.

```sh
runghc scripts/Tutorials.hs
```

The first run downloads build dependencies using the public Git pin. The
tutorials use [bundled fixtures](examples/responses/README.md) for all SEC
responses. Start with the [first readable 8-K](manual/read-filing.md),
which shows document bytes, a missing document and an HTTP failure, or
browse the [tutorials and public interface](manual/README.md).

## Use the library

The [downstream Cabal walkthrough](manual/downstream.md) builds a standalone
application against the public Git pair and runs it against recorded fixtures.
It also covers candidate archives and the switch to Hackage after both
packages are indexed.

Configure an identifying User-Agent before making SEC requests. See the
separate [live setup](manual/live-setup.md).

## Contribute

Contributors use AI-assisted software engineering (AI4SE) to develop and
review changes. Humans and assistants follow the same issue, build and
verification steps in the [contributor workflow](CONTRIBUTING.md).

[Package boundaries](design/architecture.md) · [Development changelog](CHANGELOG.md) ·
[Security reporting](SECURITY.md) · [MIT licence](LICENSE)
