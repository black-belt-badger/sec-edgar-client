# How many requests will this call make?

Start with a recorded session. The examples inject time and transport. For ticker lookup, annual filings, Company Concept, Company Facts, Frames, errors and live configuration, see the [tutorial index](../../manual/README.md). Live access is optional and outside these checks.

## [Find an older accession in file 002](history.md)

What can I return if the final file fails after two successful reads?

## [Choose a primary document or the complete submission](documents.md)

Can I retrieve the complete filing when its primary filename is blank?

## [Share a client across two callers](pacing.md)

Do two clients share a single limit?

## Before replay

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

[Offline sequence](../diagrams/replay.md) · [Declarations and evidence](../developer/index.md)

## Find a decision

[CLIENT-01.r1](../developer/CLIENT-01.r1.md) · `newClient` · When a caller supplies a User-Agent

[CLIENT-02.r1](../developer/CLIENT-02.r1.md) · `paced` · When requests share one Client across operations or hosts

[CLIENT-03.r1](../developer/CLIENT-03.r1.md) · `executeRequest` · When executing one prepared GET

[CLIENT-04.r1](../developer/CLIENT-04.r1.md) · `sendHttp` · When a response includes supported interim statuses

[CLIENT-05.r1](../developer/CLIENT-05.r1.md) · `readResponseBody` · When processing a successful HTTP body

[CLIENT-06.r1](../developer/CLIENT-06.r1.md) · `executeRequest` · When a request fails or is cancelled

[CLIENT-07.r1](../developer/CLIENT-07.r1.md) · `recentFilings` · When asked for recent filings

[CLIENT-08.r1](../developer/CLIENT-08.r1.md) · `filingHistory` · When an issuer advertises N historical descriptors and the traversal succeeds

[CLIENT-09.r1](../developer/CLIENT-09.r1.md) · `filingHistory` · If a traversal fails

[CLIENT-10.r1](../developer/CLIENT-10.r1.md) · `readPrimaryDocument` · When asked to read the primary document

[CLIENT-11.r1](../developer/CLIENT-11.r1.md) · `paced` · When a caller is cancelled during pacing or transport

[CLIENT-12.r1](../developer/CLIENT-12.r1.md) · `readCompleteSubmission` · When explicitly asked for a complete submission, with or without a primary name

[USE-01](../developer/USE-01.md) · `Caller` · When configuring clients across processes or machines

[USE-02](../developer/USE-02.md) · `Caller` · When selecting from returned batches

[USE-03](../developer/USE-03.md) · `Caller` · When replaying or reporting a traversal

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.0` source preview. Hosting pending.
