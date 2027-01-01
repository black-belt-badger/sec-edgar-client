# sec-edgar-client

Execute prepared SEC EDGAR requests and fetch filing documents from Haskell.
Reuse a client to share HTTPS connections, an identifying User-Agent and
request pacing across the SEC data and archive hosts.

Open the [offline guide](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/derived/user/index.md)
at `derived/user/index.md` in the source archive for history, request
counts and complete submissions. The [declaration index](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/derived/developer/index.md) at
`derived/developer/index.md` connects public names to tests and limits.

## Use the library

Client 0.1.3.1 accepts `sec-edgar-api >= 0.1.3.0 && < 0.2`.
Use `readCompleteSubmission` to retrieve a complete submission, including exhibits, even when the primary
filename is empty. The [complete submission example](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/manual/read-filing.md#read-a-complete-submission)
shows how to read the advertised bytes in two GETs and retain the filing identity
and source URL. For a primary document alone, see the [legacy filing guide](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/manual/read-filing.md#legacy-links-displaying-0001txt).
The [downstream Cabal walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/manual/downstream.md) replays a recorded
8-K using the original 0.1.0.0 releases and verifies both library sources.
Use the [0.1.3.1 walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/manual/downstream.md#check-the-0131-pair) for the current pair.

Configure an identifying User-Agent before making SEC requests. See the
separate [live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/manual/live-setup.md).

## Read a filing offline

From a checkout or an unpacked source distribution, install the
[build prerequisites](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/CONTRIBUTING.md#build-prerequisites) and run this at
the package root.

```sh
runghc scripts/Tutorials.hs
```

The LTS 24.67 Stack plan pins [published sec-edgar-api 0.1.3.1](https://hackage.haskell.org/package/sec-edgar-api-0.1.3.1). The
first run downloads build dependencies. The tutorials use [bundled fixtures](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/examples/responses/README.md) for all SEC
responses. Start with the [first readable 8-K](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/manual/read-filing.md),
which shows document bytes, a missing document and an HTTP failure, or
browse the [tutorial index](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/manual/README.md).

The [filing-history example](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/derived/user/history.md) for [Client #30](https://github.com/black-belt-badger/sec-edgar-client/issues/30)
also runs `filingHistory` against two advertised files and checks a missing
file and malformed rows. Both failures identify file 002 and return no partial rows.
The released 0.1.0.0 pair has only the recent submissions caller.

## Contribute

For approval, delegation and review evidence, see the [contributor decision guide](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/.agents/HARNESS.md#human-decisions-and-agent-reviews).

Contributors use AI-assisted software engineering (AI4SE) to develop and
review changes. Humans and assistants follow the same issue, build and
verification steps in the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/CONTRIBUTING.md).

[Package boundaries](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/design/architecture.md) · [Development changelog](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/CHANGELOG.md) ·
[Security reporting](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/SECURITY.md) · [MIT licence](https://github.com/black-belt-badger/sec-edgar-client/blob/7d06dcbe2b67712a7f1e043c359a8ec618de7a99/LICENSE)
