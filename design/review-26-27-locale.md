# EDGAR #26 documentation locale repair

The [documentation link repair receipt](review-26-27-closure.md) records
the current local candidate identities and the transitive-link and anchor checks.

The [regular-read repair receipt](review-26-27-repair.md) records the preceding
candidate. This locale repair adds new source and documentation identities.

| Package | #26 checkout and locale fix | #27 checkout and tested source |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-api` · `f3a7e5bfd533a8a1e48fa59db200ffa8cc2b3b61` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` · `94a6d0defbae374633d7e530bfa636766ab374b0` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-26/sec-edgar-client` · `1cab1303d7bef136070e42704f4f1f642dc3c921` | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` · `5d031c42fc98dd68cebb80b6fd16bd092b7366f7` |

The locale source commits are on `issue-26-portable-haddock` and
are ancestors of `issue-27-bounded-archive-reads` in their owning repositories.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-doc-locale/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `7b7fa4a96394a8dfe87624c50740486591349635ad8464a36bdef695f2863c4d` |
| sec-edgar-api | stack | `7417f0075001b015d44a5f7f46504fbd9b498181cb2f2922e7484f19c2614ee5` |
| sec-edgar-api | docs | `3d36074235191c1d46b8856f945d7988be2a717562832a67cfb76473588683ff` |
| sec-edgar-client | source | `b508c54879d93e3524fda7f8017b359d5ad1df38e83d0fa61611b887aebdb150` |
| sec-edgar-client | stack | `069126f75fc1f3ba55d5188feed1d64bc22517e1a8dfa92019a9f0b29b3709d6` |
| sec-edgar-client | docs | `b026f26437975e4b5ea5fcb08d71ac0c229f125a5b1eb7a657df655187da1f9f` |

## Acceptance replay

- The preceding checker raised an ASCII encoding error under `C` whether
  the UTF-8 target existed or was missing. The two checkers now preserve
  percent-decoded URL bytes when resolving filesystem paths and convert
  UTF-8 archive names to the filesystem representation before extraction.
- The maintained regression round-trips a bundle containing literal and
  percent-encoded links, accepts the present target and verifies the
  broken-link diagnostic after removal. Both exported command copies
  passed under `C` and `C.utf8` with Python UTF-8 mode and locale coercion
  disabled.
- A separate packaging replay injected a transitive UTF-8 manual target
  into scratch PAX inputs. Both packages exported the present target and
  rejected the missing one. Their fixture archives were byte-identical
  across the two locales. Both pack and check passed through symlinked
  `TMPDIR` because the commands now resolve the temporary root before
  comparing bundle-relative paths.
- The regenerated Hackage bundles repacked byte-identically across the
  two locales. The original leaked bundles and the missing-Source case
  were refused. Retained members, inherited method targets and normalized
  gzip/TAR metadata passed comparison.

## Build and verification

The [repair manifest](review-26-27-locale.json) identifies the compiler
executables, matching Stack snapshot DBs, source and documentation
digests, and paired consumer origins. Use the run's `environment.sh`,
`stack-replay.sh`, `cabal-replay.sh` and `locale-replay.sh`. The current
owning verifiers passed on GHC 9.10.3 and 9.2.8, including linkage
preflights, the measured archive regression and installed Stack and
Cabal consumers. The Cabal fixture and managed replays used the two new
canonical tarballs, as confirmed in the pair's plan. The archive-reader
code, limits, fixtures and compiler pins are identical to the previous
candidate. The preceding regular-read receipt retains the independent
buffered mutations and restrictive-permission checks.

## Status

The 24-case paired wire replay still reproduces only the two known Client
#21 failures. Client and coordinated release status remain **HOLD**.
Maintainer integration, hosted candidate checks, approval and publication
remain pending.

The issue host attests all four native Development associations, and
anonymous Git previously confirmed the four refs. The associations were
unavailable for independent verification. Evidence comments for API #26
and #27 and replacement manifest references for API #7 and Client #4
remain unposted. Browser access was unavailable. The refreshed drafts
are in the run's `final/issue-comment-drafts.md`.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
