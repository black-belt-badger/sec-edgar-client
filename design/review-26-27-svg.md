# EDGAR #26 SVG dependency repair

The [SVG reference repair receipt](review-26-27-svg-links.md) records
the current local candidate identities and SVG reference checks.

The [documentation asset repair receipt](review-26-27-objects.md) records the preceding
candidate. The SVG dependency repair adds new source and documentation identities.

| Package | #26 checkout and SVG dependency fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `2a97b8f981dd4ac9314e063bc869edb29c78b653` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `7c8b50b1640f48e6da11051777a26f4ad8f7c1e6` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `241052419492d0ceb74b4387a4e36bf1c747e7b1` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `3aabb6934f2d8ae2397771d92386e930f9adda76` |

The SVG dependency repair commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-svg/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `40f857c0699c0d7a6293a3acce582b55a340089250e709c187ecb0056216c4d9` |
| sec-edgar-api | stack | `d66bdf2b4db53b344466e19a78eddeab0e187f968ae87d80bf03607e86aabf0e` |
| sec-edgar-api | docs | `d898158cba471eda3ed1b60c04362a8138837ca1249937a54263b2ff4feab02d` |
| sec-edgar-client | source | `461dc8c82600ddae6a5b0efcd9c7795078404ecb9429ad166423ab6c53b70be9` |
| sec-edgar-client | stack | `6e85fd3d417fbb82dc262abfe637479338eab685402c5679046f54e8a30849b3` |
| sec-edgar-client | docs | `edcd7ccd6f789de0c5beac7531ca607273ade8456c2b0939e5b2d300dcafaba2` |

## Acceptance replay

- Both commands follow SVG `href`, namespace-qualified XLink `href`, and
  CSS URLs through the shared bundle resolver. The SVG input is parsed as
  XML. The regression exercises both kinds of href, an SVG stylesheet,
  a same-document paint reference, and missing nested targets.
- Both reviewer fixture sets retained the outer and inner SVGs byte for
  byte. Removing each SVG independently made the checker fail. The
  shipped commands and fixture repacks passed under C and C.utf8 with a
  symlinked TMPDIR. Existing object, same-package Hackage, navigation,
  responsive image, stylesheet, UTF-8 link, and search checks passed.
- The replacement bundles repacked byte for byte across locales. Both
  original leaked bundles were refused. Bundle inventories match the
  preceding revision and only the contributor guide bytes changed.
  Normalized metadata and inherited method links passed comparison.

## Build and verification

The [repair manifest](review-26-27-svg.json) records compiler executables,
matching Stack snapshot DBs, source and documentation digests, and paired
consumer origins. The shared run contains `environment.sh`,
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
independent verification. Anonymous issue pages showed API #26, #27, #7
and Client #4 remain open with their earlier comments. A posting route to
the authorized issue host was requested. The refreshed comment drafts in
`final/issue-comment-drafts.md` and the four resulting URLs remain pending
host posting.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
