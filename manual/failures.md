# Decide what to do when a request fails

Suppose you ask for the ticker catalogue and the SEC returns HTTP 429 with an HTML body. The caller needs the status so it can stop making requests. Trying to parse that response as catalogue JSON would hide the reason for the failure.

The client has one error type for callers. Configuration and transport failures originate in the client. A received HTTP response goes through the pinned operation interpreter, whose errors retain the distinction between status, JSON syntax and payload shape or identity.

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

The sample messages deliberately omit raw HTTP requests. A transport exception may carry headers including the operator’s contact information. Keep the underlying cause available to the application, and use a short message for the user. The live client closes an unsuccessful response after reading its headers and preserves the received status. If reading a successful response body fails, `TransportError` retains the underlying HTTP exception. An interrupted or cancelled Haskell thread can still stop.

The offline runner prints the recorded 429 through [`callerMessage`](../examples/Failures.hs).
The [filing walkthrough](read-filing.md) shows a 403 from the archive and
a successful result with no document. The [pinned API guide](https://github.com/black-belt-badger/sec-edgar-api/blob/4904dc8c1c21a92f51cb18a9d3ae500de18754c8/manual/README.md#public-interface)
describes the pure interpreter that supplies the wrapped operation errors.
