# Follow one balance through five filings

How much did Starbucks report in assets on September 29, 2024, and which filings repeated that figure? Once you have the Starbucks CIK, one Company Concept request supplies the history for `us-gaap/Assets`. Select the unit and **measurement date** before looking at the filing dates.

Run this example with `stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials`. [Example source](../../examples/CompanyConcept.hs)

```haskell
import qualified Data.Map.Strict as Map
import Data.Time.Calendar (fromGregorian)
import SEC.Edgar (Cik)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

assetsAtYearEnd :: Client.Client -> Cik -> IO (Either Client.ClientError [Observation])
assetsAtYearEnd client cik = do
  result <- Client.execute client (prepareCompanyConcept cik (Concept "us-gaap" "Assets"))
  let target = Instant (fromGregorian 2024 9 29)
      onTarget row = measurementPeriod (observationMeasurement row) == target
  pure (filter onTarget . Map.findWithDefault [] "USD" <$> result)
```

Pass the `issuerCik` from the [ticker lookup](ticker-lookup.md). For each returned row, read `measurementValue (observationMeasurement row)`, `observationFiledOn row` and `observationAccession row`. Keep the selected unit, USD, alongside the exact decimal value. This example treats a missing USD group as an empty selection.

All five rows report **31,339,300,000 USD** at the same instant. Each accession identifies a separate filing. [Company Concept capture](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/companyconcept.json)

| Filing date | Form | Accession |
| --- | --- | --- |
| 2024-11-20 | 10-K | 0000829224-24-000057 |
| 2025-01-28 | 10-Q | 0000829224-25-000014 |
| 2025-04-29 | 10-Q | 0000829224-25-000034 |
| 2025-07-29 | 10-Q | 0000829224-25-000058 |
| 2025-11-14 | 10-K | 0000829224-25-000114 |

Adding these rows would count the balance five times. Keeping the separate observations answers a different question: what evidence was available on a given date? For a view as of December 31, 2024, retain rows with a known filing date on or before that date. Only the first accession qualifies in the excerpt. Filing metadata can be absent, so a caller building an as-of view needs an explicit policy for unknown dates.
