# EDGAR #26 documentation asset repair

The [SVG dependency repair receipt](review-26-27-svg.md) records
the current local candidate identities and SVG dependency checks.

The [transitive documentation repair receipt](review-26-27-imageset.md) records the preceding
candidate. The documentation asset repair adds new source and documentation identities.

| Package | #26 checkout and documentation asset fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `f354fcb57ce312a6bbc4fdc38e0165f256c23610` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `4967b0b1e23ec99fc01de7a14cb58e07fc5ea27f` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `14586815c51e5fb81c9c88d365fbf48a1fd5e3f9` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `8ea133e1d66c7d3194cfbbfbdb82822acfc579f8` |

The documentation asset repair commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-objects/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `9eee118bef294196a37d461ade1597d16f210542e356c29538bc83583224cba9` |
| sec-edgar-api | stack | `16d39471f1c158a78ab89197de5acfd0af2b7fe1cf6ff317484d5c20f6773f4c` |
| sec-edgar-api | docs | `6521def79eba327ab820cde7669292fa1c7801cdaf8ccf7661c5773306a89400` |
| sec-edgar-client | source | `cdb2f7dddb369f3985757dad6d13a1be7be66b774821c75324eecb65b82d8549` |
| sec-edgar-client | stack | `ccafe9a469603779932d589ea5d737985f737e61318fbcef30d6c05f48ac7d4b` |
| sec-edgar-client | docs | `926aa79b0143e582bd0cc0b4e0cca296c2174b9d0416fd7a6ffb569779485c9b` |

## Acceptance replay

- HTML `object` data is followed by both pack and check. Both reviewer
  embedded SVGs survived packaging byte for byte. Removing either made
  the checker report the missing asset.
- Both commands share bundle-local lookup for relative and same-package
  Hackage documentation paths. The reviewer’s absolute and relative SVG
  fixtures passed under C and C.utf8. Removing each target made the checker
  fail. The maintained regression also checks missing anchors on the
  absolute target and exercises the API and Client package names.
- Both commands passed existing navigation, anchor, stylesheet, responsive
  image, UTF-8 link, and search regressions with a symlinked TMPDIR. Both
  replacement bundles repacked byte for byte across locales. Both original
  leaked bundles were refused. Bundle inventories match the preceding
  revision and only the contributor guide bytes changed. Normalized
  metadata and inherited method links passed comparison.

## Build and verification

The [repair manifest](review-26-27-objects.json) identifies the compiler
executables, matching Stack snapshot DBs, source and documentation digests,
and paired consumer origins. The shared run contains `environment.sh`,
`stack-replay.sh`, `cabal-replay.sh`, `srcset-replay.sh`, and
`replay-doc-fixtures.py`. The owning verifiers passed on GHC 9.10.3 and
9.2.8, including linkage preflights, measured reads, and both installed
consumers. Hpack 0.39.6 reproduced both manifests. The Cabal paired filing
and managed replays used the two replacement tarballs, as confirmed by
its plan.

The archive reader and fixtures are byte-identical to the preceding
candidate. All 72 budget cases passed on the new archives with matching
retained binaries. Both entry points staged byte-identical contents at
34,603,008 source bytes. Regular-file and FIFO oversized inputs were
refused after 34,603,009 bytes, leaving 126 unread with no staging or
private-copy leak. Archive and cancellation self-tests passed under umask
077 in plain and setgid scratch with the same binaries.

## Status

The 24-case paired wire replay reproduced only the two known Client #21
failures. Client and coordinated release status remain **HOLD**.
Maintainer integration, hosted candidate checks, approval and publication
remain pending.

Anonymous Git confirmed all four remote refs. The issue host attests all
four native Development associations, which were unavailable for
independent verification. Anonymous reads confirmed API #26, #27, #7 and
Client #4 are open and still carry their earlier comments. The browser
access host was unavailable. The refreshed comment drafts are in the
run’s `final/issue-comment-drafts.md` and are pending a permitted posting
path or issue host handoff.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
