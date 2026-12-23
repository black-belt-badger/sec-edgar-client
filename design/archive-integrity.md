# Client archive integrity receipt

This receipt records the original archive-tooling baselines. The
[paired #26 and #27 receipt](review-26-27.md) records the later correction
for descriptor read-ahead and its measured source-read limits.

[API #21](https://github.com/black-belt-badger/sec-edgar-api/issues/21)
owns this paired change. The Client branch `issue-21-archive-integrity`
starts at `fd3f5da0de6fd3bfcd80a43026cad2a4e0f9469f`. The tested change
is `c2dfc2b71db662ca4fabe4951ae9fa1beaedf7a8`. See
`design/archive-integrity.md` in the sibling API checkout for both revisions,
the full contract, and the combined archive evidence.

The shared checker enforces 33 MiB compressed per archive, 32 MiB expanded
including TAR padding, 128 TAR entries including explicit directories and
16 MiB per file. It checks portable file and directory permission bits
before staging the bytes with the local umask. Client's copies of
`ci/SourceArchive.hs`, `ci/SourceArchiveFixtures.hs` and
`ci/ReviewArchive.hs` match the reviewed API copies. Client retains its
independent Stack/Cabal archive builds and public API pin
`4904dc8c1c21a92f51cb18a9d3ae500de18754c8`.

On Linux, this passed using GHC 9.10.3, Stack 3.11.1/Hpack 0.39.6,
Cabal 3.16.1.0 and the locked dependencies in `/home/marek/.stack`.

```sh
export STACK_ROOT=/home/marek/.stack
export PATH="/home/marek/.ghcup/ghc/9.10.3/bin:$PATH"
EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs
```

The repaired fixture compares archive staging modes with freshly created
controls under the same scratch parent and umask. It passes with plain and
mode-2770 scratch on GHC 9.10.3 in both `C` and `C.utf8`. It also passes
with mode-2770 scratch on all six supported GHC versions after compiling
with warnings as errors. Special bits carried by TAR entries still fail
validation. Logs are under
`/var/tmp/9rove-marek/edgar-21-setgid.Q4pvzP/sec-edgar-client`.

The full GHC 9.10.3 verifier passed with mode-2770 scratch and 27 examples
in the checkout and in each archive. The pre-repair packaging commit
`1a96e3f` also passed the full verifier on GHC 9.2.8 and 9.4.8 with ordinary
scratch. Both refreshed archives built Haddock, ran the offline tutorials,
and built and ran the installed Client consumer. The Cabal archive passed
manual digest and reference review, and its own packaged
`scripts/ReviewArchive.hs --self-test` passed through Stack with zlib.
Changing a single byte in its README failed manual review with the original
digest. With the altered archive's digest, manual review and source
verification each rejected the mismatched README. Mode 000 on the intact
README also failed both verification paths. None of the rejected runs
created a staging directory. Client's Stack archive passed source
validation with a different explicit directory inventory, so manual review
with the fresh Cabal reference rejected it before staging.

| Artifact | Files + dirs | SHA-256 |
| --- | ---: | --- |
| Stack `sec-edgar-client-0.1.0.0.tar.gz` | 71 + 20 | `17df3934099317acb7b949abbdb10683ad8b04cdf6e0d25cd26a39c7c6459415` |
| Cabal `sec-edgar-client-0.1.0.0.tar.gz` | 71 + 15 | `650f6b08f67eda904d0c0216f3d8484be12ab2bfa8319d8e9248e6c5a02434d8` |

The clean downstream Cabal application also built from these verified
Cabal sources and the corresponding API archive. It replayed the recorded
8-K body, the recorded HTTP 503 and the missing-primary-document case.
Results and artifact paths are in the API receipt. Carry the paired receipt
into [Client #4](https://github.com/black-belt-badger/sec-edgar-client/issues/4)
and [API #7](https://github.com/black-belt-badger/sec-edgar-api/issues/7).
Hosted head and merge checks and candidate approval follow local review.
