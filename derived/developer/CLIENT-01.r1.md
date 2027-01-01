# CLIENT-01.r1 · `newClient`

When a caller supplies a User-Agent, the Client shall require printable ASCII with at least one non-space byte, return InvalidIdentity for invalid bytes before setup and send no SEC request during construction. Each GET shall carry one configured identity.

**Counterexample** · Accepting a blank or control byte, sending a probe or duplicating the header.

**Limit** · Validation cannot establish truthful contact information. SEC_USER_AGENT is an example convention.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / newClient`

Source `B3 P` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.Client`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.newClient`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.InvalidIdentity`

`private` → `SEC.Edgar.Client.Internal.validIdentity`

`private` → `SEC.Edgar.Client.Internal.clientWithTransport`

`private` → `SEC.Edgar.Client.Internal.makeClient`

## Evidence and limits

Selected cases · `transport T00 T01 T02`

`design/transport/README.md` · T00–T18 cover finite transport choices. Wire framing and gzip require runtime tests.

Model replay and model guide require a checkout · `./ci/check-pacing --transport`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
