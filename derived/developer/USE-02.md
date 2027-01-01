# USE-02 · `Caller`

When selecting from returned batches, the caller shall retain relevant CIK, accession, unit, period and filing date and choose how to handle amendments, duplicates, delays and missing data.

**Counterexample** · Assuming the example's first 8-K or latest annual filing is a Client selection rule.

**Limit** · Caller duty under Draft 2 §3. A filing date differs from a measured end and a capture date.

## Owner and scope

Caller responsibility outside the library.

Source `A1 A2 A3 B1` · #67 / 8201869646 §3 duty / §1 context. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Evidence and limits

Selected cases · `retrieval R03 R12`

`design/retrieval/README.md` · R00–R22 exercise scripted history and document routes. No live access.

Model replay and model guide require a checkout · `./ci/check-pacing --retrieval`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
