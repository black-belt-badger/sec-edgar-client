{-# LANGUAGE OverloadedStrings #-}

module Frames (assetsFrame, comparison, sourceFiling) where

import Data.List (find)
import Data.Text (Text)
import SEC.Edgar (Filing, accession)
import qualified SEC.Edgar.Client as Client
import SEC.Edgar.Operations

assetsFrame :: Client.Client -> FramePeriod -> IO (Either Client.ClientError Frame)
assetsFrame client period =
  Client.execute client (prepareFrame (Concept "us-gaap" "Assets") "USD" period)

comparison :: Frame -> [(Maybe Text, Measurement, Text)]
comparison frame =
  [(frameEntityName row, frameMeasurement row, frameUnit frame) | row <- frameRows frame]

sourceFiling :: Client.Client -> FrameRow -> IO (Either Client.ClientError (Maybe Filing))
sourceFiling client row = do
  filings <- Client.execute client (prepareSubmissions (frameCik row))
  pure (find ((== frameAccession row) . accession) <$> filings)
