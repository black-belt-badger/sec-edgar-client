# SEC EDGAR client tutorials

Start with [Find the latest annual filing](latest-annual-filing.md). It takes a ticker as input and ends with a document you can open. The remaining lessons can be read independently.

| If you want to… | Read |
| --- | --- |
| Start with a ticker and find an annual report | [Latest annual filing](latest-annual-filing.md) |
| Resolve several tickers with a single download | [Ticker lookup](ticker-lookup.md) |
| Trace one reported balance through several filings | [Company Concept](company-concept.md) |
| Discover measures and units for one company | [Company Facts](company-facts.md) |
| Compare companies and trace a row to its source filing | [Frames](frames.md) |
| Decide what to tell the caller when a request fails | [Handling failures](failures.md) |
| Reproduce a session and check traffic control offline | [Replay and pacing](replay-and-pacing.md) |
| Move the same caller to live HTTPS | [Live setup](live-setup.md) |

### What you can run today

The client module on the bootstrap branch is empty. The tutorials propose its interface for review. The operation builders, ticker lookup, filing accessors and XBRL types already exist in the pinned API package. Fixture values throughout these lessons come from its five checked-in response excerpts.

To inspect the underlying data now, run the API library’s offline example from a fresh checkout. This requires access to the private repository, Stack 3.11.1 and GHC 9.10.3. Stack may download build dependencies.

```bash
git clone https://github.com/black-belt-badger/sec-edgar-api.git edgar-api-tutorial
cd edgar-api-tutorial
git switch --detach cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec --ghci-options='-e EdgarData.main'
```

You will see five GET destinations, both annual filings, and financial observations with their units and dates. The requests are interpreted using local responses. The API example deliberately selects the **2024** annual filing. The first client lesson selects the **latest by filing date** in the excerpt, which is the **2025** filing. [API example](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/EdgarData.hs) · [Fixture guide](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/README.md)

### Reading the Haskell

The snippets use `OverloadedStrings`. Each shows its imports. Qualify the proposed `SEC.Edgar.Client` as `Client` to distinguish it from the older filing-specific client in `SEC.Edgar`. The client owns a shared transport and pacing state. A value of type `Operation a` already contains the request and its decoder. The result type follows from the operation you pass to `execute`.

```haskell
execute :: Client -> Operation a -> IO (Either ClientError a)
```

The proposed constructors and error names appear in [Live setup](live-setup.md) and [Handling failures](failures.md). The first implementation milestone is the two-request filing tutorial. The other recipes describe how the same client should serve the remaining operations. [Implementation issue](https://github.com/black-belt-badger/sec-edgar-client/issues/1)
