# Decide what to do when a request fails

Suppose you ask for the ticker catalogue and the SEC returns HTTP 429 with an HTML body. The caller needs the status so it can stop making requests. Trying to parse that response as catalogue JSON would hide the reason for the failure.

An interim HTTP 102 keeps the original GET open. A subsequent 200 supplies the response body. A subsequent 429 returns `UnsuccessfulStatus` with that final status.

Each request reports failures through `ClientError`.
[Full history](filing-history.md) wraps that cause in `HistoryError` to identify the failed request. Configuration and transport failures originate in the client. A received HTTP response goes through the pinned operation interpreter, whose errors retain the distinction between status, JSON syntax and payload shape or identity.

```haskell
import Network.HTTP.Types.Status (statusCode)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations (OperationError(..))

callerMessage :: Client.ClientError -> String
callerMessage err = case err of
  Client.InvalidIdentity -> "Supply your organization and contact email."
  Client.TransportError _ -> "The request could not be completed."
  Client.ResponseError (UnsuccessfulStatus status) ->
    "SEC returned HTTP " ++ show (statusCode status)
  Client.ResponseError (InvalidJson _) -> "The response body is unreadable as JSON."
  Client.ResponseError (InvalidPayload _) -> "The response does not match the request."
```

| Try in a recorded session | Expected outcome | Caller action |
| --- | --- | --- |
| Supply a blank identifying User-Agent | InvalidIdentity during construction | Correct the configuration before issuing requests |
| Have the transport signal a connection failure | TransportError | Surface the failure to the application |
| Return HTTP 429 and an HTML body | ResponseError with UnsuccessfulStatus 429 | Stop this workflow and let the application decide when to resume |
| Return HTTP 200 and a truncated JSON object | ResponseError with InvalidJson | Keep the failed operation identifiable for diagnosis |
| Return HTTP 200 and valid submissions JSON for a different CIK | ResponseError with InvalidPayload | Discard the response |
| Return HTTP 200 and a valid table without the requested symbol | Successful NoMatch after lookup | Tell the user the ticker was absent |

The sample messages deliberately omit raw HTTP requests. A transport exception may carry headers including the operator’s contact information. Keep the underlying cause available to the application, and use a short message for the user. The live client closes an unsuccessful response after reading its headers and preserves the status code and reason phrase. Asynchronous cancellation propagates to the caller and releases the response.

For `execute`, `recentFilings`, `filingHistory` and `readPrimaryDocument`, a successful
response may omit `Content-Encoding` or use a single field with the coding
`identity` or `gzip`. The coding is case-insensitive and may be surrounded by
spaces or tabs. An empty field, repeated fields, coding lists and other
codings return `TransportError`.

The client returns decoded bytes only after validating every member of a
gzip entity, including each member's checksum and size trailer. Concatenated
members are decoded in order. A truncated entity, invalid trailer or any
bytes after the last member (including zero padding) return `TransportError`.
The same error type carries HTTP exceptions from failures while reading a
successful response body.

The offline runner prints the recorded 429 through [`callerMessage`](../examples/Failures.hs).
The [filing walkthrough](read-filing.md) shows a 403 from the archive and
a successful result with no document. The [pinned API guide](https://github.com/black-belt-badger/sec-edgar-api/blob/8add567aad7d500335524f9a0f35ea761e9e9bc7/manual/README.md#choose-an-operation)
describes the pure interpreter that supplies the wrapped operation errors.
