# Contributing to sec-edgar-client

For the offline guide, see [reader tasks](derived/user/index.md),
[claims and declarations](derived/developer/index.md) and the
[requirements table](design/requirements/requirements.tsv).
The source guide at `design/requirements/README.md` is checkout only.

Discuss substantial changes in the [owning issue](https://github.com/black-belt-badger/sec-edgar-client/issues)
and define an observable acceptance check before implementation. The issue
captures change requirements, the [package boundaries](design/architecture.md)
describe design responsibilities, and the [user manual](manual/README.md)
describes the client behavior exercised by the examples. Keep request
preparation and decoding in `sec-edgar-api`. Exercise public client behavior
through the tutorial examples and Hspec with recorded responses
and injected transport and time. Keep automated tests offline with
respect to the SEC. Preserve [fixture provenance](examples/responses/README.md)
and keep credentials and personal contact information out of fixtures and
logs. Use the [security policy](SECURITY.md) for private reporting.

Humans and assistants follow the [working agreement](.agents/workflow-v1.md),
the [ownership guidance](.agents/HARNESS.md#human-decisions-and-agent-reviews)
and the [Client reviewer brief](.agents/agents/haskell-reviewer.md). See the
[local workflow](.agents/HARNESS.md) for assistant setup and project previews.

## Decisions and handoff

Record the caller, expected outcome, counterexample, scope and stopping point
in the owning issue. Look for existing work and verify the numbered GitHub
Development branch before editing. Keep the checkout path local. Record
accepted decisions and their reasons on the issue and in the reviewed change.
Update current guidance when behavior changes. For example, [#21](https://github.com/black-belt-badger/sec-edgar-client/issues/21)
explains the lost final response and [#23](https://github.com/black-belt-badger/sec-edgar-client/pull/23)
records the fix. [#28](https://github.com/black-belt-badger/sec-edgar-client/pull/28)
records the bounded pacing and cancellation checks.

Review the diff and closing references. Date the handoff and identify the
issue, base, tested head, proposed merge SHA, commands, results, unresolved
acceptance and next owner. For CI, include the workflow, event, SHA and run
attempt. Record package origins and archive digests for downstream claims.
Keep local paths, headers and raw logs private. After an uncertain response,
read back the refs, review and run attempts before retrying.

Stop at the agreed point. If integration is authorized, review the combined
tree for the current base and head. Verify the resulting commit, tree,
parents, reachability and push CI on `main` separately. Keep missing evidence
open even if the issue closed. See the [project preview](.agents/HARNESS.md#preview-project-state)
and [release checks](#track-candidate-and-publication).

## Build prerequisites

Use Linux with Git, GHC 9.10.3 (including Haddock), Stack 3.11.1,
cabal-install 3.16.1.0, GNU gzip, GNU coreutils and zlib development headers
(`zlib1g-dev` on Debian and Ubuntu). Put the matching tools on `PATH`.

The [Stack plan](stack.yaml) and compiler matrix lock
[published sec-edgar-api 0.1.3.1](https://hackage.haskell.org/package/sec-edgar-api-0.1.3.1). Client 0.1.3.1
retains the public range `>= 0.1.3.0 && < 0.2` for complete submissions.
The first run downloads the locked dependencies. Tests, tutorials and consumer checks replay local responses.

## Verify and reproduce CI

From the checkout root, edit `package.yaml` for manifest changes and
regenerate `sec-edgar-client.cabal` with `hpack --force` using Hpack 0.39.6.
Then run the same verifier as CI. The tutorial command also runs on its own.

```sh
runghc ci/Verify.hs
runghc scripts/Tutorials.hs
```

The verifier needs a Linux C compiler (`cc`) for the archive read probe.
The archive reviewer, read controls and filing plan checks use GHC 9.10.3
independently of the matrix compiler. When another GHC leads `PATH`, set `SEC_EDGAR_VERIFY_TOOLS_GHC_BIN` to the directory containing
the GHC 9.10.3 executable.
It builds with warnings as errors, runs the seeded Hspec suite
in the checkout and in both source archives, builds Haddock, and runs an
installed-package [consumer](ci/Consumer.hs) and the offline tutorials from
each archive. The installed tutorial must report failed output on `/dev/full`
and a closed pipe. GNU `timeout` also sends Ctrl-C while a full pipe has no
active reader. The tutorial must stop without waiting for a drain.
The verifier prints the `.stack-work/verification` subdirectory retaining
the archives, Haddocks and consumer binaries. It also runs
`bash ci/check-filing-plan --self-test` against offline plan fixtures.
Both source distributions ship the filing plan checker for the
[downstream replay](manual/downstream.md). The paired Haddock commands
below use the separate Haskell tools plan.
Verify the [actual external project](manual/downstream.md) separately when
claiming an indexed or replacement dependency.
The command `runghc scripts/Verify.hs` remains available for existing
automation and accepts the same optional compiler version.

CI uses Ubuntu 24.04 and verifies the exact PR head and proposed merge on
GHC 9.2.8, 9.4.8, 9.6.7, 9.8.4, 9.10.3, 9.12.4 and 9.12.5. Push and manual jobs
check the triggering revision. To reproduce a job, check out its SHA,
put the matching GHC and Haddock on `PATH`, and run, for example:

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs 9.4.8
```

With no compiler argument the verifier uses GHC 9.10.3 and `stack.yaml`.
The other compilers use the [matrix plans](ci/stack/9.2.8.yaml) with checked-in
locks for the same API revision. Update the plans and regenerate the locks
with Stack when changing the API pin. GHC 9.12.5 uses the locked
[LTS 25.3 plan](ci/stack/9.12.5.yaml), including the snapshot’s QuickCheck
2.17.1.0. To check LTS 25.3, put GHC 9.12.5 on `PATH` and run
`runghc ci/Verify.hs 9.12.5`. The default plan uses LTS 24.67. Record the head and merge
SHAs, compilers, archive digests and verification results in the pull request.

In a Git checkout, the separate pacing job runs `./ci/check-pacing`
on Linux x86-64 with Stack 3.11.1, GHC 9.10.3, Java 21, curl and tar. See
`design/pacing/README.md` for the model bounds, pinned downloads and Hspec
examples. Building and testing the Haskell package needs no model checker.

The transport model uses the same pinned tools and runs separately with
`./ci/check-pacing --transport`. See `design/transport/README.md` in the
Git checkout for its bounded cases, rejected controls and Hspec witnesses.
The transport job checks the exact PR head, proposed merge and main push.

Run `./ci/check-pacing --retrieval` for the separate filing history and
document retrieval model. The checkout guide at `design/retrieval/README.md`
maps cases to the public offline Hspec calls and lists the rejected controls.
The retrieval job checks the exact PR head, proposed merge and main push.

### Check the Python inventory

The GHC 9.10.3 verification job scans the Git index and the exact Cabal
and Stack archives admitted by the source checker. Stage intended changes
before running the inventory, including hidden files. Unstaged edits can
affect the archives but are outside the Git scan.

```sh
runghc ci/Verify.hs --python-guard
```

The tools-only [Stack plan](ci/python-guard/stack.yaml) pins the
[shared Haskell guard](https://github.com/black-belt-badger/haskell-verification-tools/tree/c1c7c9ee3c836aaab9975f8d2d08b8297e173105/python-guard).
The verifier writes `python-guard.jsonl` in the printed evidence directory.
The [reviewed baseline](https://github.com/black-belt-badger/sec-edgar-client/blob/44ff71c740cc56b203f9b93340fbe925e1358ce7/.python-guard.jsonl) expects zero Python entries
in the Git index and both archives. [Client #41](https://github.com/black-belt-badger/sec-edgar-client/issues/41)
records the filing-plan migration.

Local checks use HEAD unless `PYTHON_GUARD_BASE` names a fetched full commit
ID. The PR head and proposed merge both compare with the PR base. Main
pushes compare with the previous tip and manual runs with fetched main.
The initial adoption recognizes only the reviewed pre-guard commit and
requires the matching baseline blob.

## Review a source archive

Use the reviewed checkout on Linux with GHC 9.10.3, Stack 3.11.1,
cabal-install 3.16.1.0, GNU gzip and GNU coreutils on `PATH`, and system zlib
development headers (`zlib1g-dev` on Debian and Ubuntu).

```sh
review_dir="$(mktemp -d)"
cabal sdist --output-directory="$review_dir"
sha256sum "$review_dir/sec-edgar-client-0.1.3.1.tar.gz"
```

Set `archive` to the artifact under review and `expected_sha256` to its
recorded lowercase digest. Set `review_dir` to an existing scratch directory
with room for the archive. From the same checkout, run this rehearsal.

```sh
(
  set -eu
  bash ci/review-archive "$archive" "$expected_sha256" "$review_dir/source"
  cd "$review_dir/source/sec-edgar-client-0.1.3.1"
  stack --system-ghc --no-install-ghc --lock-file error-on-write \
    test --run-tests --rerun-tests --ghc-options="-Wall -Wcompat -Werror" \
    --test-arguments=--seed=9124 --haddock --no-haddock-deps \
    --no-haddock-hyperlink-source
  # The consumer below uses the archive build and its locked dependencies.
  mkdir -p .stack-work/consumer
  installed_db="$(stack --system-ghc --no-install-ghc --lock-file error-on-write path --local-pkg-db)"
  client_unit="$(ghc-pkg --no-user-package-db --package-db="$installed_db" field sec-edgar-client id --simple-output)"
  stack --system-ghc --no-install-ghc --lock-file error-on-write exec -- \
    ghc --make -i -hide-all-packages -Wall -Werror -package base \
    -package-id "$client_unit" -package sec-edgar-api -package bytestring \
    -package http-types -package text -outputdir .stack-work/consumer \
    -o .stack-work/consumer/check-client ci/Consumer.hs
  .stack-work/consumer/check-client examples/responses/company_tickers.json
  runghc scripts/Tutorials.hs
)
```

The verifier checks a private copy against the recorded digest and a fresh
Cabal reference. Both direct validation and private copying read at most 33 MiB
from the source plus one byte to distinguish an exact-limit archive from
a larger input. The [archive tools plan](ci/archive-read/stack.yaml) pins
[`source-archive` at `b1518eeb`](https://github.com/black-belt-badger/haskell-verification-tools/tree/b1518eeb1f51e141ad119fe646b0c6c77e325efa/source-archive).
Its SEC/EDGAR policy validates gzip framing and every member's trailer
through end of input. It checks tar
checksums, both tar end blocks and zero padding, and compares exact paths,
types and regular file bytes. Each archive is limited to 33 MiB compressed,
32 MiB expanded (including TAR padding), 256 TAR headers for files and
directories combined, and 16 MiB per file. Use ordinary octal modes with
owner read permission on files and owner read and search permissions on
directories. Files must have no execute bits, and both kinds must have no
special permission bits. Validation precedes staging, which writes the
checked bytes using the local umask. The installed-package consumer resolves
SBUX and rejects a missing identity. The tutorials replay the bundled responses.

Pass `--self-test` in place of the three archive arguments to run the archive
fixtures. The full verifier also runs these fixtures. They use GNU gzip
to produce gzip inputs and GNU coreutils for the digest check.
The full verifier also runs the shared Haskell `check-archive-reads` tool
against its compiled review command and Cabal archive. The tools-only
`ci/archive-read/stack.yaml` and lock pin the executable and C probe. Both
files ship in the source archive, and Stack resolves the tool from its
public Git revision. For both entry points, the test counts
regular-file reads and checks the source descriptor offset at close.
It checks exact-limit staging and refuses a 127-byte tail after reading
at most one extra byte. It also exercises chunked input through a Linux
FIFO and checks the unread tail after refusal. The Client keeps responsibility
for the recorded digest, fresh Cabal reference and archive fixtures.

The compatibility commands `runghc ci/ReviewArchive.hs` and
`runghc scripts/ReviewArchive.hs` forward the same arguments to
`ci/review-archive`. This launcher builds the locked tools plan separately
from the Client's package plan.

## Package and check Hackage documentation

Rehearse with the published [API 0.1.3.1](https://hackage.haskell.org/package/sec-edgar-api-0.1.3.1)
source archive and the reviewed Client 0.1.3.1 Cabal source archive.
Use the launcher and policy from this checkout for both packages. The policy covers all three public API modules, including
`SEC.Edgar.Submission`, and `SEC.Edgar.Client`. The original
[0.1.0.0 fixture](https://github.com/black-belt-badger/haskell-verification-tools/blob/3343d41ea514df9a37af570ab24595cf23b74a38/checks/haddock/replay.sh)
predates the submission module and requires its historical policy.

Use Linux, Stack 3.11.1, `cmark-gfm`, cabal-install 3.16.1.0,
and GHC 9.10.3 with Haddock. Use the same source tarballs
for the documentation build and the packaging step. In a fresh scratch
directory, unpack both Cabal source archives and set `packages:` in
`cabal.project` to the two unpacked package directories. Build both packages
together so Haddock can resolve the API interfaces from the paired source.

```sh
cabal haddock --offline -j2 --haddock-for-hackage all
```

With Cabal 3.16.1.0, the first pass generates the interfaces in Hackage
layout. Within this disposable project's `dist-newstyle/build`, locate
the API library's `doc/html` directory and the Client private library's
`l/client-internal/doc/html` directory. In those two directories, respectively,
create these relative symlinks so Cabal can find the generated interfaces
on the second pass.

```sh
ln -s sec-edgar-api-0.1.3.1-docs "$api_html/sec-edgar-api"
ln -s sec-edgar-client-0.1.3.1-docs/client-internal "$client_internal_html/sec-edgar-client"
cabal haddock --offline -j2 --haddock-for-hackage --haddock-option=--pretty-html all
```

Set `tool` to the absolute path of `ci/package-docs` in this checkout.
The published Client 0.1.3.0 launcher uses an older policy that omits
`SEC.Edgar.Submission`. Set `source_dir` to the directory containing both
Cabal source tarballs and `output` to a separate, existing output directory.
The launcher uses the tools-only lock under `ci/haddock` and the SEC/EDGAR
policy alongside it. First use can download and build the pinned tool.
After setup, packing and link checking use local files.

Use `pack-checked` to check the policy against the selected public library
before emitting each bundle. Run it from the paired Cabal project. Use the
descriptor unpacked from the same source archive, a digest identifying that
archive, and the target and compiler used for the Haddock build. The example
uses `x86_64-linux`; set `target` to the actual build target. Neither 0.1.3.1
descriptor declares Cabal flags.

```sh
set -eu
target=x86_64-linux
compiler="ghc-$(ghc --numeric-version)"
for locale in C C.utf8; do
  mkdir -p "$output/$locale"
  for package in sec-edgar-api sec-edgar-client; do
    name="$package-0.1.3.1"
    set -- --base-version 4.20.2.0
    if [ "$package" = sec-edgar-client ]; then
      set -- "$@" --private-source "$client_internal_html/$name-docs/client-internal/src/SEC.Edgar.Client.Internal.html"
    fi
    source="$source_dir/$name.tar.gz"
    digest=$(sha256sum "$source")
    LC_ALL="$locale" bash "$tool" pack-checked "$name/$package.cabal" "${digest%% *}" "$target" "$compiler" \
      "$source" "dist-newstyle/$name-docs.tar.gz" "$output/$locale/$name-docs.tar.gz" "$@"
  done
  LC_ALL="$locale" bash "$tool" check \
    "$output/$locale/sec-edgar-api-0.1.3.1-docs.tar.gz" \
    "$output/$locale/sec-edgar-client-0.1.3.1-docs.tar.gz" --regression
done
```

Use an installed UTF-8 locale for the second check. Packaging includes
local files linked from Markdown, `.html` and `.htm` pages, CSS, and SVG.
It follows relative and same-package Hackage documentation links, HTML
`object` data, stylesheet imports, responsive image candidates, and SVG
`href`, `xlink:href`, and CSS references, including `xml-stylesheet` links. It repairs generated links and
discards an unreferenced generated `Paths` page. The offline check re-extracts the pair,
scans exported files for machine paths, and checks local and paired links
and anchors, including Source, Contents and search assets. The bundle supplies its own
module Contents page. External dependency and support links are
outside the offline check. The regression inserts an escaped machine path
and separately removes a required source page to verify both refusals.
It also checks literal and percent-encoded UTF-8 links with the target
present and verifies the broken-link diagnostic after removing the target.
It follows a Markdown link through a `.htm` page to its linked page, a
stylesheet and imported assets. It verifies responsive candidates from
`img`, `source` and CSS `image-set()`, and rejects missing candidates,
missing linked pages, missing stylesheet assets and removed HTML anchors.
Both packages are checked for missing `object` data, missing nested SVG
assets, inline SVG XLink targets, missing SVG element IDs, and missing
targets of same-package Hackage documentation links.
Repeat packaging with the same generated inputs in a second output
directory and compare the tarballs byte for byte before recording hashes.

## Check published README links

Run the offline fixture with the maintainer tool plan.

```sh
bash ci/package-docs check-published-fixtures
```

The released Client 0.1.3.0 README has three broken links across two
Hackage pages. The replay checks those HTTP 404 diagnostics, then checks
a simulated README with three corrected links.
Those links use rendered GitHub guides at the immutable 0.1.3.0
release commit. The fixture supplies both filing-guide anchors.

To check the released page explicitly using anonymous HTTPS, run:

```sh
bash ci/package-docs check-published ci/haddock/published/0.1.3.0-policy.json --live
```

That policy describes the existing published README and is expected to
report the three known failures. The offline replay also checks the
0.1.3.1 README policy against simulated responses. In the archive use
`ci/haddock/published/0.1.3.1-policy.json` for the permanent page. For
a hosted candidate use a separate copy with the candidate entry URL in
`entry`, `entryFinal` and `allowed`. Review destinations before any
authorized live check. Record the two hosted observations separately.

## Track candidate and publication

The [0.1.0.0 publication record (#5)](https://github.com/black-belt-badger/sec-edgar-client/issues/5)
includes the [signed-index walkthrough](https://github.com/black-belt-badger/sec-edgar-client/issues/5#issuecomment-8006982014)
and the release tag. Repeat the [public replay](manual/downstream.md) with
the published fixtures to check both indexed libraries.

For [candidate preparation (#4)](https://github.com/black-belt-badger/sec-edgar-client/issues/4),
record the tested revisions, archive digests, offline tutorials and
[candidate replay](manual/downstream.md#check-candidate-archives). Check the
[current pair](manual/downstream.md#check-the-0131-pair) independently
of the historical checker. Verify that Client 0.1.3.1 selects indexed
API 0.1.3.1, still works at the 0.1.3.0 lower bound and rejects API
0.1.2.0. Replay the recorded complete submission offline, including its
source URL and all nine document blocks. After a
separately approved publication, verify the downloadable digest, documentation,
tag and all filing outcomes with both packages from the index. Uploads,
publication and tags require explicit maintainer approval.
