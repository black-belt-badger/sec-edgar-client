# CLIENT-08.r1 · `filingHistory`

When an issuer advertises N historical descriptors and the traversal succeeds, the Client shall issue one root GET then one sequential GET per descriptor on the same Client, appending recent and historical batches in order with all repetitions and overlaps.

**Counterexample** · Reordering 017, 001, 017 by filename, skipping a repeated descriptor or filtering on advertised dates.

**Limit** · An explicit empty list costs one GET. API-07 and API-08 own validation. No count reconciliation, snapshot or archival completeness.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / filingHistory`

Source `A1` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.HistoryError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.HistoricalFileError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.SubmissionsIndexError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.filingHistory`

`private` → `SEC.Edgar.Client.Internal.appendFilingBatch`

## Evidence and limits

Selected cases · `retrieval R02 R03`

`design/retrieval/README.md` · R00–R22 exercise scripted history and document routes. No live access.

Model replay and model guide require a checkout · `./ci/check-pacing --retrieval`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
