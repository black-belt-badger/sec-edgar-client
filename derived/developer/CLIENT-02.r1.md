# CLIENT-02.r1 · `paced`

When requests share one Client across operations or hosts, the Client shall space transport starts by at least 125 ms on its monotonic clock and allow outstanding responses to overlap.

**Counterexample** · Resetting the gate per host or delaying from completion.

**Limit** · The boundary is entry to transport. No aggregate coordination, arrival time, deadline or fairness guarantee.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / paced`

Source `C D` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.Client`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.newClient`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.InvalidIdentity`

`private` → `SEC.Edgar.Client.Internal.clientWithTransport`

`private` → `SEC.Edgar.Client.Internal.makeClient`

`private` → `SEC.Edgar.Client.Internal.Clock`

`private` → `SEC.Edgar.Client.Internal.monotonicTime`

`private` → `SEC.Edgar.Client.Internal.delay`

`private` → `SEC.Edgar.Client.Internal.systemClock`

`private` → `SEC.Edgar.Client.Internal.paced`

`private` → `SEC.Edgar.Client.Internal.waitForSlot`

`private` → `SEC.Edgar.Client.Internal.remainingDelay`

## Evidence and limits

Selected cases · `pacing both-hosts wrap two-clients`

`design/pacing/README.md` · The finite model has four callers and five ticks on one client. The two-client comparison runs in Hspec.

Model replay and model guide require a checkout · `./ci/check-pacing`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

For `two-clients`, find “allows two clients to start together on one clock and paces each independently” in `test/ClientSpec.hs`. Only Hspec runs this comparison. Both clients start at 0 and 125,000,000 ns.

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
