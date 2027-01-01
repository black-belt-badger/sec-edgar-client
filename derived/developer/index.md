# Review sec-edgar-client-0.1.3.1

[Reader tasks](../user/index.md) · [Replay and boundaries](../diagrams/replay.md) · [Build dependencies](../diagrams/build.md)

[Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

At the earlier review, the checkout and both archives passed 160 examples each. Both installed consumers checked SBUX and invalid identity. The historical README replay retains three failing destinations and their corrected example. The 0.1.3.1 build uses published API 0.1.3.1. The public lower bound remains 0.1.3.0.

The scripted tutorial bypasses wire handling. Neither it nor the installed consumer retrieves complete submissions. The runtime specs cover those branches. Per-client timing cannot ensure aggregate compliance.

The [manifest](../manifest.json) records input and output digests. Check the [requirements](../../design/requirements/requirements.tsv) against the original decisions before revising them.

## Decisions

[CLIENT-01.r1](CLIENT-01.r1.md) · [CLIENT-02.r1](CLIENT-02.r1.md) · [CLIENT-03.r1](CLIENT-03.r1.md) · [CLIENT-04.r1](CLIENT-04.r1.md) · [CLIENT-05.r1](CLIENT-05.r1.md) · [CLIENT-06.r1](CLIENT-06.r1.md) · [CLIENT-07.r1](CLIENT-07.r1.md) · [CLIENT-08.r1](CLIENT-08.r1.md) · [CLIENT-09.r1](CLIENT-09.r1.md) · [CLIENT-10.r1](CLIENT-10.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) · [CLIENT-12.r1](CLIENT-12.r1.md) · [USE-01](USE-01.md) · [USE-02](USE-02.md) · [USE-03](USE-03.md)

## Public declarations

Each route names the module that exposes the declaration. The next column names its definition. Haddock links are online only. Test these destinations against this build before publication.

Route | Definition | Decisions | Haddock
--- | --- | --- | ---
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.completeBytes` | [CLIENT-12.r1](CLIENT-12.r1.md) | [v:completeBytes](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:completeBytes)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.completeFiling` | [CLIENT-12.r1](CLIENT-12.r1.md) | [v:completeFiling](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:completeFiling)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.completeUrl` | [CLIENT-12.r1](CLIENT-12.r1.md) | [v:completeUrl](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:completeUrl)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.execute` | [CLIENT-03.r1](CLIENT-03.r1.md) · [CLIENT-04.r1](CLIENT-04.r1.md) · [CLIENT-05.r1](CLIENT-05.r1.md) · [CLIENT-06.r1](CLIENT-06.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [v:execute](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:execute)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.filingHistory` | [CLIENT-08.r1](CLIENT-08.r1.md) · [CLIENT-09.r1](CLIENT-09.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [v:filingHistory](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:filingHistory)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.newClient` | [CLIENT-01.r1](CLIENT-01.r1.md) · [CLIENT-02.r1](CLIENT-02.r1.md) | [v:newClient](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:newClient)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.readCompleteSubmission` | [CLIENT-12.r1](CLIENT-12.r1.md) | [v:readCompleteSubmission](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:readCompleteSubmission)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.readPrimaryDocument` | [CLIENT-10.r1](CLIENT-10.r1.md) | [v:readPrimaryDocument](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:readPrimaryDocument)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.recentFilings` | [CLIENT-07.r1](CLIENT-07.r1.md) | [v:recentFilings](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:recentFilings)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.Client` | [CLIENT-01.r1](CLIENT-01.r1.md) · [CLIENT-02.r1](CLIENT-02.r1.md) | [t:Client](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#t:Client)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.ClientError` | [CLIENT-03.r1](CLIENT-03.r1.md) · [CLIENT-04.r1](CLIENT-04.r1.md) · [CLIENT-05.r1](CLIENT-05.r1.md) · [CLIENT-06.r1](CLIENT-06.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [t:ClientError](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#t:ClientError)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.InvalidIdentity` | [CLIENT-01.r1](CLIENT-01.r1.md) · [CLIENT-02.r1](CLIENT-02.r1.md) | [v:InvalidIdentity](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:InvalidIdentity)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.ResponseError` | [CLIENT-03.r1](CLIENT-03.r1.md) · [CLIENT-04.r1](CLIENT-04.r1.md) · [CLIENT-05.r1](CLIENT-05.r1.md) · [CLIENT-06.r1](CLIENT-06.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [v:ResponseError](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:ResponseError)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.TransportError` | [CLIENT-03.r1](CLIENT-03.r1.md) · [CLIENT-04.r1](CLIENT-04.r1.md) · [CLIENT-05.r1](CLIENT-05.r1.md) · [CLIENT-06.r1](CLIENT-06.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [v:TransportError](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:TransportError)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.CompleteSubmission` | [CLIENT-12.r1](CLIENT-12.r1.md) | [t:CompleteSubmission](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#t:CompleteSubmission)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.HistoryError` | [CLIENT-08.r1](CLIENT-08.r1.md) · [CLIENT-09.r1](CLIENT-09.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [t:HistoryError](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#t:HistoryError)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.HistoricalFileError` | [CLIENT-08.r1](CLIENT-08.r1.md) · [CLIENT-09.r1](CLIENT-09.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [v:HistoricalFileError](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:HistoricalFileError)
`SEC.Edgar.Client` | `SEC.Edgar.Client.Internal.SubmissionsIndexError` | [CLIENT-08.r1](CLIENT-08.r1.md) · [CLIENT-09.r1](CLIENT-09.r1.md) · [CLIENT-11.r1](CLIENT-11.r1.md) | [v:SubmissionsIndexError](https://hackage-content.haskell.org/package/sec-edgar-client-0.1.3.1/docs/SEC-Edgar-Client.html#v:SubmissionsIndexError)

## Reviewed inputs

EARS checkpoint `126cfa27dc3a27b0d2ce706be49fad7c6a28855c`. Earlier offline run `3d6b43b3f2b399859b4470250eef6e038c3b5654` on 2027-01-01. Earlier profile plan SHA-256 `85cd64d14bd813ba9a50be5200d10ae61e5c564a4f72f626c5c9dd1f0803c960`. GHC 9.10.3, LTS 24.67, Stack 3.11.1, cabal-install 3.16.1.0, Hpack 0.39.6, Liquid Haskell 0.9.10.1.2, Z3 4.13.3, Java 21 and Quint 0.35.1.

The [build diagram](../diagrams/build.md) uses the `sec-edgar-client-0.1.3.1` profile plan `0a40a0e9683d47c1fc4abda3d49956db2a26514006bb41194e5cf75c88387781`.

These observations describe the stated inputs. Changed archives, new documentation and hosted access need separate checks. A zero constraint count shows activation only.

**transport** · `design/transport/README.md` · T00–T18 cover finite transport choices. Wire framing and gzip require runtime tests.

**retrieval** · `design/retrieval/README.md` · R00–R22 exercise scripted history and document routes. No live access.

**pacing** · `design/pacing/README.md` · The finite model has four callers and five ticks on one client. The two-client comparison runs in Hspec.

## Check the evidence in a checkout

Read `design/requirements/README.md` for source keys and `ci/liquid/README.md` for proof assumptions. Prepare locked tools separately. Pass the clean revision as `EXPECTED_SHA` before replay.

```sh
ci/check-liquid --prepare
./ci/check-pacing
./ci/check-pacing --transport
./ci/check-pacing --retrieval
ci/check-liquid
runghc ci/Verify.hs
bash ci/package-docs check-published-fixtures
```

## Declarations and contexts

Constraint counts below belong to the earlier offline run at `3d6b43b3f2b399859b4470250eef6e038c3b5654`.

The checkout records `design/evidence/declarations.tsv` and `design/evidence/cases.tsv` list 301 declaration records and 46 group and case pairs. The branch ledger has 32 events. Check module membership separately in each invocation.

Invocation | Module | Source | In archive | Constraints
--- | --- | --- | --- | ---
`lib:client-internal` | `SEC.Edgar.Client.Internal` | `internal/SEC/Edgar/Client/Internal.hs` | shipped | 5276
`lib` | `SEC.Edgar.Client` | `src/SEC/Edgar/Client.hs` | shipped | 0
`exe:edgar-tutorials` | `CompanyConcept` | `examples/CompanyConcept.hs` | shipped | 0
`exe:edgar-tutorials` | `CompanyFacts` | `examples/CompanyFacts.hs` | shipped | 0
`exe:edgar-tutorials` | `Failures` | `examples/Failures.hs` | shipped | 0
`exe:edgar-tutorials` | `LiveSetup` | `examples/LiveSetup.hs` | shipped | 0
`exe:edgar-tutorials` | `Frames` | `examples/Frames.hs` | shipped | 0
`exe:edgar-tutorials` | `LatestAnnual` | `examples/LatestAnnual.hs` | shipped | 0
`exe:edgar-tutorials` | `ReadFiling` | `examples/ReadFiling.hs` | shipped | 0
`exe:edgar-tutorials` | `RecordedSession` | `examples/RecordedSession.hs` | shipped | 0
`exe:edgar-tutorials` | `FilingHistory` | `examples/FilingHistory.hs` | shipped | 0
`exe:edgar-tutorials` | `TickerLookup` | `examples/TickerLookup.hs` | shipped | 0
`exe:edgar-tutorials` | `Main` | `app/edgar-tutorials/Main.hs` | shipped | 0
`test:spec` | `CompanyConcept` | `examples/CompanyConcept.hs` | shipped | 0
`test:spec` | `CompanyFacts` | `examples/CompanyFacts.hs` | shipped | 0
`test:spec` | `Failures` | `examples/Failures.hs` | shipped | 0
`test:spec` | `LiveSetup` | `examples/LiveSetup.hs` | shipped | 0
`test:spec` | `Frames` | `examples/Frames.hs` | shipped | 0
`test:spec` | `LatestAnnual` | `examples/LatestAnnual.hs` | shipped | 0
`test:spec` | `ReadFiling` | `examples/ReadFiling.hs` | shipped | 0
`test:spec` | `RecordedSession` | `examples/RecordedSession.hs` | shipped | 0
`test:spec` | `FilingHistory` | `examples/FilingHistory.hs` | shipped | 0
`test:spec` | `TickerLookup` | `examples/TickerLookup.hs` | shipped | 0
`test:spec` | `ClientSpec` | `test/ClientSpec.hs` | shipped | 0
`test:spec` | `FilingHistorySpec` | `test/FilingHistorySpec.hs` | shipped | 0
`test:spec` | `ReadFilingSpec` | `test/ReadFilingSpec.hs` | shipped | 0
`test:spec` | `TutorialSpec` | `test/TutorialSpec.hs` | shipped | 0
`test:spec` | `Main` | `test/Spec.hs` | shipped | 0
`exe:check-pacing` | `Main` | `ci/pacing/app/Main.hs` | checkout | 9486
`archive-consumer` | `Main` | `ci/Consumer.hs` | shipped | 0
`archive` | `SourceArchiveFixtures` | `ci/SourceArchiveFixtures.hs` | shipped | 197
`archive` | `Main` | `ci/ArchiveReview.hs` | shipped | 2
`archive-launcher` | `Main` | `ci/ReviewArchive.hs` | shipped | 0
`verify` | `Main` | `ci/Verify.hs` | shipped | 0
`guard` | `Main` | `ci/PythonGuard.hs` | shipped | 0
`filing-plan` | `Main` | `ci/CheckFilingPlan.hs` | shipped | 26211
`forward-review` | `Main` | `scripts/ReviewArchive.hs` | shipped | 0
`forward-verify` | `Main` | `scripts/Verify.hs` | shipped | 0
`tutorial-wrapper` | `Main` | `scripts/Tutorials.hs` | shipped | 0
`historical-indexed` | `Main` | `examples/downstream/Main.hs` | shipped | 0
`historical-indexed-consumer` | `Main` | `ci/Consumer.hs` | shipped | 0
`historical-git` | `Main` | `examples/downstream/Main.hs` | shipped | 0
`historical-git-consumer` | `Main` | `ci/Consumer.hs` | shipped | 0

## Excluded from proof

`archive` · `SourceArchiveFixtures` · `archiveFixturesWith` · `Word8 sort error in generated fixture constraints`

`archive` · `SourceArchiveFixtures` · `appendEmptyMembers` · `Word8 sort error in gzip fixture construction`

`lib:client-internal` · `SEC.Edgar.Client.Internal` · `newClientManager` · `Status-read recursion and guarded byte indexing unproved`

`lib:client-internal` · `SEC.Edgar.Client.Internal` · `readResponseBody` · `Streaming decompressor recursion unproved`

`lib:client-internal` · `SEC.Edgar.Client.Internal` · `waitForSlot` · `Clock-dependent retry termination unproved`

`verify` · `Main` · `verifyTutorial` · `Nonblocking pipe fill termination unproved`

`filing-plan` · `Main` · `pin` · `Fixture assertion uses error on an invalid digest`

`exe:edgar-tutorials` · `Main` · `tutorial` · `Word64 timing display division has unsupported numeric sort`

`test:spec` · `ClientSpec` · `spec` · `Word64 cancellation-delay division has unsupported numeric sort`

`test:spec` · `ClientSpec` · `wireBodySpec` · `Word8 fixture members have unsupported numeric sort`

`test:spec` · `ClientSpec` · `gzipObject` · `Word8 fixture literal has unsupported numeric sort`

`test:spec` · `TutorialSpec` · `spec` · `Scientific fixture comparisons have unsupported numeric sort`

## Tools and examples

`lib` · CLIENT-01–12. The facade shall re-export the listed types, operations, errors and accessors only. Counterexample · Expose clock injection or lose completeBytes. Check · `LOCAL.installed`

`lib:client-internal` · CLIENT-01–12. The implementation shall keep transport and clock injection private to the package. Counterexample · Allow an installed consumer to import Internal. Check · `LOCAL.verify`

`exe:edgar-tutorials` · CLIENT-01–03 CLIENT-06–10 USE-01–03. The runner shall exercise public operations with scripted inputs and report output failures. Counterexample · Omit FilingHistory or succeed on a broken pipe. Check · `LOCAL.tutorial`

`test:spec` · CLIENT-01–12 USE-01–03. The driver shall test tutorial functions alongside wire, pacing, history and retrieval cases. Counterexample · Skip the failed second file or omit the two-client example. Check · `LOCAL.verify`

`exe:check-pacing` · CLIENT-01–12. The runner shall check the expected states, traces and faulty transitions. Counterexample · Accept an unrelated model error. Check · `LOCAL.model`

`archive-consumer` · CLIENT-01. The consumer shall resolve SBUX and reject a blank identity through public imports. Counterexample · Depend on the private sublibrary. Check · `LOCAL.installed`

`archive` · Source distribution. The reviewer shall verify the digest, bounded reads, entries and contents before staging. Counterexample · Accept a bad trailer or read beyond the budget. Check · `LOCAL.archive`

`archive-launcher` · Source distribution. The compatibility launcher shall forward the arguments and exit status. Counterexample · Swallow a refusal. Check · `LOCAL.wrappers`

`verify` · Build. The verifier shall build and test the checkout and both archives, run installed consumers and tutorials and check isolation and output failure. Counterexample · Ignore missing evidence from one archive. Check · `LOCAL.verify`

`guard` · Build. The guard shall require an empty Python inventory in each. Counterexample · Omit the Stack archive. Check · `LOCAL.guard`

`filing-plan` · Dependency origins. The checker shall distinguish indexed and replaced library inputs and refuse incorrect origins. Counterexample · Accept the same version from a different source. Check · `LOCAL.plan`

`forward-review` · Source distribution. The wrapper shall delegate to the archive reviewer. Counterexample · Change its result. Check · `LOCAL.wrappers`

`forward-verify` · Build. The wrapper shall preserve the compiler argument and result. Counterexample · Select another plan. Check · `LOCAL.wrappers`

`tutorial-wrapper` · Examples. The wrapper shall run the packaged lessons and preserve failure. Counterexample · Report success after broken output. Check · `LOCAL.wrappers`

`historical-indexed` · 0.1.0.0. The application shall build against the indexed pair. Counterexample · Infer current retrieval behavior from this build. Check · `LOCAL.history`

`historical-indexed-consumer` · 0.1.0.0. The check shall retain an independent indexed consumer context. Counterexample · Count a replacement build instead. Check · `LOCAL.history`

`historical-git` · 0.1.0.0. The application shall use the pinned Git sources. Counterexample · Accept version equality alone. Check · `LOCAL.history`

`historical-git-consumer` · 0.1.0.0. The check shall retain the replacement consumer context. Counterexample · Count an indexed build instead. Check · `LOCAL.history`

`ci/check-liquid` · Proof. The driver shall require the planned contexts and reject an omitted tutorial membership or a false refinement. Counterexample · Count the test assignment alone. Check · `LOCAL.activation`

`ci/check-pacing` · Models. The launcher shall use the locked Stack runner for the selected group. Counterexample · Confuse plugin activation with model execution. Check · `LOCAL.model`

`ci/check-filing-plan` · Dependency origins. The launcher shall run the origin checker with its pinned dependencies. Counterexample · Skip the source checks. Check · `LOCAL.plan`

`ci/review-archive` · Source distribution. The launcher shall use the separate archive plan. Counterexample · Stage an unchecked archive. Check · `LOCAL.archive`

`ci/package-docs` · Documentation. The checker shall report the three broken destinations and admit the corrected neighbor. Counterexample · Claim hosted success from an offline fixture. Check · `LOCAL.published`

`ci/haddock/published/replay.sh` · Documentation. The replay shall require the intended 404 diagnostics. Counterexample · Accept a generic failure. Check · `LOCAL.published`

`.github/workflows/ci.yml` · Build. The workflow shall run compiler, pacing, transport and retrieval checks against their assigned revisions. Counterexample · Use a passing job from a different revision. Check · `CONTRIBUTING.md`

## Generator

Documentation maintainers own `scripts/derive.mjs` and `scripts/check-views.mjs`. Both are checkout-only Node programs outside Liquid Haskell. Run the latter to test offline generation, inventory drift, links and refusals. With local history through the EARS checkpoint, add `--git` to test the committed and staged outputs in a disposable copy.

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
