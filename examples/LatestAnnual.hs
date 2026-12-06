{-# LANGUAGE OverloadedStrings #-}

module LatestAnnual (FilingLookup(..), latestAnnual, selectAnnual, reportLines) where

import Data.List (find, sortOn)
import Data.List.NonEmpty (NonEmpty)
import Data.Ord (Down(..))
import Data.Text (Text)
import qualified Data.Text as T
import SEC.Edgar (Filing, accession, documentUrl, filedOn, form)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

data FilingLookup
  = UnknownTicker
  | ChooseIssuer (NonEmpty Issuer)
  | NoRecentAnnualReport
  | AnnualReport Filing
  deriving (Show)

latestAnnual :: Client.Client -> Text -> IO (Either Client.ClientError FilingLookup)
latestAnnual client ticker = do
  table <- Client.execute client prepareTickerTable
  case lookupTicker ticker <$> table of
    Left err -> pure (Left err)
    Right NoMatch -> pure (Right UnknownTicker)
    Right (AmbiguousMatch issuers) -> pure (Right (ChooseIssuer issuers))
    Right (UniqueMatch issuer) -> do
      filings <- Client.execute client (prepareSubmissions (issuerCik issuer))
      pure (selectAnnual <$> filings)

selectAnnual :: [Filing] -> FilingLookup
selectAnnual filings =
  case find ((== "10-K") . form) (sortOn (Down . filedOn) filings) of
    Nothing -> NoRecentAnnualReport
    Just filing -> AnnualReport filing

reportLines :: Filing -> [Text]
reportLines filing =
  [ form filing <> " filed " <> T.pack (show (filedOn filing))
  , "Accession " <> accession filing
  , maybe "Primary document unavailable" id (documentUrl filing)
  ]
