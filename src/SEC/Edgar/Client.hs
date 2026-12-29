-- | Execute prepared SEC EDGAR requests and read primary documents.
--
-- Import @SEC.Edgar@ for filing types and @SEC.Edgar.Operations@ for the
-- prepared GETs and their decoders.
-- <https://github.com/black-belt-badger/sec-edgar-api/blob/df116d969cb99e3043c69b95b97ebd27339b88e0/manual/README.md#choose-an-operation Public API request guide>.
--
-- Create a 'Client' with 'newClient' before making live calls. Supply an
-- organization and monitored contact email in the User-Agent. 'execute',
-- 'recentFilings', 'filingHistory' and 'readPrimaryDocument' attach that identity and share
-- a minimum interval of 125 ms between request starts on the same client.
-- Each send makes one attempt with redirects disabled.
--
-- == Filing and response results
--
-- 'execute' interprets the response using the decoder bundled with the
-- prepared operation. 'recentFilings' returns the issuer's recent submissions
-- rows in SEC source order. 'filingHistory' also reads every advertised
-- historical file, returning 'HistoryError' on an incomplete traversal.
-- 'readPrimaryDocument' returns @Right (Just bytes)@
-- on success, or @Right Nothing@ without an archive request when the filing
-- has no document URL.
--
-- 'newClient' rejects blank identities and bytes outside printable ASCII with
-- 'InvalidIdentity'. 'TransportError' carries the HTTP exception for failed
-- requests, unreadable bodies and unsupported or invalid content encodings.
-- Successful bodies may omit Content-Encoding or specify one @identity@ or
-- @gzip@ coding, matched case-insensitively. Gzip bodies are decoded through
-- the last member's trailer and extra data is rejected.
-- 'ResponseError' wraps an unsuccessful status, invalid JSON or an invalid
-- decoded payload. Asynchronous cancellation propagates to the caller.
--
-- <https://github.com/black-belt-badger/sec-edgar-client/blob/main/manual/README.md Client manual and offline examples>.
module SEC.Edgar.Client
  ( Client
  , ClientError(..)
  , newClient
  , execute
  , recentFilings
  , filingHistory
  , HistoryError(..)
  , readPrimaryDocument
  ) where

import SEC.Edgar.Client.Internal
  ( Client, ClientError(..), HistoryError(..), execute, filingHistory, newClient
  , readPrimaryDocument, recentFilings
  )
