# Client Liquid Haskell verification

The [pilot](https://github.com/black-belt-badger/black-belt-badger/issues/66)
continues with Client 0.1.3.1 after [API #80](https://github.com/black-belt-badger/sec-edgar-api/pull/80).
The isolated maintainer profile uses GHC 9.10.3 and the published API 0.1.3.1
archive pinned by the default LTS 24.67 plan. Its SHA-256 is
`d6a1bf163d3430dd5fe39fbec6607d1d80c35ef74b18656a2bd2be2be541e581`.
The archived descriptor matches indexed revision zero. The public dependency
range still starts at 0.1.3.0. The profile receipts describe actual
non-Haddock plugin runs. The ordinary verifier separately checks both source
archives, the installed public Client, tutorials and negative private import.

## Reproduce from a clean Git checkout

Use Linux x86-64, GHC 9.10.3, cabal-install 3.16.1.0, GNU coreutils, Bash,
Git, jq, zlib development headers and Z3 4.13.3. One way to provision Z3
locally on Debian 13 without installing a system package is

```sh
tools=$(mktemp -d)
curl -fsSL https://deb.debian.org/debian/pool/main/z/z3/z3_4.13.3-1_amd64.deb -o "$tools/z3.deb"
echo "4330fbffdcb23b708fa3008cde5ba00f63fe0a75bd67ac469ce16f2bd4213a1d  $tools/z3.deb" | sha256sum -c - &&
  dpkg-deb -x "$tools/z3.deb" "$tools"
export PATH="$tools/usr/bin:$PATH"
```

From the repository root, populate Cabal's signed index and provision the
profile once. Preparation can fetch packages from Hackage and Git.
Then run the offline check.

```sh
cabal update
ci/check-liquid --prepare
ci/check-liquid
```

The [Liquid project](cabal.project) builds `check-pacing` with `quint-tlc`
from `fea52dc0411eb53ff1543d8d27f0826af2f0e34f`. The runner's Liquid
receipt records plugin activation and the constraint count for `Main`.
For model results and counterexamples, run `./ci/check-pacing`
with the [Stack plan](../pacing/stack.yaml). It uses `quint-tlc` from
`11232715bd78db23b829c31a31bfcd56319689dd`. Both builds report
`0.1.0.0`, but their source trees differ.

The [project](cabal.project) and [freeze](cabal.project.freeze) pin the
checker, boot library, fixpoint and current Client profile. Preparation also
builds the historical filing application against the signed 0.1.0.0 index
snapshot and the two exact Git replacements described in the
[downstream manual](../../manual/downstream.md). These historical contexts
keep their own plans. The filing plan checker verifies origins of the exact
units before either historical context earns a receipt. Preparation can fetch
packages and Git revisions. The check itself uses prepared artifacts and
fixtures. Repeat preparation after changes to inputs.

## Inspect the evidence

Read the evidence path printed by the command. Require successful exit and
the final activation message. A partial directory records a failed attempt.
Retain the directory locally. Commands and plans contain local paths.

* Compare [modules.tsv](modules.tsv) and [contexts](contexts) with the receipt
  inventory. The five current Cabal components use actual plan unit IDs.
  The historical application and consumer use the two verified 0.1.0.0
  plans. The archive consumer enables only the current public library and
  its documented dependencies. A separate generated Hidden.hs import
  belongs to the ordinary verifier as an intentional GHC rejection.
* `tracked`, `shipped` and `built` reconcile the checkout, source
  distribution and current Cabal interfaces. Generated Paths modules and
  the preprocessed test driver appear in the generated hashes. External
  libraries and preprocessors are trusted dependencies.
* `receipts.tsv` gives context, module, source, SHA-256 and the plugin's
  reported constraint count. Inspect the matching command, interface and
  unit IDs. `declarations.tsv` indexes compiler-reported signatures,
  types, constructors and instances. `exports.tsv` records export routes
  through the public and private Client components.
* Require a well-typed zero to fail the false positive refinement at
  `passOnePositive` and one to pass with a constraint. Removing the
  standalone tutorial receipt must be detected even when tests compile
  the same tutorial modules. In `filing-history.diff` check the narrower
  removal of just the executable’s FilingHistory assignment. The test
  assignment and the set of source paths must survive. Quoted and conflicting verdicts are rejected.
* In `lib:client-internal/counterexamples.tsv`, require six rows. Each
  identifies the copied source, mutated line and checked digest. Look under
  `lib:client-internal/counterexamples/` for the plain GHC success and the
  Liquid Haskell type mismatch on that line. The originals and each
  counterexample use separate interface output directories.

## Activation limits

Expect 30 owned sources, 29 in the source distribution, and 43 receipts
across 18 contexts. The historical filing program and consumer each have
two receipts for distinct installed dependency plans.

The profile uses `--fast`, which disables polymorphic type application
inference, and `--no-annotations`, which avoids generated HTML.
The private Client module and ClientSpec disable positivity checking due to
http-client's Request callbacks. The [excluded bindings](exclusions.tsv)
include streaming/retry functions, test and tutorial expressions with
unsupported numeric sorts, archive code and two verification helpers.
Keep the ordinary checks for those behaviors.
Exclusion comments are applied only to the staged copy. Both original and
checked digests are retained. Each receipt records plugin activation in its
context. A zero count gives no constraint evidence. Read the actual
refinements and counterexamples before attributing meaning to a positive count.

[assignments.tsv](assignments.tsv) lists the reviewed ID, owner and
distinguishing input for each behavior. Review those triples against the
decision and declaration before changing them. The preflight compares both
directions with multiplicity. Two existing functions cannot exchange cases
without changing the reviewed assignments.

[behaviors.tsv](behaviors.tsv) maps the 12 Client requirements to owning
declarations, distinguishing cases and offline witnesses. Start from the
[approved Draft 3](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983).
The API still owns operation preparation and decoding. Keep the bounded
pacing model separate from real schedules and the Haskell examples. Caller
duties for identity, aggregate access and provenance remain in Draft 2.
Treat failures, timeouts and unproved bindings as gaps. Review the evidence
and limits before extending the method.

## Transport and pacing evidence

The private Client module checks two production decisions. In
`remainingDelay`, nonnegative elapsed nanoseconds below 125,000,000 yield
the exact shortfall. At or above that threshold the delay is zero. The result
fits in `Word64`. The two counterexamples shorten a needed wait by one
nanosecond and introduce a wait in the already eligible branch. The proof
starts after the existing modular `Word64` clock subtraction. Conversion,
clock reads, scheduling and release of the shared slot are outside the
checked calculation.

In `bodyCoding`, zero coding fields select identity and repeated fields select
unsupported coding. The counterexamples select gzip with no field and accept
repeated fields as identity. The singleton token comparisons and whitespace
and case normalization are exercised by Hspec. Header extraction, HTTP
framing, zlib, exception propagation and response cleanup are effect and
library boundaries.

Replay the `newClient`, `execute failures`, `wire bodies` and `shared pacing`
groups using a built `spec` with `--seed=9124`. Recorded transport checks the
prepared HTTPS GET and its identifying header. Scripted connections exercise
interim and final status, redirects, stale connection failure, successful
body validation and typed errors without opening an SEC connection. In
particular, a truncated gzip member produces `TransportError` and valid gzip
enclosing malformed JSON produces `ResponseError (InvalidJson …)`. The fake
clock checks the remaining interval, exact eligibility, wraparound and
progress after cancellation. Body-read and gzip-trailer cancellation check
propagation and response closure.

The [pacing model](../../design/pacing/README.md) treats notification as
atomic. Haskell's slot commits when the start callback publishes the
timestamp. Cancellation during an interruptible timestamp read can occur
before publication, even after an injected transport has entered. The
production adapter invokes the callback before opening the response. The
model and deterministic examples cover representative cancellation schedules.

## Filing history and document retrieval evidence

The [Pass 3 retrieval model](../../design/retrieval/README.md) checks
bounded orchestration and maps its case IDs to the offline Hspec replays.
The refinement and replay evidence below apply to the Haskell implementation.

The successful path in `filingHistory` reverses its accumulated batches and
folds them with `appendFilingBatch`. Liquid Haskell checks that each append
returns exactly the sum of its two input lengths. `history-drop-later` discards
the later rows in the empty-batch case. `history-drop-row` discards the current
row in the recursive case. Both changes compile with GHC and fail the
refinement at the changed expression. The refinement covers each pure append.
The fold, ordering, batch selection, effects and failure paths are exercised
by offline replay.

With the checkout as the working directory and data directory, replay a built
`spec` with `--seed=9124 --match filingHistory` and
`--seed=9124 --match 'reading primary documents'`. The history group checks
one-request recent results, the empty file list, the advertised
`017 → 001 → 017` sequence, overlapping rows, root and named file errors,
failure after a successful prefix, and cancellation before the next request.
The primary group checks that an absent URL makes zero GETs, an empty success
at a known URL returns `Just` empty bytes after one GET, and a 404 returns its
status without a fallback.

The complete-submission cases check the index and payload request order and
pacing, the original filing, the index-advertised URL and equality with the
decoded payload bytes supplied to the injected transport. The local fixture
variant advertises a flat path and uses a filing with a named primary. The
failure cases check that an invalid index stops before payload retrieval and
that payload errors and cancellation propagate. API validation remains a
dependency boundary. The existing scripted wire tests cover content decoding
and response cleanup.
