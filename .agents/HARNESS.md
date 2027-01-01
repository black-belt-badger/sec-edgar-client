# AI-assisted software engineering

## Edit and check the offline guide

Use the [requirements table](../design/requirements/requirements.tsv) for
wording and owners. Read `design/requirements/README.md` in the checkout
for authority and applicability. Only the maintainer can change scope.
The Haskell definitions own behavior. Edit package membership in
`package.yaml` and regenerate the root Cabal file with Hpack 0.39.6.
Keep existing lessons, tests and models at their own paths.

The checkout has one generator and a separate fault test. Use Linux x86-64
with Node 24.22.3 as pinned in `design/evidence/receipt.json`. It uses
only built-in modules. No package install, browser or diagram service is needed.
The renderer emits PlantUML, SVG and text from the same reviewed events.
It uses fixed coordinates and emits text without measuring local fonts.

```sh
export LC_ALL=C.UTF-8 TZ=UTC
node scripts/derive.mjs --offline --check
node scripts/check-views.mjs
```

For an intentional change, edit the scenario in `design/evidence/tasks.json`
or its cited source. Keep literal output from a reviewed replay. Rerun
affected checks before refreshing input SHA-256 values and the review date.
See `design/evidence/README.md` for the receipt rules. Run
`node scripts/derive.mjs --offline --write`, inspect the complete diff and
commit the reviewed outputs. Remove obsolete files explicitly after review.
Check the committed tree again. To compare a second empty directory, add
its path after `--write`. To inspect each fresh source extraction before
building, run `node scripts/derive.mjs --offline --archive ROOT`. Add the
directory containing the rendered module pages as the last argument to
check Haddock anchors. Keep the two archive reviews and hosted review separate.

Keep the [past](../design/past.md) append-only. Update the
[present](../design/present.md) deliberately and leave the
[future](../design/future.md) to the maintainer. A changed input, new
decision or elapsed review date retires affected evidence. Stop the
disputed claim and report the input, counterexample and impact to the
issue owner. Never fix a discrepancy by editing generated prose.

Humans and assistants follow the [working agreement](workflow-v1.md) and
the same [contributor workflow](../CONTRIBUTING.md).
Start from the owning issue, the [package boundaries](../design/architecture.md)
and the [user manual](../manual/README.md). Agree on an observable outcome
and how to verify it. Use the repository's Hpack manifest and run the same
[verification commands as CI](../CONTRIBUTING.md#verify-and-reproduce-ci).
Use the [reviewer brief](agents/haskell-reviewer.md) to check caller behavior,
counterexamples, changed links, commands and snippets. Follow the
[decision history and handoff](../CONTRIBUTING.md#decisions-and-handoff)
and keep unfinished acceptance on the issue or review.

## Human decisions and agent reviews

Follow the [BBB maintainer
policy](https://github.com/black-belt-badger/black-belt-badger/blob/main/docs/maintainer-policy.md).
The maintainer holds approval authority for this repository. Use the owning
issue to reach the maintainer and record the decision, scope and stopping point.
Agents may investigate, implement and test within that scope. Return to the
maintainer if the requirement, risk, scope or decision owner changes. Starting
or resuming parked work, running hosted checks, merging and publishing to
Hackage each require maintainer authorization. When the maintainer requests a
green draft PR, hand back the draft once CI passes.

An independent reviewer did not author the change. A technical verdict applies
to the recorded revision and supplies evidence for the maintainer’s decision.
Follow the [Client reviewer brief](agents/haskell-reviewer.md). When contract
and
failure reviews are required, use distinct reviewers on the same candidate
and dependency pins. Link the owning decision from the PR and record the
base, tested head, resolved API revision, each reviewer's identity and role,
verdict, commands or evidence, and open findings. Recheck affected evidence
when inputs change. For transport changes, identify the offline example and
observed behavior. For archive consumer checks, record the archive digest
and which Client and API the consumer actually used.

No approvals are currently delegated. A delegation is a dated decision on the
owning issue. Record the delegate, repositories, permitted actions, limits,
reserved decisions and expiry. Link the grant from this guide while it applies.
Check the latest entry for expiry, changes or revocation before acting. Record
any change at the same location and update the link here when the delegation
ends.

## Client verification handoff

For [BBB #66](https://github.com/black-belt-badger/black-belt-badger/issues/66),
read the [approved requirements](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983)
before inspecting results. Record a prediction, a distinguishing case and an
unknown. Use the checkout-only Liquid Haskell guide at `ci/liquid/README.md`.
Review contexts, declarations and export routes against the previous evidence.
Record limitations alongside receipts. The default Stack plan still runs the
ordinary tests, archive checks and public consumer.

## Assistant discovery

| Assistant | Repository entry point |
| --- | --- |
| Codex | [AGENTS.md](../AGENTS.md) |
| Claude Code | [CLAUDE.md](../CLAUDE.md) imports `AGENTS.md` |
| Gemini CLI | [GEMINI.md](../GEMINI.md) imports `AGENTS.md` |
| GitHub Copilot | [Repository instructions](../.github/copilot-instructions.md) point to the shared guidance |

Use the assistant's normal workspace discovery from the checkout root.
The checked-in workflow requires no assistant-specific setup to build
and verify the package.

## Preview project state

At handoff, compare the issue and review with the target branch, the relevant
user documentation and any release record. Preview proposed corrections
before editing those records. For each discrepancy, cite the source and
revision, the destination and the proposed correction. State which evidence
is missing or still needs verification.

- A planned change has an issue or an accepted proposal. A local candidate
  and its verification results can be recorded here.
- An integrated change has a review and a resulting commit on `main`.
  Record the integration SHA when it differs from the tested head.
- A published change has an available artifact containing that revision.
  Record the public version and verify the download and downstream use.

See the [candidate and publication checklists](../CONTRIBUTING.md#track-candidate-and-publication)
for the release evidence. Share the preview with the reviewer and apply
scoped corrections when requested.
