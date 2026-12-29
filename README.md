# sec-edgar-client

Execute prepared SEC EDGAR requests and fetch filing documents from Haskell.
Reuse a client to share HTTPS connections, an identifying User-Agent and
request pacing across the SEC data and archive hosts.

## Use the library

Get [sec-edgar-client 0.1.0.0](https://hackage.haskell.org/package/sec-edgar-client-0.1.0.0)
and [sec-edgar-api 0.1.0.0](https://hackage.haskell.org/package/sec-edgar-api-0.1.0.0)
from the signed Hackage index. The [downstream Cabal walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/manual/downstream.md)
builds a standalone application from the released example and replays
a recorded 8-K with public imports. It also shows how to verify both
library sources when testing a Git commit or a local archive.

Configure an identifying User-Agent before making SEC requests. See the
separate [live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/manual/live-setup.md).

## Read a filing offline

From a checkout or an unpacked source distribution, install the
[build prerequisites](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/CONTRIBUTING.md#build-prerequisites) and run this at
the package root.

```sh
runghc scripts/Tutorials.hs
```

This development build uses the Stack plan’s Git pin for the API. The
first run downloads build dependencies. The tutorials use [bundled fixtures](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/examples/responses/README.md) for all SEC
responses. Start with the [first readable 8-K](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/manual/read-filing.md),
which shows document bytes, a missing document and an HTTP failure, or
browse the [tutorials and public interface](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/manual/README.md).

The development archive for [Client #30](https://github.com/black-belt-badger/sec-edgar-client/issues/30)
also runs `filingHistory` against two advertised files and checks a missing
file and malformed rows. This needs the bundled Stack pin to
[API df116d96](https://github.com/black-belt-badger/sec-edgar-api/tree/df116d969cb99e3043c69b95b97ebd27339b88e0).
The released 0.1.0.0 pair has only the recent submissions caller.

## Contribute

Contributors use AI-assisted software engineering (AI4SE) to develop and
review changes. Humans and assistants follow the same issue, build and
verification steps in the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/CONTRIBUTING.md).

[Package boundaries](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/design/architecture.md) · [Development changelog](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/CHANGELOG.md) ·
[Security reporting](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/SECURITY.md) · [MIT licence](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/LICENSE)
