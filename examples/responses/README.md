# Recorded SEC responses

The five JSON files are byte-for-byte copies of the [fixture excerpts in sec-edgar-api at cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b](https://github.com/black-belt-badger/sec-edgar-api/tree/cb32c33ccfde080b1c144e40c0ddd6d6418a5d0b/examples/responses). The upstream guide documents the December 6, 2026 capture and the excerpt boundaries. Submissions retains two recent 10-K rows, the XBRL examples retain selected observations, and Frames retains two rows and the original response's count.

Run the [offline tutorials](../../README.md#run-the-tutorials-offline) to read these files without SEC traffic.

`recent-eight-k.json` and `primary-eight-k.htm` are synthetic fixtures for the primary-document walkthrough. The submissions rows cover a different form, an amendment, an 8-K with an empty document name, and two readable 8-Ks whose source order differs from date order. The HTML supplies the exact bytes asserted by the client test.
