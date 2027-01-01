# Shared pacing and cancellation

Run the [CI check](../../ci/check-pacing) from a Git checkout on Linux
x86-64 with Stack 3.11.1, GHC 9.10.3, Java 21, curl and tar.

```sh
./ci/check-pacing
```

The first run downloads [Quint 0.35.1](https://github.com/quint-co/quint/releases/tag/v0.35.1)
and [Apalache 0.62.4](https://github.com/apalache-mc/apalache/releases/tag/v0.62.4)
into the XDG cache (normally `~/.cache/quint-tlc`). For offline use, set `QUINT_TOOLS_DIR` to a
directory containing both release assets, `quint-linux-amd64` and `apalache.tgz`.
The runner checks both SHA-256 digests on every run. Quint translates
[Pacing.qnt](Pacing.qnt) to temporary TLA+ through Apalache on a local port.
The same bundle pins TLC, the explicit-state checker. These tools are only
used by the separate pacing, [transport](../transport/README.md) and
[retrieval](../retrieval/README.md) jobs in [CI](../../.github/workflows/ci.yml).

The [tools-only Stack project](../../ci/pacing/stack.yaml) pins
[`quint-tlc` at `1123271`](https://github.com/black-belt-badger/haskell-verification-tools/tree/11232715bd78db23b829c31a31bfcd56319689dd/quint-tlc).
The model and witness assertions live in this repository.

## Separate clients

In [ClientSpec](../../test/ClientSpec.hs), two clients use one virtual
clock and separate recorded transports. Alternating four public `execute`
calls gives each client starts at 0 and 125 ms. The combined starts are
0, 0, 125, 125 ms. The one-client model below has no aggregate gate.
Callers coordinate traffic across clients and applications under USE-01.
The virtual clock observes admission, with no prediction of network timing.

## Bounds and interpretation

Four callers each have one request on one client. Any ready caller can take
the shared slot. Each start independently chooses either SEC host because
the host does not affect admission. Clock ticks 0 through 4 represent 0 to
250 ms. One tick is 62,500,000 ns, half of the 125 ms interval. Clock ticks
and caller actions can interleave, including while a response is blocked.

- `admit` models `takeMVar` in [paced](../../internal/SEC/Edgar/Client/Internal.hs).
  Owner 0 means the slot is free. The owner saves the previous start, with
  −1 representing `Nothing`.
- `notifyStart` checks eligibility as in `waitForSlot`, records the synchronous
  transport notification and releases the slot. The history is independent
  of the shared timestamp. A response can remain outstanding indefinitely.
- `finish` models `finally` on cancellation or completion. It attempts to put
  the saved timestamp back. Only the first release per admission takes effect.
  Cancellation before admission has no shared effect and is omitted.

The clock, notification and masked release operations are atomic at these
boundaries. The model abstracts away GHC scheduling, exception delivery
inside those operations, clock precision and overflow, HTTP, retries and
other clients. Eligibility enables a start. There is no fairness assumption
or guarantee that the scheduler runs it. The finite clock and completed
callers allow terminal states, so TLC's deadlock check is disabled.

## What to check in a run

The verifier prints the Git revision, state counts and traces. The full `step` search must exhaust 154,464 distinct states with an empty
queue. Review any change in coverage before updating that count.
The [Hspec examples](../../test/ClientSpec.hs) under `shared pacing` exercise
the same boundary with an [injected clock](../../examples/RecordedSession.hs).
Run them with the [offline verifier](../../CONTRIBUTING.md#verify-and-reproduce-ci).

| Check | Model property and trace | Hspec observation |
| --- | --- | --- |
| `spaced`, `noOverlap` | All adjacent starts are at least two ticks apart. TLC must reach a data start at tick 2 with the tick 0 www response still open. | “starts requests to both hosts…” holds the first response, observes www at 0 ms and data at 125 ms, then releases it and observes data at 250 ms. |
| `latestStart`, `startsAgree`, `noRecovery` | The slot retains the latest notification. Only notified calls have a start, including those cancelled in flight. `recoveryStep` selects ordinary steps that cancel a waiter at tick 1 and a response at tick 2. | “recovers when a caller is cancelled…” interrupts the wait at 62.5 ms, cancels the 125 ms response and observes starts at 0, 125 and 250 ms. |
| `oneRelease` | A waiting caller owns the slot. Each notified or cancelled admission has exactly one effective put, even after cleanup. | Both examples require later requests to enter and the calls to finish within the test timeout. They observe the effect, without counting MVar writes. |

The two `no…` predicates deliberately deny the example schedules so TLC
must produce witnesses. For the negative control, `faultyStep` restores a
real older timestamp on in-flight cancellation. Checking **only** `spaced`
lets TLC continue past the rollback and demonstrate the consequence. It must
show the second start at tick 2, cancellation restoring tick 0, then another
start at tick 2. Hspec would see 0, 125, **125** ms and fail its final assertion.
Recording the time of the cancelled wait instead would shift the last two
starts to 187.5 and 312.5 ms.

Each trace requires TLC exit 12, the named invariant violation and the expected
start times. Missing traces, timeouts and unrelated errors fail the check.
The bounded result applies to this model. The Haskell examples test specific
schedules and do not establish equivalence for all interleavings.
