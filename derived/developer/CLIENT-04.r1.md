# CLIENT-04.r1 · `sendHttp`

When a response includes supported interim statuses, the Client shall use the final status, decode the body only on 2xx and close a failed response without interpreting its payload.

**Counterexample** · Reporting 103 or 102 as final, or letting a bad body mask 429.

**Limit** · The scripted HTTP connection covers the tested sequences. No protocol upgrade promise.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / sendHttp`

Source `P` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.ClientError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.execute`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.TransportError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.ResponseError`

`private` → `SEC.Edgar.Client.Internal.Transport`

`private` → `SEC.Edgar.Client.Internal.clientManagerSettings`

`private` → `SEC.Edgar.Client.Internal.newClientManager`

`private` → `SEC.Edgar.Client.Internal.sendHttp`

`private` → `SEC.Edgar.Client.Internal.executeRequest`

## Evidence and limits

Selected cases · `transport T05 T06 T07 T17 T18`

`design/transport/README.md` · T00–T18 cover finite transport choices. Wire framing and gzip require runtime tests.

Model replay and model guide require a checkout · `./ci/check-pacing --transport`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
