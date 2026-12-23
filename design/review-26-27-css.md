# EDGAR #26 documentation stylesheet repair

The [responsive image repair receipt](review-26-27-srcset.md) records
the current local candidate identities and responsive-image checks.

The [documentation link repair receipt](review-26-27-closure.md) records the preceding
candidate. This stylesheet repair adds new source and documentation identities.

| Package | #26 checkout and stylesheet fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `9c28c7af4b381b2de97b15577660b23e3c8dd4d8` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `421bfc82d05171161f5b328e87eadb220dab0727` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `301331ba9806de5cfdef986414a4de47a1faf4b3` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `2fb1933396bedf56f18d77d1209be15b8c127e41` |

The stylesheet repair commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-css/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `00811b684011972a8fe7d10951d4e395a1cc870093636cbc7825de0133d9ee30` |
| sec-edgar-api | stack | `944afab7283db401f5355433f0a7ebb34438be90600a07e7fd3c3ea0eb76063a` |
| sec-edgar-api | docs | `a42a30dd096dd36f43e262c1e1a18fdb26b0353af6c1951506302dccde04ea1f` |
| sec-edgar-client | source | `ac4964bf8b7fb74c84b2f7905dbcac7ba0ea9f91a4c050c028d63d01cf8c78ba` |
| sec-edgar-client | stack | `3e68a6cc0cd8b7126a256f6654c2d964cffa8fd4849f20e143a4158337685c02` |
| sec-edgar-client | docs | `3de838faced569d444e21e7a07d716213e61b9209ea08c4afd70fbbf68912474` |

## Acceptance replay

- The preceding packer retained the first stylesheet and omitted its
  local import. The preceding checker accepted bundles with the
  CSS-referenced `synopsis.png` removed.
- The packer and checker now discover local CSS `@import` and `url()`
  references through the bounded document traversal. The regression
  follows Markdown through HTML and an imported stylesheet to an asset.
  The stylesheets import each other and the traversal terminates. The
  checker refuses the fixture after removing the asset.
- A separate pack/check replay retained a nested import, an escaped and
  percent-encoded asset, and assets referenced by embedded CSS. Both
  packers refused the missing-import and missing-asset fixtures. Both
  checkers refused a copy of the preceding bundle after the synopsis
  image was removed. These checks passed in C and C.utf8 with a symlinked
  TMPDIR and preserved byte-identical packaging across the locales.
- Both regenerated Hackage bundles repacked byte-identically across the
  two locales. The original leaked bundles, missing Source links,
  missing HTML anchors and UTF-8 target removal cases were refused.
  Retained members, inherited method targets and normalized gzip/TAR
  metadata passed comparison.

## Build and verification

The [repair manifest](review-26-27-css.json) identifies the compiler
executables, matching Stack snapshot DBs, source and documentation
digests, and paired consumer origins. The shared run contains
`environment.sh`, `stack-replay.sh`, `cabal-replay.sh` and
`css-replay.sh`. The current owning verifiers passed on GHC 9.10.3
and 9.2.8, including linkage preflights, measured archive reads, and
installed Stack and Cabal consumers. The Cabal fixture and managed replays
used the two new canonical tarballs, as confirmed in the pair's plan.
The archive reader, fixtures and compiler pins match the preceding
candidate. Replaying all 72 read-budget cases on the new source archives
with the matching retained reader binaries passed in both locales.
The archive and cancellation self-tests passed under umask 077 in plain
and mode-2770 scratch for both compilers and locales. The regular-read
repair receipt retains the independent buffered mutations.

## Status

The current 24-case paired wire replay reproduces only the two known
Client #21 failures. Client and coordinated release status remain
**HOLD**. Maintainer integration, hosted candidate checks, approval and
publication remain pending.

The issue host attests all four native Development associations, and
anonymous Git confirmed all four refs. The associations were unavailable
for independent verification. Evidence comments for API #26, #27, #7
and Client #4 remain unposted. Browser access was unavailable. The
refreshed drafts are in the run's `final/issue-comment-drafts.md`.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
