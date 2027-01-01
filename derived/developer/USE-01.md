# USE-01 · `Caller`

When configuring clients across processes or machines, the caller shall supply accurate contact information, share a Client, enforce current aggregate policy, use bulk archives for broad backfills and coordinate throttling and resumption.

**Counterexample** · Counting per-client spacing or printable identity as compliance.

**Limit** · Caller duty under Draft 2 §3. Independent starts coincide even on one clock.

## Owner and scope

Caller responsibility outside the library.

Source `C D B3` · #67 / 8201869646 §3 duty / §1 context. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Evidence and limits

Selected cases · `pacing two-clients`

`design/pacing/README.md` · The finite model has four callers and five ticks on one client. The two-client comparison runs in Hspec.

Model replay and model guide require a checkout · `./ci/check-pacing`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

For `two-clients`, find “allows two clients to start together on one clock and paces each independently” in `test/ClientSpec.hs`. Only Hspec runs this comparison. Both clients start at 0 and 125,000,000 ns.

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
