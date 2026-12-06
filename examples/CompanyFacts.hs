{-# LANGUAGE OverloadedStrings #-}

module CompanyFacts (companyMeasures, catalogue, selectFacts, income2024, shares2024) where

import qualified Data.Map.Strict as Map
import Data.Text (Text)
import Data.Time.Calendar (fromGregorian)
import SEC.Edgar (Cik)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

companyMeasures :: Client.Client -> Cik -> IO (Either Client.ClientError CompanyFacts)
companyMeasures client cik = Client.execute client (prepareCompanyFacts cik)

catalogue :: CompanyFacts -> [(Concept, [Text])]
catalogue facts = [(concept, Map.keys units) | (concept, units) <- Map.toList facts]

selectFacts :: Concept -> Text -> Period -> CompanyFacts -> Maybe [Observation]
selectFacts concept unit period facts = do
  units <- Map.lookup concept facts
  rows <- Map.lookup unit units
  pure [row | row <- rows, measurementPeriod (observationMeasurement row) == period]

income2024, shares2024 :: CompanyFacts -> Maybe [Observation]
income2024 = selectFacts (Concept "us-gaap" "NetIncomeLoss") "USD"
  (Duration (fromGregorian 2023 10 2) (fromGregorian 2024 9 29))
shares2024 = selectFacts (Concept "dei" "EntityCommonStockSharesOutstanding") "shares"
  (Instant (fromGregorian 2024 11 13))
