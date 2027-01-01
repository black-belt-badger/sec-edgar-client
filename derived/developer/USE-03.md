# USE-03 · `Caller`

When replaying or reporting a traversal, the caller shall match requests and responses, keep evidence for completeness or availability, distinguish filtering from failure, consult the filing index for absent or failed primary links and preserve provenance of separate or transformed bytes.

**Counterexample** · Reporting a partial result as empty success or treating extraction as another download.

**Limit** · Caller duty under Draft 2 §3. The Client cannot certify remote completeness.

## Owner and scope

Caller responsibility outside the library.

Source `A1 B2` · #67 / 8201869646 §3 duty / §1 context. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Evidence and limits

Selected cases · `retrieval R08 R10 R13 R15`

`design/retrieval/README.md` · R00–R22 exercise scripted history and document routes. No live access.

Model replay and model guide require a checkout · `./ci/check-pacing --retrieval`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
