# Read the first available 8-K

Run the [offline tutorials](../README.md#read-a-filing-offline). The
session opens with three calls to [the `firstEightK` example](../examples/ReadFiling.hs)
for Starbucks (CIK 829224).

```text
Read the first available 8-K
Read 137 bytes
No readable 8-K
SEC returned HTTP 403
```

`firstEightK` calls `Client.recentFilings` and selects the first exact
`8-K` with a document URL in the returned order. It skips amendments
(`8-K/A`) and rows missing a document URL. It does no date sorting and
only searches the recent submissions rows. The example then calls
`Client.readPrimaryDocument` for the selected filing.

| Outcome | What the caller receives |
| --- | --- |
| The archive returns a successful response | `Right (Just bytes)` contains the response body. The recorded file is HTML, and live documents may have other formats. |
| No matching filing has a document URL | `Right Nothing`. No archive request is sent. |
| Submissions or the archive returns an unsuccessful status | `Left (ResponseError (UnsuccessfulStatus status))`. The recorded failure displays the archive's 403 even though its error body is HTML. |

The success case selects accession `0000000001-26-000001` before the later
date in the fixture. The no-match case uses the annual-reports excerpt.
See [fixture attribution](../examples/responses/README.md) for the inputs.
For a specific filing, call `Client.readPrimaryDocument` directly. That
function also returns `Right Nothing` when a filing has no document URL.
See [other errors](failures.md) for invalid identity, transport failure
and invalid submissions.

Copy or adapt `firstEightK` in your own application. It imports the public
API and Client façades and leaves client construction to the caller. The
packaged runner supplies the recordings through internal test support. Try
the [standalone Cabal application](downstream.md) to replay the same
selection with public imports, or see [live setup](live-setup.md) to
configure an identifying User-Agent for a live caller.
