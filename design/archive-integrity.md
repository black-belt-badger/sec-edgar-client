# Client archive integrity receipt

[API #21](https://github.com/black-belt-badger/sec-edgar-api/issues/21)
owns this paired change. The Client branch `issue-21-archive-integrity`
starts at `fd3f5da0de6fd3bfcd80a43026cad2a4e0f9469f`. The tested change
is `1a96e3f1c693c9becdeb83d6cd75f3b8756e5a3e`. See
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

The same full verifier passed on GHC 9.2.8 and 9.4.8. Each of the
three completed versions passed 27 examples in the checkout and 27
in each independently staged archive. The standalone checker compiled
with warnings as errors and passed on all six supported GHC versions.
Full-verifier evidence for 9.6.7, 9.8.4 and 9.12.4 is pending hosted CI. Both archives built Haddock, ran the offline tutorials,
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
| Stack `sec-edgar-client-0.1.0.0.tar.gz` | 71 + 20 | `89789577338c4f0e034b2bf1057c5f8aced87831eecb04e61cc5d9d288a25618` |
| Cabal `sec-edgar-client-0.1.0.0.tar.gz` | 71 + 15 | `f3b943e586a0572bb627a27357783ce3378282b66202ea682b799cbb79aba63e` |

The clean downstream Cabal application also built from these verified
Cabal sources and the corresponding API archive. It replayed the recorded
8-K body, the recorded HTTP 503 and the missing-primary-document case.
Results and artifact paths are in the API receipt. Carry the paired receipt
into [Client #4](https://github.com/black-belt-badger/sec-edgar-client/issues/4)
and [API #7](https://github.com/black-belt-badger/sec-edgar-api/issues/7).
Hosted head and merge checks and candidate approval follow local review.
