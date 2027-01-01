-- | Execute prepared SEC EDGAR requests and read primary documents.
--
-- Import @SEC.Edgar@ for filing types and @SEC.Edgar.Operations@ for the
-- prepared GETs and their decoders.
-- <https://github.com/black-belt-badger/sec-edgar-api/blob/7707a70e6a41b6a02dab1a6e03d5d5cfc7d0e51f/manual/README.md#choose-an-operation Public API request guide>.
--
-- Create a 'Client' with 'newClient' before making live calls. Supply an
-- organization and monitored contact email in the User-Agent. 'execute',
-- 'recentFilings', 'filingHistory', 'readPrimaryDocument' and
-- 'readCompleteSubmission' attach that identity and share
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
-- has no document URL. A direct read uses the URL supplied by the API, including
-- its five verified legacy corrections. To resolve a legacy link from its filing
-- index first, execute the API's @preparePrimaryDocumentIndex@ operation and
-- pass the returned filing to 'readPrimaryDocument'.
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
-- <https://github.com/black-belt-badger/sec-edgar-client/blob/40791e0400ee7224b7b8b0ce9496ebf82d432243/manual/read-filing.md#read-a-complete-submission Complete submission example>.
--
-- In this source preview, see @derived\/user\/index.md@ for offline tasks and
-- @derived\/developer\/index.md@ for declaration owners. Hosted preview pending.
module SEC.Edgar.Client
  ( Client
  , ClientError(..)
  , newClient
  , execute
  , recentFilings
  , filingHistory
  , HistoryError(..)
  , readPrimaryDocument, readCompleteSubmission
  , CompleteSubmission, completeFiling, completeUrl, completeBytes
  ) where

import SEC.Edgar.Client.Internal
  ( Client, ClientError(..), HistoryError(..), execute, filingHistory, newClient
  , CompleteSubmission, completeFiling, completeUrl, completeBytes
  , readCompleteSubmission, readPrimaryDocument, recentFilings
  )
