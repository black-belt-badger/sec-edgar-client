# sec-edgar-client

A Haskell client for executing the five operations prepared by `sec-edgar-api`. Reuse one `SEC.Edgar.Client.Client` to share an HTTPS manager, an identifying User-Agent and request pacing across ticker, submissions and XBRL requests.

## Run the tutorials offline

Use GHC 9.10.3, Stack 3.11.1 and Git access to the private API repository. Stack pins [sec-edgar-api at `cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b`](https://github.com/black-belt-badger/sec-edgar-api/tree/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b). The initial build may download dependencies.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials
```

The runner reads bundled [response excerpts](examples/responses/README.md). It starts with the SBUX 10-K filed on 2025-11-14, then shows ticker matches, assets with filing provenance, income and shares, the frame comparison and its source filing, a recorded HTTP 429 and virtual send times. It makes no SEC requests.

Start with [the annual filing tutorial](docs/tutorials/latest-annual-filing.md) or browse [all eight tutorials](docs/tutorials/README.md).

## Verify

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write test --ghc-options=-Werror
```

The suite builds with warnings treated as errors and exercises the runnable examples with injected transport and time. The existing filing-specific `SEC.Edgar` API remains available through `sec-edgar-api`. This client deals with prepared operations and does not fetch primary documents.

The [implementation issue](https://github.com/black-belt-badger/sec-edgar-client/issues/1) stops at a local review candidate with passing offline tutorials, tests, source archive and consumer build. Before integration, check GitHub Actions at the proposed head, including authenticated fetch of the pinned API repository. See [AGENTS.md](AGENTS.md).
