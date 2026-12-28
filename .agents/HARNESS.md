# AI-assisted software engineering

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
