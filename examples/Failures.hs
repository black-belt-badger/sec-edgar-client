{-# LANGUAGE OverloadedStrings #-}

module Failures (callerMessage) where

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
