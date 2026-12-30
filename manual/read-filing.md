# Read the first available 8-K

Run the [offline tutorials](../README.md#read-a-filing-offline). The
session opens with three calls to [the `firstEightK` example](../examples/ReadFiling.hs)
for Starbucks (CIK 829224).

```text
Read the first available 8-K
Read 137 bytes
No readable 8-K
SEC returned HTTP 403
```

`firstEightK` calls `Client.recentFilings` and selects the first exact
`8-K` with a document URL in the returned order. It skips amendments
(`8-K/A`) and rows missing a document URL. It does no date sorting and
only searches the recent submissions rows. The example then calls
`Client.readPrimaryDocument` for the selected filing.

| Outcome | What the caller receives |
| --- | --- |
| The archive returns a successful response | `Right (Just bytes)` contains the response body. The recorded file is HTML, and live documents may have other formats. |
| No matching filing has a document URL | `Right Nothing`. No archive request is sent. |
| Submissions or the archive returns an unsuccessful status | `Left (ResponseError (UnsuccessfulStatus status))`. The recorded failure displays the archive's 403 even though its error body is HTML. |

The success case selects accession `0000000001-26-000001` before the later
date in the fixture. The no-match case uses the annual-reports excerpt.
See [fixture attribution](../examples/responses/README.md) for the inputs.
For a specific filing, call `Client.readPrimaryDocument` directly. That
function also returns `Right Nothing` when a filing has no document URL.
See [other errors](failures.md) for invalid identity, transport failure
and invalid submissions.

### Legacy links displaying `0001.txt`

With API 0.1.2.0, a direct `readPrimaryDocument` call uses the corrected
document URL for the five verified rows in [API #65](https://github.com/black-belt-badger/sec-edgar-api/issues/65).
It sends one document GET, including when a filing party and subject differ.
For an unlisted row, the direct call uses the URL supplied by the filing
and returns the archive's status if the GET fails.

To verify a legacy link against its filing index first, import
`preparePrimaryDocumentIndex` from `SEC.Edgar.Operations` and use the same
Client for both requests:

```haskell
case preparePrimaryDocumentIndex filing of
  Nothing -> Client.readPrimaryDocument client filing
  Just operation -> do
    result <- Client.execute client operation
    case result of
      Left err -> pure (Left err)
      Right verified -> Client.readPrimaryDocument client verified
```

This costs one index GET for a row displaying `0001.txt`, then one document
GET if the index identifies the primary document. An ambiguous or missing
match returns `ResponseError (InvalidPayload …)` before any document GET.

Copy or adapt `firstEightK` in your own application. It imports the public
API and Client façades and leaves client construction to the caller. The
packaged runner supplies the recordings through internal test support. Try
the [standalone Cabal application](downstream.md) to replay the same
selection with public imports, or see [live setup](live-setup.md) to
configure an identifying User-Agent for a live caller.

## Read a complete submission

Given a validated filing and a configured Client, retrieve the index and its
advertised complete submission in two GETs. An empty primary filename does
not affect this operation. The result retains the filing and source URL.
The API can then select a document without issuing any further requests.

```haskell
import SEC.Edgar (accession)
import SEC.Edgar.Client
import SEC.Edgar.Submission

-- client and filing come from the normal Client setup and filing history.
firstDocument client filing = do
  result <- readCompleteSubmission client filing
  pure $ do
    entire <- either (Left . show) Right result
    parsed <- parseSubmission (accession (completeFiling entire)) (completeBytes entire)
    pure (completeUrl entire, documentBlock <$> selectDocument 1 parsed)
```

Run `stack test --ta "--match complete submissions"` for the offline request
and extraction examples. The Starbucks fixture preserves the original
accession, nine sequence numbers, types and request paths. It uses short
replacement payloads and an adjusted complete-text size. For the original
152,901 bytes, set `EDGAR_REPLAY_DIR` to a directory containing the recorded
`0000887557-96-000023-index.htm` and `0000887557-96-000023.txt` from the
[filing study](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8202151499).
Both runs use a scripted transport and a virtual clock.
