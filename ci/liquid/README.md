# Pass 1 · Liquid Haskell activation

The [pilot](https://github.com/black-belt-badger/black-belt-badger/issues/66)
continues with Client 0.1.3.0 after [API #80](https://github.com/black-belt-badger/sec-edgar-api/pull/80).
The isolated maintainer profile uses GHC 9.10.3 and the published API 0.1.3.0
archive pinned by the default LTS 24.67 plan. Its receipts describe actual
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
profile once. This can access Hackage and the pinned Quint tooling
revision used for Client pacing (identical quint-tlc tree). Then run the offline check.

```sh
cabal update
ci/check-liquid --prepare
ci/check-liquid
```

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
  the same tutorial modules. Quoted and conflicting verdicts are rejected.

## Activation limits

Expect 29 owned sources, 28 in the source distribution, and 43 receipts
across 17 contexts. The historical filing program and consumer each have
two receipts for distinct installed dependency plans.

The profile uses `--fast`, which disables polymorphic type application
inference, and `--no-annotations`, which avoids generated HTML.
The private Client module and ClientSpec disable positivity checking due to
http-client's Request callbacks. The [excluded bindings](exclusions.tsv)
include streaming/retry functions, test and tutorial expressions with
unsupported numeric sorts, archive code and two verification helpers.
Keep the ordinary checks for those behaviors.
Exclusion comments are applied only to the staged copy. Both original and
checked digests are retained. The receipt is for plugin activation in its
recorded context. A zero count gives no constraint evidence, and a positive
count does not prove a public requirement.

[behaviors.tsv](behaviors.tsv) maps the 12 Client requirements to owning
declarations, distinguishing cases and offline witnesses. Start from the
[approved Draft 3](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983).
The API still owns operation preparation and decoding. Keep the bounded
pacing model separate from real schedules and the Haskell examples. Caller
duties for identity, aggregate access and provenance remain in Draft 2.
Treat failures, timeouts and unproved bindings as gaps. Review the evidence
and limits before extending the method.
