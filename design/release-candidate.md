# Client 0.1.0.0 paired release preparation

The December 23 local replacements for issues #26 and #27 have a separate
[paired review receipt](review-26-27.md) and [manifest](review-26-27.json).
Those inputs were held for
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21).
The final-status repair landed in [PR #23](https://github.com/black-belt-badger/sec-edgar-client/pull/23). [Arkalos #35](https://github.com/black-belt-badger/arkalos/issues/35) tracks the new paired verification. The original candidate preparation record follows.

[Client #4](https://github.com/black-belt-badger/sec-edgar-client/issues/4),
[API #7](https://github.com/black-belt-badger/sec-edgar-api/issues/7) and
[API #20](https://github.com/black-belt-badger/sec-edgar-api/issues/20)
share the same two-archive downstream replay. The Client candidate uses
`6566e123e1da09029a7bc4c5b75e43cc9c58df64` on `issue-4-release-candidate`. The API candidate uses
`3c4dec435b14e4d15c1a3ed2d964ee5bb1129863` on `issue-7-release-candidate`. Both checkouts are under
`/home/marek/Projects/black-belt-badger/repos`.

The [shared local run](/var/tmp/9rove-marek/edgar-paired-release/run.D3si27/final) retains the
[receipt](/var/tmp/9rove-marek/edgar-paired-release/run.D3si27/final/RECEIPT.md),
[manifest](/var/tmp/9rove-marek/edgar-paired-release/run.D3si27/final/manifest.json),
Cabal source pair, docs bundles, test and review evidence, and resolved
dependency plans. Both checkouts and all four upload artifacts should be
reviewed together. This note sits outside the package inventory. See
[archive-integrity.md](archive-integrity.md) for the recorded tooling inputs.

The checked-in Stack and public Git walkthrough use the integrated public
API `5fb540bb558b923f6df2f5a29f87457e69fd9c70`. The public Git walkthrough
uses the integrated Client `7464fb8366f0f94af82d319667646ec65ef9d1ad`.
The actual paired candidate run uses both local Cabal tarballs and verifies
their origins in Cabal's plan.

After API indexing, rerun with the same Client bytes and API sourced only
from Hackage. Client hosted candidate upload and review require explicit
candidate approval. Publication and the fully indexed consumer belong to
[Client #5](https://github.com/black-belt-badger/sec-edgar-client/issues/5).
