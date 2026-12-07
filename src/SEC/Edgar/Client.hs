-- | Read SEC EDGAR data and primary documents with a reusable HTTPS client.
module SEC.Edgar.Client
  ( Client
  , ClientError(..)
  , newClient
  , execute
  , recentFilings
  , readPrimaryDocument
  ) where

import SEC.Edgar.Client.Internal
  (Client, ClientError(..), execute, newClient, readPrimaryDocument, recentFilings)
