# Client requirements for 0.1.3.0

To predict how many requests a call can make, start with the
[requirements](requirements.tsv). CLIENT-02 and CLIENT-11 share the
scheduler. CLIENT-08 and CLIENT-09 describe success and failure of one
traversal. An empty list costs one request. A missing list fails at the
root. The user's aggregate duty is USE-01.

All library owners are in
[SEC.Edgar.Client.Internal](../../internal/SEC/Edgar/Client/Internal.hs)
in `lib:client-internal`. [SEC.Edgar.Client](../../src/SEC/Edgar/Client.hs)
in `lib` provides the public routes. API references apply to the pinned
indexed sec-edgar-api 0.1.3.0. Use its preparation and interpretation
rules when reading [failure results](../../manual/failures.md).
The Client owns execution. USE rows apply the shared caller duties
of Draft 2 §3 to these calls. Draft2 in CLIENT-11 identifies a library
decision without an external cancellation rule.

## Authority and scope

[Marek's 30 December 2026 decision](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983)
adopts [Draft 2 §§1, 3, 5–6](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8201869646)
as amended by [Draft 3](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237205121)
for the 0.1.3.0 pilot. UTF-8 SHA-256 without a trailing newline

* Draft 2 (29 December) `8a73e4b12bac3f8d2e6f7ee70b087c5d8d439eceb76ddc0f8640b27ac2ee29c4`
* Draft 3 (30 December) `b35fc1fd4c9f264e88c6249e4f6a57dbaf32beb6fb01b7401a4b46400f7edc15`

API-02 and API-09 supersede their r1 wording at r2. API-15–19 and
CLIENT-12 start at r1. Other library IDs retain r1. USE-01–03 retain
their Draft 2 IDs and wording scope without adding a revision suffix.
Only the maintainer can change meaning. Keep prior decisions when adding
evidence or renaming a declaration. Reopen affected claims on conflicting
observations, changed inputs or revised guidance.

The source keys give context retrieved on 29 December 2026. Exact validation,
ordering, errors and request policy are library decisions.

* [EDGAR APIs](https://www.sec.gov/search-filings/edgar-application-programming-interfaces)
  covers Submissions, updates and bulk data (A1), Company Concept and
  Company Facts (A2) and Frames (A3).
* [Accessing EDGAR Data](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data)
  covers CIK and ticker associations (B1), archive paths, history and
  corrections (B2) and fair access and identification (B3).
* [Developer Resources, Fair Access](https://www.sec.gov/about/developer-resources)
  (C) and the [Internet Security Policy](https://www.sec.gov/privacy.htm)
  (D) described ten requests per second per user across machines on that
  date. Check current policy before use.
* P covers [HTTP §§8.4, 10.1.5, 15.2–3](https://www.rfc-editor.org/rfc/rfc9110.html),
  [429 §4](https://www.rfc-editor.org/rfc/rfc6585.html#section-4),
  [gzip §2.2](https://www.rfc-editor.org/rfc/rfc1952.html#section-2.2)
  and [JSON §§4–6](https://www.rfc-editor.org/rfc/rfc8259.html#section-4).
* Study refers to the five-issuer observations in Draft 2 §4 and the
  Draft 3 limits. Sample counts do not estimate archive-wide behavior.

## Distinguishing checks

* [Shared pacing](../pacing/README.md) has four callers on one client,
  five clock ticks, atomic notification and no fairness assumption.
  [ClientSpec](../../test/ClientSpec.hs) supplies runtime keys under
  `shared pacing`. `both-hosts` holds one response open while starts
  occur at 0, 125 and 250 ms. `wrap` checks the remaining delay across
  Word64 wrap. `recovery` cancels a waiting and then an in-flight call.
  `two-clients` alternates two separate clients on one virtual clock.
  Each records 0 and 125 ms. Together they record 0, 0, 125, 125 ms.
  Counts can therefore exceed the user's aggregate ceiling even if each
  gate works perfectly. Only the single-client schedule is modeled.
* [Transport](../transport/README.md) maps T00–T18 to construction,
  headers, final status, coding, errors, cancellation and release.
  The scripted wire tests distinguish truncation from a valid gzip
  member containing bad JSON. Interim status handling, byte framing,
  trailer reads and closure still need runtime evidence.
* [Retrieval](../retrieval/README.md) maps R00–R22 to public calls.
  R03 appends 017, 001, 017 after the root, retaining overlaps. R08
  fails on 002 after 001. R09 escapes during 001 without starting 002.
  Compare R10 (absent), R11 (empty bytes) and R13 (404) with R15
  (two paced GETs for the blank-name filing). The packaged 1996 example
  uses replacement payloads. Nine documents come from a separate parse.
  The individual size observation remains open under API-19.

## Example responsibilities

The same ten modules in `examples/` belong to the tutorial executable
and the tests. Losing either membership removes a build obligation.
In [support.tsv](support.tsv), Applies lists the decisions used by a
component. The Check column identifies its local obligation. A lesson can
illustrate one branch of a decision without exercising the others.

| Participants | Scope |
| --- | --- |
| LiveSetup, RecordedSession | LiveSetup illustrates configuration. RecordedSession checks one identity header and the expected requests, requires redirects to be disabled and records virtual starts under CLIENT-01–03 and USE-01. |
| Failures, TickerLookup | Application diagnostics and ticker resolution via CLIENT-06 and API-04. |
| FilingHistory, LatestAnnual, ReadFiling | CLIENT-07–10 with local filtering and first-match choices under USE-02 and USE-03. |
| CompanyConcept, CompanyFacts, Frames | CLIENT-03/06 with API-10–14. The application owns selection and the CIK and accession join. |

The [installed consumer](../../ci/Consumer.hs) checks only the blank
identity branch of CLIENT-01. It separately interprets a local ticker
response and resolves SBUX through the API. It sends no GET.

The [tutorial](../../app/edgar-tutorials/Main.hs) replays prepared calls,
history and primary reads. Its scripted transport returns statuses and
bytes directly. A 429 illustrates ResponseError under CLIENT-06.
[ClientSpec](../../test/ClientSpec.hs) exercises wire handling, gzip and
cancellation. [ReadFilingSpec](../../test/ReadFilingSpec.hs) exercises
explicit complete retrieval under CLIENT-12. Neither the installed
consumer nor the tutorial calls `readCompleteSubmission`.

## Reading and maintaining these records

[requirements.tsv](requirements.tsv) owns each EARS clause once across
the participating functions. Read Trigger and Response together. Unwanted
gives a distinguishing failure. Witness gives the model group followed
by selected case keys. Follow the ID to the full input, expected effect,
forbidden effect and check in [behaviors.tsv](../../ci/liquid/behaviors.tsv).
Compare the owner and event against [assignments.tsv](../../ci/liquid/assignments.tsv).
Keep independent expectations separate from the implementation.

[bindings.tsv](bindings.tsv) groups spellings by public route and defining
module. Slash-separated numbers share the first prefix and refer to the
revisions in the requirements table. These groups describe participants.
The Owner column identifies the responsible decision point. Instances follow
their type. A shared spelling covers both type and constructor where defined.
Only constructors exported by the Haskell module are public.
`private` marks implementation support.

[support.tsv](support.tsv) gives local obligations for the build and tools.
Each declaration outside the library inherits its module's role in **each**
[invocation](../../ci/liquid/contexts), including repeated builds of the
same source. Join [modules.tsv](../../ci/liquid/modules.tsv) on the context
and module for the exact path. Resolve LOCAL checks in the behavior table.
Compare the inventory with the GHC declaration and export reports, actual
plans, tracked files and both distributions as described in the
[profile guide](../../ci/liquid/README.md). Hpack owns the root Cabal file.
Cabal's Paths and PackageInfo modules and the discovered test driver belong
to the generating component. They carry no independent public promises.
Third-party tools remain external. Fixtures and expected results belong to
their consuming test or example. A script's forwarding obligation gives no
assurance about a remote service.

Use the [contributor commands](../../CONTRIBUTING.md) to check changed
inputs. Keep a separate diagnostic for each missing ID, stale revision,
swapped owner, missing context or skipped witness, then replay an unaffected
case. Preserve [exclusions](../../ci/liquid/exclusions.tsv) beside the
results. A zero-constraint receipt shows activation only. Check local
tool obligations against the recorded runs before inferring coverage.

## Evidence on 1 January 2027

Local [Client #79](https://github.com/black-belt-badger/sec-edgar-client/issues/79)
reconciliation at `a02cabdb4a0d7b9d6dfea4362eed8e989b112d6f` uses the full
run on `3d6b43b3f2b399859b4470250eef6e038c3b5654`. Guide and project
comment corrections left dependency selections unchanged. Fresh preparation
gave GHC 9.10.3 profile plan SHA-256
`85cd64d14bd813ba9a50be5200d10ae61e5c564a4f72f626c5c9dd1f0803c960`.
The default remains LTS 24.67. See the profile guide for distinct Liquid
and Stack tooling.

* The separate archive-launcher added in
  `c841eb3f8af8412de78c480e3acad34acb11afc1` explains the move from 17
  to 18 contexts. The 43 receipts include 38 zero-constraint activations.
  No context is added here. The false refinement and six implementation
  faults failed. Liquid covers the remaining delay, field count and batch
  length decisions. Order, cleanup and cancellation still need runtime
  checks. Twelve exclusions remain, including the manager, decompressor
  and clock loop. Positivity is disabled for Internal and ClientSpec.
* All 160 examples passed in the checkout and in each source distribution.
  The installed consumers passed. Only the model runner's Haskell source
  stays outside the root archives. The historical 0.1.0.0 application and
  consumer each have separate indexed and replacement profile contexts.
  Keep them separate from verification of current consumers.
* Pacing reached 154,464 distinct states and exhausted the queue. Transport
  and retrieval checked all 19 and 23 named cases. The three historical
  README failures and corrected fixture remain offline observations.
  No hosted availability, live traffic or release outcome is claimed.
