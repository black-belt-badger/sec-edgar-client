# EDGAR #26 transitive documentation repair

The [documentation asset repair receipt](review-26-27-objects.md) records
the current local candidate identities and responsive-image checks.

The [responsive image repair receipt](review-26-27-srcset.md) records the preceding
candidate. The transitive documentation repair adds new source and documentation identities.

| Package | #26 checkout and transitive documentation fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `c26a742eb063dd36986dc5ea5ade53436f6bde38` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `a58989a44fae504e779ab8d9d71bd5a9966fdce8` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `5619ebee60477644246f843c747e1523d8a98680` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `037c0a5ca37b456f057fa36d24c4c03f587700fc` |

The transitive documentation repair commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-imageset/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `3fa958535633196521dba4704391b6f9582f928b6921469862eedc9962b9f9f1` |
| sec-edgar-api | stack | `3dff59ec6901d2f7c9d2751d037ffd70eb06fc467d1800db32b7b92ef12c221c` |
| sec-edgar-api | docs | `a39fe9725c7fad3231e2d8c78b89028bfe078bc87b8fdcda485158e169eace39` |
| sec-edgar-client | source | `31f8f6ef1ba1bb07bbf69aba32cb10438f7c8b3be5156b44ab72059a74cd6741` |
| sec-edgar-client | stack | `0bf2306f1eafa5238164c447b0fa8bc7f007339ee126e83c57e7ffbc221b8e35` |
| sec-edgar-client | docs | `6ca5185c83eab4f36afe1d4f8d19f8cae5a1c9baa0b4d0cf0d8bb5e3dab660d7` |

## Acceptance replay

- Both packers follow `.htm` pages through to their linked documents. Both
  checkers validate links and anchors to and from those pages. In the code
  review fixture, `supplement.htm` retained `diagram-detail.html` byte for
  byte. Removal produced the expected broken-link diagnostic.
- Both packers follow quoted image URLs in CSS `image-set()` options,
  including the prefixed form. The acceptance fixture retained both SVG
  candidates and the code review fixture retained both PNG candidates.
  Removing each candidate independently made `check` fail. The maintained
  regression also covers `url()`, CSS escapes, a nested gradient, and a
  quoted MIME type in `type()`.
- The current commands passed under C and C.utf8 with a symlinked TMPDIR.
  Both replacement bundles repacked byte for byte across locales. Earlier
  responsive-image, UTF-8 link, stylesheet import, anchor, search, Source
  and machine-path checks passed. Both original leaked bundles were refused.
  Against the preceding bundle, the inventories matched and only the
  contributor guide bytes changed. Normalized metadata and inherited
  method links also passed.

## Build and verification

The [repair manifest](review-26-27-imageset.json) identifies the compiler
executables, matching Stack snapshot DBs, source and documentation digests,
and paired consumer origins. The shared run contains `environment.sh`,
`stack-replay.sh`, `cabal-replay.sh`, `srcset-replay.sh` and
`replay-doc-fixtures.py`. The owning verifiers passed on GHC 9.10.3 and
9.2.8, including linkage preflights, measured reads and installed Stack
and Cabal consumers. Hpack 0.39.6 reproduced both manifests. The Cabal
filing and managed replays used the two replacement tarballs, as confirmed
by the pair's plan.

The archive reader and fixtures are byte-identical to the preceding
candidate. All 72 budget cases passed on the new archives with the
matching retained binaries. Both entry points staged byte-identical
contents at 34,603,008 source bytes. Regular-file and FIFO oversized
inputs were refused after 34,603,009 bytes, leaving 126 unread, with no
staging or private-copy leak. Archive and cancellation self-tests passed
under umask 077 in plain and setgid scratch with the same binaries.

## Status

The 24-case paired wire replay reproduced only the two known Client #21
failures. Client and coordinated release status remain **HOLD**.
Maintainer integration, hosted candidate checks, approval and publication
remain pending.

Anonymous Git confirmed all four remote refs. The issue host attests all
four native Development associations, which were unavailable for
independent verification. Anonymous reads confirmed API #26, #27, #7 and
Client #4 are open and still have their earlier comments. The prior
browser access check found no permitted signed-in session. The refreshed
comments are in the run's `final/issue-comment-drafts.md` and remain pending.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
