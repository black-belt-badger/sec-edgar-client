# Compare two issuers and trace a figure to its filing

Start with a financial measure and a calendar period. A Frames request needs **no CIK**. This example takes the USD assets frame for calendar Q3 2024, then uses a row’s CIK and accession to find its filing.

Run this example with `stack --system-ghc --no-install-ghc --lock-file error-on-write run edgar-tutorials`. [Example source](../../examples/Frames.hs)

```haskell
import Data.List (find)
import Data.Text (Text)
import SEC.Edgar (Filing, accession)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

assetsFrame :: Client.Client -> FramePeriod -> IO (Either Client.ClientError Frame)
assetsFrame client period =
  Client.execute client (prepareFrame (Concept "us-gaap" "Assets") "USD" period)

comparison :: Frame -> [(Maybe Text, Measurement, Text)]
comparison frame =
  [(frameEntityName row, frameMeasurement row, frameUnit frame) | row <- frameRows frame]

sourceFiling :: Client.Client -> FrameRow -> IO (Either Client.ClientError (Maybe Filing))
sourceFiling client row = do
  filings <- Client.execute client (prepareSubmissions (frameCik row))
  pure (find ((== frameAccession row) . accession) <$> filings)
```

Use `parseFramePeriod "CY2024Q3I"`. On `Just period`, call `assetsFrame client period` and inspect `comparison frame`. An invalid string such as `CY2024Q5I` gives `Nothing` before any request. Use the date in each measurement when labelling the comparison. [Frames capture](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/frames.json)

| Issuer | Actual measurement date | Assets (USD) |
| --- | --- | ---: |
| Starbucks | 2024-09-29 | 31,339,300,000 |
| Chipotle | 2024-09-30 | 9,011,670,000 |

The calendar frame groups nearby reporting dates. The captured excerpt has two rows and retains the full response’s `pts` of 5,752. Iterate over `frameRows` to find what this response actually contains.

Select the row whose `frameCik` equals the Starbucks CIK and call `sourceFiling client row`. Its accession is `0000829224-25-000114`. The recent submissions excerpt links it to the **2025-11-14 10-K**, which repeats the 2024 balance. Matching by year would have selected the earlier annual filing. If the accession is absent from recent submissions, retain the accession and report that the join found no filing. [Submissions capture](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses/submissions.json)

For another measure, choose the period that matches it. `CY2024` denotes an annual duration, `CY2024Q3` a quarterly duration, and `CY2024Q3I` an instant. For a per-share measure, pass `"USD/shares"` to `prepareFrame`. The prepared URL contains `USD-per-shares` and the decoded unit is `USD/shares`. [API unit and period examples](https://github.com/black-belt-badger/sec-edgar-api/blob/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/test/OperationsSpec.hs)
