# EDGAR #26 responsive image repair

The [transitive documentation repair receipt](review-26-27-imageset.md) records
the current local candidate identities and responsive-image checks.

The [stylesheet repair receipt](review-26-27-css.md) records the preceding
candidate. The responsive image repair adds new source and documentation identities.

| Package | #26 checkout and responsive image fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `cf8e83c79a268d89fb4e7095d68011c81580132f` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `3dbc3c9e5c82f97440d75ba5b85d4ae66305d551` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `ed9f6307b1e6642a17df21e35201fdd4121a183a` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `a0da5f85c4e3c46e9594eefde3e9d5302686f223` |

The responsive image repair commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-srcset/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `d87dcb1ba97dde3ead18bce20bd97a52061439cc7ca45254c2dc3e7cb405ca48` |
| sec-edgar-api | stack | `b06fce5a44cc56dcacb3284672bbe1fe47a07288536895b4ad7b2e8f5b0a1b20` |
| sec-edgar-api | docs | `dcdb92c8742230e74d538b705201129b91d786c9b596051dd45a93527f9a6629` |
| sec-edgar-client | source | `db29cde97abe120978c844a60cccb78fcd88521a035a7e0cef5c09b6889afcf1` |
| sec-edgar-client | stack | `600c74b752524059241ee23abc7322bf0465dfe43b11d0fc0c2ae56a2233545a` |
| sec-edgar-client | docs | `4e4b30018622583cd394cca28e31ff45070e7398315d3f0f8db90edea6bfb6c8` |

## Acceptance replay

- The preceding checker accepted the reviewer bundles in C and C.utf8
  even though they omitted `manual/diagram-hi.svg`. The current packers
  retain that file byte-for-byte from both reviewer source tarballs.
  The current checkers report the broken link after it is removed.
- The maintained regression covers `img` and `source` candidates, width
  and density descriptors, commas in URLs, and recovery after malformed
  descriptors. All local candidates in the fixture were retained. The
  checker refused each candidate's removal.
- Both command copies passed in C and C.utf8 with a symlinked TMPDIR.
  Both replacement Haddock bundles repacked byte-identically across the
  locales. The original leaked bundles and missing required links were
  refused. Retained members, inherited method targets and normalized
  gzip/TAR metadata passed comparison. Against the stylesheet repair
  bundles, both member inventories matched and only `CONTRIBUTING.md`
  bytes changed.

## Build and verification

The [repair manifest](review-26-27-srcset.json) identifies the compiler
executables, matching Stack snapshot DBs, source and documentation
digests, and paired consumer origins. The shared run contains
`environment.sh`, `stack-replay.sh`, `cabal-replay.sh` and
`srcset-replay.sh`. The current owning verifiers passed on GHC 9.10.3
and 9.2.8, including linkage preflights, measured archive reads, and
installed Stack and Cabal consumers. The Cabal fixture and managed replays
used the two new canonical tarballs, as confirmed in the pair's plan.
The archive reader, fixtures and compiler pins match the preceding
candidate. Replaying all 72 read-budget cases on the new source archives
with the matching retained reader binaries passed in both locales.
The stylesheet repair receipt retains the independent permission and
cancellation evidence.

## Status

The current 24-case paired wire replay reproduces only the two known
Client #21 failures. Client and coordinated release status remain
**HOLD**. Maintainer integration, hosted candidate checks, approval and
publication remain pending.

The issue host attests all four native Development associations, and
anonymous Git confirmed all four refs. The associations were unavailable
for independent verification. Evidence comments for API #26, #27, #7
and Client #4 remain unposted. Anonymous reads showed all four issues
open with their earlier comments. Browser access was unavailable. The
refreshed drafts are in the run's `final/issue-comment-drafts.md`.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
