# EDGAR #26 documentation link repair

The [stylesheet repair receipt](review-26-27-css.md) records
the current local candidate identities and the stylesheet import and asset checks.

The [documentation locale repair receipt](review-26-27-locale.md) records the preceding
candidate. This link repair adds new source and documentation identities.

| Package | #26 checkout and link fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `7179850a0917a21ed43ef24368324c4acdac6da5` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `c22260b640f04b685ab5073b2737b3c828b04eb7` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `9575f279bc7838e571cd57b0455c115ec011e27a` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `f07721021d6c579fe3a7f0673ab6558654d12225` |

The link repair commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-closure/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `16d753527b4ace05fb9dce1a9a803266056a496598676b01e553595df8aa8b7a` |
| sec-edgar-api | stack | `024ac5cd599a2e74ab88a26faf03c26ffc4b6047e2b949d7e1bd0e4cbd6a03e0` |
| sec-edgar-api | docs | `4a976b4dbd54c67d9ff7fd14b8b3278bb127f6603ea3a9bd2d9c4e23aa23028b` |
| sec-edgar-client | source | `e0d6905827200c31041a6e2707a2cdb521c4fe665fc48d3c251bbc00abb07325` |
| sec-edgar-client | stack | `348d4b0dcc0d462a6843c02aa9612cd3a52170129f54161a744841d93713ee09` |
| sec-edgar-client | docs | `6347ce0e175d11e07b12fa9f7b582920f6b907705a4b2617b709466fb5a1652e` |

## Acceptance replay

- Against the preceding revision, the Markdown link copied its HTML target
  but left out the linked stylesheet. The prior checker also inferred an
  ID from an HTML heading without a declared anchor.
- The maintained regression now packs a Markdown-to-HTML-to-CSS chain,
  follows a circular manual link, and checks the retained stylesheet
  bytes after re-extraction. An additional command replay exercises both
  copied and preexisting HTML targets and refuses a missing stylesheet
  before packaging succeeds.
- The checker accepts a declared HTML heading ID, a named anchor and a
  generated Markdown heading link. The maintained regression removes
  the HTML heading's ID and verifies the missing-anchor diagnostic.
- Both command copies passed in C and C.utf8 with a symlinked TMPDIR.
  The regenerated Hackage bundles repacked byte-identically across the
  locales. The original leaked bundles, missing Source links and UTF-8
  target removal cases were refused. Retained members, inherited method
  targets and normalized gzip/TAR metadata passed comparison.

## Build and verification

The [repair manifest](review-26-27-closure.json) identifies the compiler
executables, matching Stack snapshot DBs, source and documentation
digests, and paired consumer origins. The shared run contains
`environment.sh`, `stack-replay.sh`, `cabal-replay.sh` and
`closure-replay.sh`. The current owning verifiers passed on GHC 9.10.3
and 9.2.8, including linkage preflights, measured archive reads, and
installed Stack and Cabal consumers. The Cabal fixture and managed replays
used the two new canonical tarballs, as confirmed in the pair's plan.
The archive reader, fixtures and compiler pins match the preceding
candidate. Replaying all 72 read-budget cases on the new source archives
with the matching retained reader binaries passed in both locales.
The regular-read repair receipt retains the independent
buffered mutations and restrictive-permission checks.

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
