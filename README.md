# sec-edgar-client

Execute prepared SEC EDGAR requests and fetch filing documents from Haskell.
Reuse a client to share HTTPS connections, an identifying User-Agent and
request pacing across the SEC data and archive hosts.

## Read a filing offline

From a checkout or an unpacked source distribution, install the
[build prerequisites](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/CONTRIBUTING.md#build-prerequisites) and run this at
the package root.

```sh
runghc scripts/Tutorials.hs
```

The first run downloads build dependencies using the public Git pin. The
tutorials use [bundled fixtures](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/examples/responses/README.md) for all SEC
responses. Start with the [first readable 8-K](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/manual/read-filing.md),
which shows document bytes, a missing document and an HTTP failure, or
browse the [tutorials and public interface](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/manual/README.md).

## Use the library

The [downstream Cabal walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/manual/downstream.md) builds a standalone
application against the public Git pair and runs it against recorded fixtures.
It also covers candidate archives and the switch to Hackage after both
packages are indexed.

Configure an identifying User-Agent before making SEC requests. See the
separate [live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/manual/live-setup.md).

## Contribute

Contributors use AI-assisted software engineering (AI4SE) to develop and
review changes. Humans and assistants follow the same issue, build and
verification steps in the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/CONTRIBUTING.md).

[Package boundaries](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/design/architecture.md) · [Development changelog](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/CHANGELOG.md) ·
[Security reporting](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/SECURITY.md) · [MIT licence](https://github.com/black-belt-badger/sec-edgar-client/blob/d54093e555af8d9c3397d7c2bd81cb8421c4cefc/LICENSE)
