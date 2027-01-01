# sec-edgar-client

**Using this source archive?** Start at [the offline guide](derived/user/index.md)
(`derived/user/index.md`) for history, request counts and complete submissions. Follow the
[declaration index](derived/developer/index.md) to the owner and limits.
These paths apply to this source preview. The earlier indexed 0.1.3.0 archive
predates the guide. New hosted links await release checks.

Execute prepared SEC EDGAR requests and fetch filing documents from Haskell.
Reuse a client to share HTTPS connections, an identifying User-Agent and
request pacing across the SEC data and archive hosts.

## Use the library

Client 0.1.3.0 uses [sec-edgar-api 0.1.3.0](https://hackage.haskell.org/package/sec-edgar-api-0.1.3.0)
to retrieve a complete submission, including exhibits, even when the primary
filename is empty. The [complete submission example](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/manual/read-filing.md#read-a-complete-submission)
shows how to read the advertised bytes in two GETs and retain the filing identity
and source URL. For a primary document alone, see the [legacy filing guide](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/manual/read-filing.md#legacy-links-displaying-0001txt).
The [downstream Cabal walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/manual/downstream.md) replays a recorded
8-K using the original 0.1.0.0 releases and verifies both library sources.

Configure an identifying User-Agent before making SEC requests. See the
separate [live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/manual/live-setup.md).

## Read a filing offline

From a checkout or an unpacked source distribution, install the
[build prerequisites](https://github.com/black-belt-badger/sec-edgar-client/blob/daa22588cc10394885447f8ae268f9f68b766a5c/CONTRIBUTING.md#build-prerequisites) and run this at
the package root.

```sh
runghc scripts/Tutorials.hs
```

The LTS 24.67 Stack plan pins [published sec-edgar-api 0.1.3.0](https://hackage.haskell.org/package/sec-edgar-api-0.1.3.0). The
first run downloads build dependencies. The tutorials use [bundled fixtures](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/examples/responses/README.md) for all SEC
responses. Start with the [first readable 8-K](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/manual/read-filing.md),
which shows document bytes, a missing document and an HTTP failure, or
browse the [earlier tutorial index](https://github.com/black-belt-badger/sec-edgar-client/blob/daa22588cc10394885447f8ae268f9f68b766a5c/manual/README.md).

The filing-history example for [Client #30](https://github.com/black-belt-badger/sec-edgar-client/issues/30)
also runs `filingHistory` against two advertised files and checks a missing
file and malformed rows. These history operations require API 0.1.1.0 or later within the 0.1 series.
The released 0.1.0.0 pair has only the recent submissions caller.

## Contribute

For approval, delegation and review evidence, see the [contributor decision guide](https://github.com/black-belt-badger/sec-edgar-client/blob/daa22588cc10394885447f8ae268f9f68b766a5c/.agents/HARNESS.md#human-decisions-and-agent-reviews).

Contributors use AI-assisted software engineering (AI4SE) to develop and
review changes. Humans and assistants follow the same issue, build and
verification steps in the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-client/blob/daa22588cc10394885447f8ae268f9f68b766a5c/CONTRIBUTING.md).

[Package boundaries](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/design/architecture.md) · [Development changelog](https://github.com/black-belt-badger/sec-edgar-client/blob/daa22588cc10394885447f8ae268f9f68b766a5c/CHANGELOG.md) ·
[Security reporting](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/SECURITY.md) · [MIT licence](https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/LICENSE)
