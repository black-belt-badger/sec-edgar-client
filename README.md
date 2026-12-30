# sec-edgar-client

Execute prepared SEC EDGAR requests and fetch filing documents from Haskell.
Reuse a client to share HTTPS connections, an identifying User-Agent and
request pacing across the SEC data and archive hosts.

## Use the library

Client 0.1.2.0 uses [sec-edgar-api 0.1.2.0](https://hackage.haskell.org/package/sec-edgar-api-0.1.2.0)
to read legacy primary filings. The [filing guide](manual/read-filing.md#legacy-links-displaying-0001txt)
shows a direct document GET and an explicit filing-index lookup.
The [downstream Cabal walkthrough](manual/downstream.md) replays a recorded
8-K using the original 0.1.0.0 releases and verifies both library sources.

Configure an identifying User-Agent before making SEC requests. See the
separate [live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/manual/live-setup.md).

The development Client adds `readCompleteSubmission` for filings with or without a primary filename. The unpacked source includes a complete submission example in `manual/read-filing.md`.

## Read a filing offline

From a checkout or an unpacked source distribution, install the
[build prerequisites](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/CONTRIBUTING.md#build-prerequisites) and run this at
the package root.

```sh
runghc scripts/Tutorials.hs
```

The development Stack plan pins the [API 0.1.3.0 candidate](https://github.com/black-belt-badger/sec-edgar-api/commit/5cad139667ba7f6bb697f79a9dc9cece187cfb7a). The
first run downloads build dependencies. The tutorials use [bundled fixtures](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/examples/responses/README.md) for all SEC
responses. Start with the [first readable 8-K](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/manual/read-filing.md),
which shows document bytes, a missing document and an HTTP failure, or
browse the [tutorials and public interface](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/manual/README.md).

The development archive for [Client #30](https://github.com/black-belt-badger/sec-edgar-client/issues/30)
also runs `filingHistory` against two advertised files and checks a missing
file and malformed rows. These history operations require API 0.1.1.0 or later within the 0.1 series.
The released 0.1.0.0 pair has only the recent submissions caller.

## Contribute

Contributors use AI-assisted software engineering (AI4SE) to develop and
review changes. Humans and assistants follow the same issue, build and
verification steps in the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/CONTRIBUTING.md).

[Package boundaries](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/design/architecture.md) · [Development changelog](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/CHANGELOG.md) ·
[Security reporting](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/SECURITY.md) · [MIT licence](https://github.com/black-belt-badger/sec-edgar-client/blob/bcc134ba8b49bc96c53ff93b31bf55100bc8bac5/LICENSE)
