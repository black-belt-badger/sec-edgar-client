# Find an older accession in file 002

What can I return if the final file fails after two successful reads?

[CLIENT-08.r1](../developer/CLIENT-08.r1.md) · [CLIENT-07.r1](../developer/CLIENT-07.r1.md) · [CLIENT-09.r1](../developer/CLIENT-09.r1.md) · [CLIENT-11.r1](../developer/CLIENT-11.r1.md) · [USE-03](../developer/USE-03.md)

## What to expect

For issuer 0000829224 the synthetic history contains 0000829224-20-000001 only in 002. A separate `recentFilings` call uses one GET and misses it. A successful `filingHistory` call uses three paced GETs here. It returns the two recent rows followed by 001 and 002, five rows in all. It follows advertised order even with overlaps or repeated filenames.

Try the recorded 404 and the short column in 002. Each run returns `Left (HistoricalFileError name cause)` with the advertised filename and the underlying status or payload error. Neither returns partial rows. Printed GETs describe attempts. The five rows below belong to the successful run only.

The root must contain an explicit file list. An empty list costs one GET. An omitted list fails with `SubmissionsIndexError` even if recent rows are readable. Compare API-05, API-07 and API-08 in the [0.1.3.0 API guide](https://github.com/black-belt-badger/sec-edgar-api/blob/7707a70e6a41b6a02dab1a6e03d5d5cfc7d0e51f/manual/README.md#read-advertised-submissions-files) online.

## Reproduce from the archive root

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

```sh
runghc scripts/Tutorials.hs
```

From `examples/FilingHistory.hs` in this archive

```haskell
  missing <- history (status404, "not found")
  case missing of
    Left (HistoricalFileError name (ResponseError (UnsuccessfulStatus status)))
      | name == "CIK0000829224-submissions-002.json", status == status404 ->
          Text.putStrLn (name <> ": HTTP 404")
    _ -> die "Expected file 002 to be unavailable"
  malformed <- history (status200, short)
  case malformed of
    Left (HistoricalFileError name (ResponseError (InvalidPayload _)))
      | name == "CIK0000829224-submissions-002.json" ->
          Text.putStrLn (name <> ": invalid payload (unequal column lengths)")
    _ -> die "Expected malformed file 002 to fail"
```

### Recorded result (excerpt)

The tutorial also prints the “No advertised files” control between success and failure.

```text
Filing history for CIK 0000829224
GET https://data.sec.gov/submissions/CIK0000829224.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-001.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-002.json
0000829224-25-000114
0000829224-24-000057
0000829224-23-000001
0000000123-20-000002
0000829224-20-000001

Incomplete history
GET https://data.sec.gov/submissions/CIK0000829224.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-001.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-002.json
CIK0000829224-submissions-002.json: HTTP 404
GET https://data.sec.gov/submissions/CIK0000829224.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-001.json
GET https://data.sec.gov/submissions/CIK0000829224-submissions-002.json
CIK0000829224-submissions-002.json: invalid payload (unequal column lengths)
```

## What could change the result?

The first failure stops the traversal. Cancellation in 001 escapes without requesting 002. The tutorial uses a scripted transport. Check cancellation separately in `test/FilingHistorySpec.hs`. Advertised history cannot establish an issuer's entire filing history.

Archive inputs include `examples/responses/CIK0000829224-submissions-002.json`, `examples/responses/submissions-history.json`, `examples/responses/CIK0000829224-submissions-001.json`, `examples/responses/submissions-history-short.json`.

### Example files

Open the paths below from the extracted archive root. The relative links also work in the matching preview documentation bundle. The online source addresses are for the version shown. Hosted preview checks are pending. The published archive may differ.

[examples/FilingHistory.hs](../../examples/FilingHistory.hs) · Online source `https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.0/src/examples/FilingHistory.hs`

[examples/responses/CIK0000829224-submissions-002.json](../../examples/responses/CIK0000829224-submissions-002.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.0/src/examples/responses/CIK0000829224-submissions-002.json`

[examples/responses/submissions-history.json](../../examples/responses/submissions-history.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.0/src/examples/responses/submissions-history.json`

[examples/responses/CIK0000829224-submissions-001.json](../../examples/responses/CIK0000829224-submissions-001.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.0/src/examples/responses/CIK0000829224-submissions-001.json`

[examples/responses/submissions-history-short.json](../../examples/responses/submissions-history-short.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.0/src/examples/responses/submissions-history-short.json`

[All tasks](index.md) · [Owner index](../developer/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.0` source preview. Hosting pending.
