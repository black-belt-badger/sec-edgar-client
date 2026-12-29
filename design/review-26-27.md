# EDGAR #26 and #27 local replacement candidates

The [review repair receipt](review-26-27-repair.md) records the current
local replacement candidates and deterministic regular-file read checks.

The tested source commits are the #27 implementation parents of the
receipt-only review commits. This receipt and its manifest are excluded
from both source distributions. The final review heads are recorded
separately in the run's `final/review-heads.json`.

| Package | #26 checkout and tested implementation commit | #27 checkout and packaged source commit |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `f3ca1bf783d8e1b664716f382ecd09761000d6b0` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `217e88be2c5fda225fcf57faa58adda00d0d8cf7` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `22b1427af9da079a7f7cd48bb71fe23d14a67924` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `794bbc2aa015855562e796d5695e6f42e949845c` |

The paired branches are `issue-26-portable-haddock` and `issue-27-bounded-archive-reads`.
The shared artifacts and manifest are under `/var/tmp/9rove-marek/edgar-26-27/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `1811aea0e16504423e91b163c061f24bb08e54b38c782c5f4bc2bcedb2047085` |
| sec-edgar-api | stack | `9290e8296fac92a8f3ffc01d782460424bf14b5491e8c41148ad0cbd6ff9b735` |
| sec-edgar-api | docs | `7366cacac1211bb01322f99ceaf3991d4583bcb23f0a70d2e7126ea89df7d6a1` |
| sec-edgar-client | source | `ca415a776b5f6f07afb4720d9c51b9800e2acb5ba15c6a910fa4807d67971445` |
| sec-edgar-client | stack | `a28b00e50b2c1923220408fcddb54302002907313f36c461ee2f3cf3d4175423` |
| sec-edgar-client | docs | `b8260540848d8d32fdd6e266b0e5ac440e73aa832c61c09965a5c8d0b112d202` |

The [machine-readable manifest](review-26-27.json) retains the original
source and review SHAs and archive hashes alongside the replacements.

## Acceptance evidence

### API #26 and Client documentation

- Both immutable original docs archives failed the maintained checker under
  `C` and `C.utf8` with a machine-path diagnostic for the generated `Paths`
  page. The integrated Arkalos report identified six paths in each page.
- Each owning package ships the documented offline command and its helper.
  The command repairs internal and inherited-method links, includes linked
  manuals and examples transitively, and drops the generated page after
  checking retained HTML, Markdown and JSON references.
- The replacement checks re-extracted the Hackage bundles, scanned their
  files for reviewer-machine prefixes, verified public Source and required
  private Source links, followed manual and sibling links and local and
  cross-package anchors, and checked Contents URLs and search assets and
  search entries. Hackage generates the package page behind Contents.
- Byte-identical packaging was checked from identical generated inputs
  under both locales. The checker refused a reintroduced machine path and
  a removed public Source target in both locales. Logs are
  `docs-first.log`, `docs-second.log`, `pack-*.log`, `docs-check-*.log` and
  `docs26-original-*.log`.

### API #27 and Client archive tooling

- The original read/close probe completed eight cases per locale. Every
  exact-limit case staged byte-identical contents. Every 127-byte-tail case
  refused and consumed 34,603,135 source bytes with zero left unread. The
  expected probe exit was 1 with four budget mismatches.
- The replacement read/close probe completed eight cases per combination
  of compiler, locale and read mode. Default reads and forced short reads
  (a 4,093-byte syscall cap) both measured 34,603,008 source bytes at the
  exact limit. Every exact-limit staging matched the packaged source bytes.
  Every over-limit refusal read 34,603,009 bytes, left 126 unread, created
  no staging destination and removed the private copy.
- The maintained verifier compiles the checker and runs a separate Linux
  FIFO regression through both archive entry points. It verifies exact
  staging, the unread tail, wrong digest, and existing destinations. The
  fixture suite covers cancellation, EOF, malformed and truncated gzip,
  concatenation, trailer failures, and the original TAR path, mode, size,
  header count and staging rules. The permission controls passed under
  umask 077 in ordinary and mode-2770 scratch, on both compilers and
  locales. Logs are `old-budget-*.log`, `final-budget-*.log`,
  `fifo-*.log`, and `fixtures-*.log`.

## Build and candidate replay

Use the paired compilers and cache recorded in the manifest. The local
setup used Stack 3.11.1/Hpack 0.39.6, Cabal 3.16.1.0, Python 3.13.5 and
cmark-gfm 0.29.0.gfm.13. The replay streamed from the existing locked Stack
snapshots and retained secure Cabal index with package access forced
offline. Run heavy builds serially with two jobs on the shared runner.

```sh
run=/var/tmp/9rove-marek/edgar-26-27
. "$run/environment.sh"
# Verify each branch at the packaged source commit in the manifest.
# Use the corresponding compiler on PATH and its stack.yaml or ci/stack plan.
EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs
EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs 9.2.8
```

The two owning verifiers run the seeded strict tests in each checkout and
independently in each Stack and Cabal source archive. They build Haddock,
run the installed consumers, and check that private modules remain hidden.
The Cabal archive used for the docs and candidate-origin consumer matches
the independently generated Cabal verifier archive. Each archived regular
file was also compared with its Git blob, and the manifest inventories
record explicit directory counts by producer. The consumed snapshots
retain the checked-in Client Stack API pin.

This run used the packaging and regression commands from the
[contributor guide at the recorded revision](https://github.com/black-belt-badger/sec-edgar-client/blob/061e63193e21484027085b337c7b46586a2c84af/CONTRIBUTING.md#package-and-check-hackage-documentation).
The run's `stack-replay.sh`,
`probe-final.sh` and `cabal-replay.sh` record the exact local setup.
The full logs, plans, compiled consumers and replays are under the shared
run directory. `final/paired-origins.json` records the successful Cabal
fixture consumer's origins. The project selects both canonical source
tarballs and takes fixtures from the matching Client extract.


The Cabal consumers and the default and lower-bound dependency test builds
completed successfully. The new paired loopback replay reproduced Client
#21 in exactly two of 24 cases, for ticker and filing-document queries
receiving HTTP 102 before the final HTTP 200. The expected unequal result
is retained as a release gate. All other loopback controls matched.

## Retained evidence and pending gates

The reviewed Arkalos report and tools at integrated commit
`5b385eafaddcdcadf54a1c2d9b02dbbde29be47e` match their accepted contents
at `3d1d44d08853776cf0004ba455d2775e2ad7b8ed`. The original archives and
manifest remain historical inputs. Four intermediate Stack profile and
dependency/runtime-floor checks, advisory inventory, public Git consumer,
and external dependency links are retained evidence at the revisions
identified by those records. The library, test, example and locked plan
trees are identical to the two implementation bases. The current runs
exercise the changed tooling and new artifacts.

Client #21 stays open and the Client and coordinated verdict remain
**HOLD**. Maintainer integration, hosted CI and candidate checks, upload
consent, redownload/hash and signed-out rendering, separate publication
approval and the index-only consumers remain due.

The issue host publicly attested the four native Development associations
before implementation. Anonymous repository reads confirm the four remote
branch names at their supplied bases, while the signed-out Development UI
does not expose the associations. The local commits use those same
branches. Tracker receipt pointers for API #26, #27, #7 and Client #4
remain pending because this run excludes authenticated API calls and has
no available browser session. The prepared update text resides at
`final/issue-comment-drafts.md`. The issues stay open.

[Refinements for API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26#issuecomment-7983006147) ·
[Refinements for API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27#issuecomment-7983006700) ·
[Arkalos review](https://github.com/black-belt-badger/arkalos/blob/5b385eafaddcdcadf54a1c2d9b02dbbde29be47e/docs/release/edgar-adversarial-review-35.md) ·
[API #7](https://github.com/black-belt-badger/sec-edgar-api/issues/7) ·
[Client #4](https://github.com/black-belt-badger/sec-edgar-client/issues/4) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
