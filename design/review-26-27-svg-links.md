# EDGAR #26 SVG reference repair

The [SVG dependency repair receipt](review-26-27-svg.md) records the preceding
candidate. The SVG reference repair adds new source and documentation identities.

| Package | #26 checkout and SVG reference fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `dc30df16571f34eb195ccb84cb0017a4c7cd24ab` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `bf5a9fcc56dcbf054d5edaf32d4ec4bbf8afaf71` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `5f1e18a491b6276ad274da14465ab4623d69b7fe` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `6b6b93a6eb894b020c52d70734bac8684f4ae231` |

The SVG reference repair commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-svg-links/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `6e7800c6c645ca99f1b0c853fc7c8c09fa30dcaffc27acac6608984297184e87` |
| sec-edgar-api | stack | `9531e3f3f3cfdd5cfada280bea8e9a9deb9fecf1d49d328fdb10777c048e604c` |
| sec-edgar-api | docs | `8108a05697fd3eb654255d1488b2529c6070eb6a7baf6afb61ec2996827f4a65` |
| sec-edgar-client | source | `d13709f4c8567d24cc5e895d20301b2c1a31e1915fd0d75d193370fe2018cf0f` |
| sec-edgar-client | stack | `4c3637168f4cff0edc1abcd108dc9de9035c249d3be2b782b1ba4f7314a34cd7` |
| sec-edgar-client | docs | `ac037433ba478ead1eab30b8ee7737996679c78c750630f9a90affbc0f6bc2db` |

## Acceptance replay

- Both commands follow `xml-stylesheet` processing instructions and inline
  SVG XLink references through the bundle resolver. The checker validates
  SVG element IDs, including fragments on external `use` and same-document
  paint references. SVG view and media selectors still resolve without
  requiring an element with the selector as its ID.
- Both reviewer fixture sets retained the requested stylesheet and SVG
  files byte for byte. Renaming a target ID while leaving its file in place
  was refused. Removing the stylesheet or SVG target was also refused.
  The shipped regression covers both conditions in both packages.
- The replacement bundles repacked byte for byte under C and C.utf8 and
  passed existing navigation, object, responsive image, stylesheet, UTF-8
  link, and search checks with a symlinked TMPDIR. Both original leaked
  bundles were refused. Bundle inventories match the preceding revision
  and only the contributor guide bytes changed. Normalized metadata and
  inherited method links passed comparison.

## Build and verification

The [repair manifest](review-26-27-svg-links.json) records compiler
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
independent verification. Anonymous issue pages showed API #26, #27, #7
and Client #4 remain open with their earlier comments. A posting route to
the authorized issue host was requested. The refreshed comment drafts in
`final/issue-comment-drafts.md` and the four resulting URLs remain pending
host posting.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
