# CLIENT-10.r1 · `readPrimaryDocument`

When asked to read the primary document, the Client shall return Right Nothing with zero GETs for an absent URL. With a URL it shall attempt one GET and return Right with Just the content-decoded bytes, including empty bytes, or preserve the error.

**Counterexample** · Mapping 404 to absence or silently requesting an index, exhibit or complete submission.

**Limit** · Uses the URL on the filing. API-09 and optional API-15 own construction and resolution. No HTML interpretation.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / readPrimaryDocument`

Source `B2` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.readPrimaryDocument`

## Evidence and limits

Selected cases · `retrieval R10 R11 R12 R13 R14`

`design/retrieval/README.md` · R00–R22 exercise scripted history and document routes. No live access.

Model replay and model guide require a checkout · `./ci/check-pacing --retrieval`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
