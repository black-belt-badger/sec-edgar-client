{-# LANGUAGE OverloadedStrings #-}

module CompanyConcept (assetsAtYearEnd) where

import qualified Data.Map.Strict as Map
import Data.Time.Calendar (fromGregorian)
import SEC.Edgar (Cik)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

assetsAtYearEnd :: Client.Client -> Cik -> IO (Either Client.ClientError [Observation])
assetsAtYearEnd client cik = do
  result <- Client.execute client (prepareCompanyConcept cik (Concept "us-gaap" "Assets"))
  let target = Instant (fromGregorian 2024 9 29)
      onTarget row = measurementPeriod (observationMeasurement row) == target
  pure (filter onTarget . Map.findWithDefault [] "USD" <$> result)
