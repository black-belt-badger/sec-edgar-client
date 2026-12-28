# Reviewing sec-edgar-client

Start with the caller and counterexample on the owning issue. Compare the
base and proposed head against the [package boundaries](../../design/architecture.md)
and [public interface](../../manual/README.md#public-interface). Check exposed
modules, types, version, dependency bounds and supported compilers. Keep pure
preparation and interpretation in the API and transport injection private.

## Reproduce the behavior

Use the [build prerequisites](../../CONTRIBUTING.md#build-prerequisites).
From a clean checkout of the proposed head, set `head` to the full SHA
from the review and run the [CI checks](../../CONTRIBUTING.md#verify-and-reproduce-ci).

```sh
EXPECTED_SHA="$head" runghc ci/Verify.hs
python3 ci/check-pacing.py
```

Inspect [ClientSpec](../../test/ClientSpec.hs) and the [filing tests](../../test/ReadFilingSpec.hs).
Flag any case where a regression could pass the current tests.

- **Pacing.** Share one client between both hosts. Hold a response open and
  look for starts at 0, 125 and 250 ms on the injected clock. Check that
  redirects, a reused connection failure and a final 429 cannot replay a GET.
- **Cancellation.** Cancel a waiting caller halfway through its delay, then
  cancel an in-flight call. The former preserves the previous start, the
  latter consumes its slot. Subsequent callers must progress. The bounded
  model checks schedules separately from the Haskell examples.
- **Resources.** Interrupt a body read and a gzip trailer read. Cancellation
  must propagate and close the response. Check complete framing and all gzip
  members before returning bytes. Preserve socket and TLS failures and close
  unsuccessful responses without decoding their bodies.
- **Public results.** Exercise `execute` and `readPrimaryDocument` with a 102
  followed by a 200 or 429. Count one GET per call and check the final body
  or `ResponseError (UnsuccessfulStatus …)`. A missing document sends nothing.
  Distinguish invalid identity, transport, status, JSON and payload
  [failures](../../manual/failures.md). Omit request headers and raw exceptions
  from evidence.

Check the installed [consumer](../../ci/Consumer.hs) and the refusal to
import the private library from both source archives. For downstream claims,
repeat the [public filing replay](../../manual/downstream.md) and verify
the resolved origins. Try losing a replacement while keeping its version.
Flag any missing test or unverified claim with the affected caller, a
reproducer and the expected result in the [revision handoff](../../CONTRIBUTING.md#decisions-and-handoff).
