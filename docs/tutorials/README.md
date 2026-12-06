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

### Run the recorded session

From the repository root, run `stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials` with the [build prerequisites](../../README.md#run-the-tutorials-offline). The runner shares one client across the examples and reads the five bundled fixture excerpts. The opening report is the 10-K with the greatest filing date in the submissions excerpt. The runner ends with a recorded 429 and the virtual send times.

### Reading the Haskell

The examples use `OverloadedStrings`. Qualify `SEC.Edgar.Client` as `Client` to distinguish it from the filing-specific client in `SEC.Edgar`. The client owns a shared transport and pacing state. A value of type `Operation a` already contains the request and its decoder. The result type follows from the operation you pass to `execute`.

```haskell
execute :: Client -> Operation a -> IO (Either ClientError a)
```

See [Live setup](live-setup.md) for construction and [Handling failures](failures.md) for the returned errors.
