# Find the latest annual filing for SBUX

You have a ticker and want a link to the annual report. Use the [recorded session](../README.md#read-a-filing-offline) to look up `SBUX` using the bundled responses. The annual filing section prints this report.

```text
10-K filed 2025-11-14
Accession 0000829224-25-000114
https://www.sec.gov/Archives/edgar/data/829224/000082922425000114/sbux-20250928.htm
```

Start with one client supplied by your application. The runner and Hspec use the same [example functions](../examples/LatestAnnual.hs). Fetch the ticker table from `www.sec.gov`, find the issuer, then pass its CIK to the submissions operation on `data.sec.gov`. A successful lookup gives Starbucks CIK 829224. The API formats it as `CIK0000829224.json` in the request.

```haskell
{-# LANGUAGE OverloadedStrings #-}

import Data.List (find, sortOn)
import Data.List.NonEmpty (NonEmpty)
import Data.Ord (Down(..))
import Data.Text (Text)
import qualified Data.Text as T
import SEC.Edgar (Filing, accession, documentUrl, filedOn, form)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

data FilingLookup
  = UnknownTicker
  | ChooseIssuer (NonEmpty Issuer)
  | NoRecentAnnualReport
  | AnnualReport Filing
  deriving (Show)

latestAnnual :: Client.Client -> Text -> IO (Either Client.ClientError FilingLookup)
latestAnnual client ticker = do
  table <- Client.execute client prepareTickerTable
  case lookupTicker ticker <$> table of
    Left err -> pure (Left err)
    Right NoMatch -> pure (Right UnknownTicker)
    Right (AmbiguousMatch issuers) -> pure (Right (ChooseIssuer issuers))
    Right (UniqueMatch issuer) -> do
      filings <- Client.execute client (prepareSubmissions (issuerCik issuer))
      pure (selectAnnual <$> filings)

selectAnnual :: [Filing] -> FilingLookup
selectAnnual filings =
  case find ((== "10-K") . form) (sortOn (Down . filedOn) filings) of
    Nothing -> NoRecentAnnualReport
    Just filing -> AnnualReport filing

reportLines :: Filing -> [Text]
reportLines filing =
  [ form filing <> " filed " <> T.pack (show (filedOn filing))
  , "Accession " <> accession filing
  , maybe "Primary document unavailable" id (documentUrl filing)
  ]
```

Call `latestAnnual client "SBUX"`. For an `AnnualReport filing`, print the three lines from `reportLines filing`. If the primary document is absent, the accession still identifies the filing. Showing the link sends two requests in total. To fetch the bytes with the same client, call `Client.readPrimaryDocument client filing`. It makes an archive request when a document URL is present and returns `Right Nothing` when the URL is absent.

“Latest” here means the greatest filing date among exact `10-K` forms in the recent submissions returned. The operation reads `filings.recent` and does not fetch older submission files. Selection skips amendments such as `10-K/A` and keeps the first SEC row in a same-day tie. A company can have no matching recent filing. An unknown or ambiguous ticker ends the session after the first request.

To look for an older accession, use [`filingHistory`](filing-history.md) with the issuer CIK. It also reads the files listed under `filings.files`.

Try selecting from the two recorded filings in reverse order. You should still get the 2025 accession. Change the ticker to an unknown value and you should get `UnknownTicker` without sending a submissions request. [Ticker capture](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/company_tickers.json) · [Submissions capture](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/submissions.json) · [Create a live client](live-setup.md)
