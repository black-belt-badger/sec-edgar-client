# Find the latest annual filing for SBUX

Design draft for the first implementation. Start with a ticker and an identifying User-Agent. Finish with the filing date, accession and primary document URL of the most recent 10-K in the supplied recent submissions.

The proposed client entry point is:

```haskell
execute :: Client -> Operation a -> IO (Either ClientError a)
```

1. Construct one client with your organization and contact email. Reuse it for both requests.
2. Execute `prepareTickerTable`. Apply `lookupTicker "SBUX"` to the result. A unique match gives CIK 829224. If lookup returns zero or multiple issuers, report that outcome and stop before sending a submissions request.
3. Execute `prepareSubmissions (issuerCik issuer)` on the same client. Select the most recent filing whose form is exactly `10-K`, by filing date. Report an empty result if there is none. Show the accession even when the primary document URL is absent.

With the [upstream captured submissions excerpt](https://github.com/black-belt-badger/sec-edgar-api/blob/55b3f45f6243f93a4c6e741c6e7bc05b10e28e03/examples/responses/submissions.json), the expected filing date is 2025-11-14 and accession is 0000829224-25-000114. The primary document is sbux-20250928.htm. Live data can advance.

For the first implementation, place the runnable Haskell example under examples/ and call that same source from Hspec with a recorded transport. Verify the two request destinations, identifying header, shared pacing and result without SEC access or real sleeps. Document one command that runs the example. Live execution should require an explicit choice.
