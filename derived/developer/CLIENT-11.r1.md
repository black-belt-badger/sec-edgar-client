# CLIENT-11.r1 · `paced`

When a caller is cancelled during pacing or transport, the Client shall preserve the previous timestamp before the start notification, retain a notified start afterward and release the slot once so later callers can proceed.

**Counterexample** · Rolling back a consumed start, losing the lock or continuing a cancelled traversal.

**Limit** · Notification is atomic in the bounded model. Runtime cancellation follows CLIENT-06 and R09.

## Owner and scope

`lib:client-internal / internal/SEC/Edgar/Client/Internal.hs / paced`

Source `Draft2` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.ClientError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.execute`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.TransportError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.ResponseError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.HistoryError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.HistoricalFileError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.SubmissionsIndexError`

`SEC.Edgar.Client` → `SEC.Edgar.Client.Internal.filingHistory`

`private` → `SEC.Edgar.Client.Internal.Clock`

`private` → `SEC.Edgar.Client.Internal.monotonicTime`

`private` → `SEC.Edgar.Client.Internal.delay`

`private` → `SEC.Edgar.Client.Internal.systemClock`

`private` → `SEC.Edgar.Client.Internal.paced`

`private` → `SEC.Edgar.Client.Internal.waitForSlot`

`private` → `SEC.Edgar.Client.Internal.remainingDelay`

## Evidence and limits

Selected cases · `pacing recovery both-hosts`

`design/pacing/README.md` · The finite model has four callers and five ticks on one client. The two-client comparison runs in Hspec.

Model replay and model guide require a checkout · `./ci/check-pacing`

Hspec runtime suite from the archive or checkout · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
