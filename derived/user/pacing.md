# Share a client across two callers

Do two clients share a single limit?

[CLIENT-02.r1](../developer/CLIENT-02.r1.md) · [CLIENT-11.r1](../developer/CLIENT-11.r1.md) · [USE-01](../developer/USE-01.md)

## What to expect

Each Client spaces starts across both hosts. With two separate clients on one virtual clock, each starts at 0 and 125 ms. The combined sequence is 0, 0, 125, 125 ms. The caller coordinates aggregate access. A cancelled wait preserves the previous start. Cancellation after sending consumes that start and frees the gate.

## Reproduce from the archive root

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124
```

From `test/ClientSpec.hs` in this archive

```haskell
      (first, firstStarts) <- session
      (second, secondStarts) <- session
      _ <- first
      _ <- second
      _ <- first
      _ <- second
      firstStarts `shouldReturn` [0, 125000000]
      secondStarts `shouldReturn` [0, 125000000]
```

### Recorded result

```text
allows two clients to start together on one clock and paces each independently [✔]
recovers when a caller is cancelled during its wait or in its response [✔]
propagates cancellation while waiting for the gzip trailer and closes the response [✔]
```

## What could change the result?

This clock is injected. Response completion does not schedule the next start. Transport exceptions, gzip framing and cleanup require separate runtime checks. See [the recorded session](../../manual/replay-and-pacing.md).

Archive inputs include `examples/responses/company_tickers.json`, `examples/RecordedSession.hs`.

### Example files

Open the paths below from the extracted archive root. The relative links also work in the matching preview documentation bundle. The online source addresses are for the version shown. Hosted preview checks are pending. The published archive may differ.

[examples/responses/company_tickers.json](../../examples/responses/company_tickers.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.0/src/examples/responses/company_tickers.json`

[examples/RecordedSession.hs](../../examples/RecordedSession.hs) · Online source `https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.0/src/examples/RecordedSession.hs`

[All tasks](index.md) · [Owner index](../developer/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.0` source preview. Hosting pending.
