# Development changelog

## Unreleased

- Add an offline reading guide and a declaration index to the source archive. Index the complete submission result and its three accessors.

## 0.1.3.0

- Retrieve the complete submission, with filing identity and its advertised
  source URL, even when the primary filename is empty. [Client #50](https://github.com/black-belt-badger/sec-edgar-client/issues/50)
- Require sec-edgar-api >= 0.1.3.0 and < 0.2. All other dependency bounds
  carry forward from published Client 0.1.2.0.

## 0.1.2.0

- Require sec-edgar-api 0.1.2.0 or later within the 0.1 series for the five
  verified legacy primary-document links. Direct reads still send one document
  GET. Callers can explicitly resolve other legacy links through the filing index.

- Carry forward the published 0.1.1.0 revision 1 bounds for base, containers,
  time, QuickCheck and tls. LTS 24.67 remains the default.

## 0.1.1.0

- Add `filingHistory` and `HistoryError` for one issuer's recent rows and
  advertised historical files. The [offline example](https://github.com/black-belt-badger/sec-edgar-client/blob/8649735503e59d9aa92ce5229080821f459e0be6/manual/filing-history.md)
  exercises incomplete retrieval. The Client requires sec-edgar-api >= 0.1.1.0 and < 0.2.

## [0.1.0.0](https://github.com/black-belt-badger/sec-edgar-client/issues/5) (2026-12-23)

- Execute the five prepared EDGAR operations through a shared HTTPS
  client with request identification, paced starts and typed errors.
- Retrieve recent filings and validated primary documents with the same
  client, including an offline walkthrough of success, no readable
  document and an unsuccessful HTTP status.
- Use the final HTTP status and body for prepared operations and primary documents after an informational response such as HTTP 102.
- Validate complete gzip responses for prepared operations and primary
  documents. Report corrupt or truncated bodies and unsupported content
  encodings as typed transport failures.
- Ship eight tutorials, attributed response excerpts, replay tests and
  a downstream Cabal application using the public library modules.
- Ship under the MIT licence with existing attribution.

The [release workflow](CONTRIBUTING.md#track-candidate-and-publication)
tracks candidate verification and publication separately.
