-- | Execute prepared SEC EDGAR operations with a reusable HTTPS client.
module SEC.Edgar.Client
  ( Client
  , ClientError(..)
  , newClient
  , execute
  ) where

import SEC.Edgar.Client.Internal (Client, ClientError(..), execute, newClient)
