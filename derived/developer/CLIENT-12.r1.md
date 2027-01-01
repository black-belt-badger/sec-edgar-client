# CLIENT-12.r1 · `readCompleteSubmission`

When explicitly asked for a complete submission, with or without a primary name, the Client shall execute API-16 then API-17 on the same Client under CLIENT-01–06 and CLIENT-11. After two paced GETs it shall return the original filing, advertised URL and entire decoded body. It shall stop at the first failure, preserving its cause or propagating cancellation.

**Counterexample** · Fetching text after a bad index, returning a partial result, falling back or extracting documents.

**Limit** · An index failure costs one GET. Parsing and selection are separate API-18 and API-19 operations.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / readCompleteSubmission`

Source `B2 P` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.readCompleteSubmission`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.CompleteSubmission`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.completeFiling`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.completeUrl`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.completeBytes`

## Evidence and limits

Selected cases · `retrieval R15 R16 R17 R18 R19 R20 R21 R22`

`design/retrieval/README.md` · R00–R22 exercise scripted history and document routes. No live access.

Model replay and model guide require a checkout · `./ci/check-pacing --retrieval`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
