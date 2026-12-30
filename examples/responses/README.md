# Recorded SEC responses

The original five JSON excerpts (ticker table, submissions, concept, facts and frames) are byte-for-byte copies of the [fixture excerpts in sec-edgar-api at cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b](https://github.com/black-belt-badger/sec-edgar-api/tree/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses). The upstream guide documents the December 6, 2026 capture and the excerpt boundaries. Submissions retains two recent 10-K rows, the XBRL examples retain selected observations, and Frames retains two rows and the original response's count.

Run the [offline tutorials](../../README.md#read-a-filing-offline) to read these files without SEC traffic.

`recent-eight-k.json` and `primary-eight-k.htm` are synthetic fixtures for the primary-document walkthrough. The submissions rows cover a different form, an amendment, an 8-K with an empty document name, and two readable 8-Ks whose source order differs from date order. The HTML supplies the exact bytes asserted by the client test.

## Filing history

Four files match the [API fixtures at 8add567a](https://github.com/black-belt-badger/sec-edgar-api/tree/8add567aad7d500335524f9a0f35ea761e9e9bc7/examples/responses)
byte for byte. `submissions-history.json` retains four columns from the
two recorded recent rows. Its advertised list and the responses
`CIK0000829224-submissions-001.json` and `CIK0000829224-submissions-002.json`
are synthetic. `submissions-history-short.json` removes the second document
cell from file 002. The Client adds a synthetic `submissions-no-history.json`
for CIK 123 with an explicit empty file list. The [tutorial](../../manual/filing-history.md)
also simulates a 404 for file 002.

## Legacy primary document

`legacy-index.htm` is a synthetic variant of the [API 0.1.2.0 Coca-Cola index excerpt](https://github.com/black-belt-badger/sec-edgar-api/blob/c8e0f2f647a2a75d035275c7458469e5dcf67111/test/fixtures/filing-index/0000021344-00-000024.htm).
The accession ending in 000024 is changed to 000025 throughout so that only
the index response supplies the tested document link. The direct-read tests
use the five issuer, accession, form and target combinations from
[API #65](https://github.com/black-belt-badger/sec-edgar-api/issues/65)
with synthetic response bodies.
