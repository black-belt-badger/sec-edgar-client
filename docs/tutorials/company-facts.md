# Discover measures and units for one company

When you know the issuer but want to explore what it reports, fetch Company Facts once. Both the catalogue and subsequent selections below use the same decoded response.

Run this example with `stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials`. [Example source](../../examples/CompanyFacts.hs)

```haskell
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import Data.Time.Calendar (fromGregorian)
import SEC.Edgar (Cik)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

companyMeasures :: Client.Client -> Cik -> IO (Either Client.ClientError CompanyFacts)
companyMeasures client cik = Client.execute client (prepareCompanyFacts cik)

catalogue :: CompanyFacts -> [(Concept, [Text])]
catalogue facts = [(concept, Map.keys units) | (concept, units) <- Map.toList facts]

selectFacts :: Concept -> Text -> Period -> CompanyFacts -> Maybe [Observation]
selectFacts concept unit period facts = do
  units <- Map.lookup concept facts
  rows <- Map.lookup unit units
  pure [row | row <- rows, measurementPeriod (observationMeasurement row) == period]

income2024, shares2024 :: CompanyFacts -> Maybe [Observation]
income2024 = selectFacts (Concept "us-gaap" "NetIncomeLoss") "USD"
  (Duration (fromGregorian 2023 10 2) (fromGregorian 2024 9 29))
shares2024 = selectFacts (Concept "dei" "EntityCommonStockSharesOutstanding") "shares"
  (Instant (fromGregorian 2024 11 13))
```

After `companyMeasures client cik` succeeds, apply `catalogue`, `income2024` and `shares2024` to the returned `facts`. The excerpt contains three concepts. [Company Facts capture](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/companyfacts.json)

| Concept | Unit | What the selection shows |
| --- | --- | --- |
| us-gaap/NetIncomeLoss | USD | 3,760,900,000 over 2023-10-02 through 2024-09-29 |
| dei/EntityCommonStockSharesOutstanding | shares | 1,133,800,000 on 2024-11-13 |
| us-gaap/Assets | USD | Five filings report the September 29 balance |

Income accumulated over a duration. The share count describes an instant, and even its date differs from the balance-sheet date. Both selected observations point to accession `0000829224-24-000057`. A fiscal-year label alone would lose those distinctions.

Try the income selection with unit `"shares"`. The result is `Nothing`, meaning the requested concept or unit is absent. A known concept and unit with a different period can yield `Just []`. The result list also preserves repeated observations when several filings report the same period.
