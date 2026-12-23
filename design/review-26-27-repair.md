# EDGAR #27 archive verification repair

The [documentation locale repair receipt](review-26-27-locale.md) records
the current local candidate identities and UTF-8 link verification.

The [previous paired receipt](review-26-27.md) records the first local review
revisions and keeps their artifact identities. This receipt is for the
replacement candidates after acceptance review. Both records are outside
the source distributions.

| Package | #27 checkout | Tested and packaged source commit |
| --- | --- | --- |
| sec-edgar-api | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-api` | `e9d5a1d16d66ff18848075ab415b3517d5c74037` |
| sec-edgar-client | `/home/marek/.codex/worktrees/edgar-27/sec-edgar-client` | `4cc2f55f9bea6aec5279a5aa7e96b3e91edd622b` |

Both review branches are `issue-27-bounded-archive-reads`.
The original #26 commits and their checkout paths are in the
[repair manifest](review-26-27-repair.json). The issue host attested all
four native Development links. Anonymous Git verified the four branch
refs. The signed-out view did not expose the associations.

Shared artifacts, manifest and review head identities are under `/var/tmp/9rove-marek/edgar-26-27/repair-regular-reads/final`.

| Package | Artifact | SHA-256 |
| --- | --- | --- |
| sec-edgar-api | source | `4b524c0038c41525b6094dd005c97635929b553a1d661b110027117398755c65` |
| sec-edgar-api | stack | `e53d243fd16a4678c01d33d29cd9ca98c4ee06b8e26517d5a2dff2c98220b713` |
| sec-edgar-api | docs | `246777491c23bab0a4f4c774ab7ffb71336b3b2800d4da44e8f18877dca6c5c9` |
| sec-edgar-client | source | `7a73130c69171ce54b45346aa603c04f1382a02117c70e87109a468e17845f1c` |
| sec-edgar-client | stack | `f3d88dc9f1772679c68e9c78c8e681c87cff1b299bcf2284d0d2a4b546c5f430` |
| sec-edgar-client | docs | `e8f13183f050bfc2873328010c2bf293a95e59d2ea0dc610689d2969ccf8e4b4` |

## Acceptance replay

- The maintained Python driver builds the shipped Linux C read probe using
  `cc`. It counts regular-file reads and checks the descriptor offset at
  close for both public archive commands. The FIFO regression still
  exercises chunked input.
- Both public commands staged byte-identical contents at 34,603,008 source
  bytes and consumed exactly that number of bytes. With the 127-byte tail,
  both commands refused after reading 34,603,009 bytes and left 126 unread.
  The oversized cases created no staging destination and removed any
  private review directory.
- Routed each entry point separately through the buffered implementation
  used before the fix. In C and C.utf8 the mutated path consumed 34,603,135
  bytes and left zero unread in the regular-file case. Each probe finished
  all nine cases and exited 1. The fixed path passed in each run. Logs
  named `regular-*.log` preserve each outcome, including the FIFO results.
  The archive and cancellation self-tests passed with umask 077 under
  mode-2770 scratch for both compilers and locales.
- Rebuilt both Haddock bundles using the repaired source pair. The two
  packs matched byte for byte across C and C.utf8. Retained members,
  inherited method targets and normalized gzip/TAR metadata passed
  comparison. Re-extraction checks covered links, anchors, manuals and
  search, and rejected the injected machine path and missing Source page.

## Build and verification

Run the checked-in verifier with its default GHC 9.10.3 and the oldest
supported GHC 9.2.8. The repair directory contains `environment.sh` and
the `stack-replay.sh` and `cabal-replay.sh` invocations. The GHC executables
and matching Stack snapshot DBs are recorded in the repair manifest. Use
Stack 3.11.1/Hpack 0.39.6, Cabal 3.16.1.0, Python 3.12 or newer, Linux
`cc`, cmark-gfm and the repository's checked-in plans and locks.

Both owning verifiers passed on both compilers, including strict seeded
tests and the Stack and Cabal archive consumers. Both source archives
matched the Git file inventory. The standalone API replay, paired Cabal
fixture replay and managed loopback replay used the new archived inputs.
The paired plan records both EDGAR dependencies as the exact local source
tarballs. Earlier default and oldest-dependency Cabal tests and the
independent owning-package replay are
retained evidence for the preceding candidate. The library, archive
reader, fixtures, and dependency plans are identical to that candidate.

## Status

The fresh 24-case paired wire replay still reproduces both known Client
#21 failures. Client and coordinated status remain **HOLD**. Maintainer
integration, hosted CI and candidate checks, upload consent, and
publication remain pending. The issue evidence comments for API #26 and
#27 and candidate pointers for API #7 and Client #4 are drafted and
unposted. Browser access was unavailable and authenticated API calls were
excluded for this run. Both implementation issues remain open.

[API #26](https://github.com/black-belt-badger/sec-edgar-api/issues/26) ·
[API #27](https://github.com/black-belt-badger/sec-edgar-api/issues/27) ·
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
