# CLIENT-05.r1 · `readResponseBody`

When processing a successful HTTP body, the Client shall accept absent coding or a single case-insensitive identity or gzip coding and validate framing and every gzip member through end of input before returning decoded bytes. It shall return TransportError on unsupported or multiple codings, truncation, corrupt members or trailing data.

**Counterexample** · Accepting an intact prefix followed by a corrupt trailer or leaking an acquired response.

**Limit** · Wire and gzip byte handling depend on http-client and zlib and require runtime checks.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / readResponseBody`

Source `P` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.ClientError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.execute`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.TransportError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.ResponseError`

`private` → `SEC.Edgar.Client.Internal.BodyCoding`

`private` → `SEC.Edgar.Client.Internal.IdentityBody`

`private` → `SEC.Edgar.Client.Internal.GzipBody`

`private` → `SEC.Edgar.Client.Internal.UnsupportedBody`

`private` → `SEC.Edgar.Client.Internal.bodyCoding`

`private` → `SEC.Edgar.Client.Internal.readResponseBody`

## Evidence and limits

Selected cases · `transport T02 T03 T04 T09 T10 T11 T12 T13`

`design/transport/README.md` · T00–T18 cover finite transport choices. Wire framing and gzip require runtime tests.

Model replay and model guide require a checkout · `./ci/check-pacing --transport`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
