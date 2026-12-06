# Resolve several tickers with one request

Suppose a watchlist contains `sbux`, `GOOG` and `GOOGL`. Download the SEC ticker table once, then look up each symbol in memory. Keeping the decoded table also lets you serve later lookups without another network request.

Run this example with `stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials`. [Example source](../../examples/TickerLookup.hs)

```haskell
import Data.Text (Text)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

watchlist :: Client.Client -> [Text] -> IO (Either Client.ClientError [(Text, TickerMatch)])
watchlist client symbols = do
  result <- Client.execute client prepareTickerTable
  pure $ do
    table <- result
    pure [(symbol, lookupTicker symbol table) | symbol <- symbols]
```

Call `watchlist client ["sbux", "GOOG", "GOOGL", "UNKNOWN"]`. The recorded catalogue yields these answers. [Ticker capture](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/company_tickers.json)

| Input | Match | CIK |
| --- | --- | --- |
| sbux | SBUX, STARBUCKS CORP | 829224 |
| GOOG | GOOG, Alphabet Inc. | 1652044 |
| GOOGL | GOOGL, Alphabet Inc. | 1652044 |
| UNKNOWN | NoMatch | — |

The two Alphabet symbols illustrate why a ticker and a CIK belong in different fields. The lookup compares the whole ticker, ignores ASCII letter case, and preserves punctuation. Read the numeric issuer identity from `issuerCik`. The numbered outer keys in the JSON identify catalogue rows.

When two **distinct CIKs** match the same symbol, `AmbiguousMatch` gives you the issuers. Present their titles and CIKs so the caller can choose. Duplicate rows for a single CIK still give a unique match. To exercise ambiguity, copy two rows into a synthetic response, give them the same ticker, and keep their different CIKs. [Use the selected CIK to fetch a filing](latest-annual-filing.md)
