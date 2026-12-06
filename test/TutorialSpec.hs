{-# LANGUAGE OverloadedStrings #-}

module TutorialSpec (spec) where

import Data.Aeson (Value, encode, object, (.=))
import qualified Data.ByteString.Lazy as Lazy
import Data.List (sort)
import Data.List.NonEmpty (toList)
import Data.Text (Text)
import Data.Time.Calendar (fromGregorian)
import Data.Word (Word64)
import Network.HTTP.Types.Status (Status, status200)
import SEC.Edgar (accession, documentUrl, filedOn, form, parseCik, renderCik)
import SEC.Edgar.Client (Client)
import SEC.Edgar.Client.Internal (clientWithTransport)
import SEC.Edgar.Operations
import Test.Hspec
import Test.Hspec.QuickCheck (prop)
import Test.QuickCheck (forAll, ioProperty, shuffle)
import CompanyConcept (assetsAtYearEnd)
import CompanyFacts (catalogue, companyMeasures, income2024, selectFacts, shares2024)
import Frames (assetsFrame, comparison, sourceFiling)
import LatestAnnual (FilingLookup(..), latestAnnual, reportLines, selectAnnual)
import RecordedSession
import TickerLookup (watchlist)

spec :: Spec
spec = do
  describe "latestAnnual" $ do
    it "resolves SBUX and prints the latest recorded 10-K with exactly two requests" $ do
      (client, finish) <- recorded [tickerRoute, submissionsRoute]
      result <- expectRight =<< latestAnnual client "SBUX"
      case result of
        AnnualReport filing -> reportLines filing `shouldBe`
          [ "10-K filed 2025-11-14"
          , "Accession 0000829224-25-000114"
          , "https://www.sec.gov/Archives/edgar/data/829224/000082922425000114/sbux-20250928.htm"
          ]
        other -> expectationFailure (show other)
      finish `shouldReturn` [0, 125000000]

    it "returns Right UnknownTicker after a successful lookup without a match" $ do
      (client, finish) <- scripted [(tickerRoute, (status200, "{}"))]
      result <- expectRight =<< latestAnnual client "SBUX"
      case result of
        UnknownTicker -> pure ()
        other -> expectationFailure (show other)
      finish `shouldReturn` [0]

    it "returns both issuer choices without requesting submissions" $ do
      let collision = encode $ object
            [ "0" .= issuerRow 829224 "SBUX" "Starbucks"
            , "1" .= issuerRow 1652044 "sbux" "Second issuer"
            ]
      (client, finish) <- scripted [(tickerRoute, (status200, collision))]
      result <- expectRight =<< latestAnnual client "SBUX"
      case result of
        ChooseIssuer issuers ->
          sort (map (renderCik . issuerCik) (toList issuers)) `shouldBe` ["0000829224", "0001652044"]
        other -> expectationFailure (show other)
      finish `shouldReturn` [0]

    it "requires the exact form and reports when no recent 10-K exists" $ do
      (client, finish) <- withSubmissions [("0000829224-25-000114", "10-K/A", "2025-11-14", "amendment.htm")]
      result <- expectRight =<< latestAnnual client "SBUX"
      case result of
        NoRecentAnnualReport -> pure ()
        other -> expectationFailure (show other)
      finish `shouldReturn` [0, 125000000]

    it "skips a newer amendment and retains the first same-day 10-K even without a document" $ do
      (client, finish) <- withSubmissions
        [ ("0000829224-24-000057", "10-K", "2024-11-20", "older.htm")
        , ("0000829224-25-000115", "10-K/A", "2025-12-01", "amended.htm")
        , ("0000829224-25-000114", "10-K", "2025-11-14", "")
        , ("0000829224-25-000113", "10-K", "2025-11-14", "other.htm")
        ]
      result <- expectRight =<< latestAnnual client "SBUX"
      case result of
        AnnualReport filing -> do
          documentUrl filing `shouldBe` Nothing
          reportLines filing `shouldBe`
            ["10-K filed 2025-11-14", "Accession 0000829224-25-000114", "Primary document unavailable"]
        other -> expectationFailure (show other)
      finish `shouldReturn` [0, 125000000]

    prop "selects the greatest filing date for every ordering of distinct-date rows" $ ioProperty $ do
      cik <- expectJust (parseCik "829224")
      body <- fixture submissionsRoute
      filings <- expectRight (interpretResponse (prepareSubmissions cik) status200 body)
      pure $ forAll (shuffle filings) $ \permutation ->
        case selectAnnual permutation of
          AnnualReport filing -> accession filing == "0000829224-25-000114"
          _ -> False

  describe "watchlist" $
    it "resolves four symbols after one table download" $ do
      (client, finish) <- recorded [tickerRoute]
      matches <- expectRight =<< watchlist client ["sbux", "GOOG", "GOOGL", "UNKNOWN"]
      let showMatch (symbol, UniqueMatch issuer) = (symbol, Just (issuerTicker issuer, renderCik (issuerCik issuer)))
          showMatch (symbol, _) = (symbol, Nothing)
      map showMatch matches `shouldBe`
        [ ("sbux", Just ("SBUX", "0000829224"))
        , ("GOOG", Just ("GOOG", "0001652044"))
        , ("GOOGL", Just ("GOOGL", "0001652044"))
        , ("UNKNOWN", Nothing)
        ]
      map snd (filter ((== "UNKNOWN") . fst) matches) `shouldBe` [NoMatch]
      finish `shouldReturn` [0]

  describe "assetsAtYearEnd" $
    it "preserves the period, exact value and comparative filing provenance" $ do
      cik <- expectJust (parseCik "829224")
      (client, finish) <- recorded [conceptRoute]
      rows <- expectRight =<< assetsAtYearEnd client cik
      map observationMeasurement rows `shouldBe`
        replicate 5 (Measurement (Instant (fromGregorian 2024 9 29)) 31339300000)
      let provenance row = (observationFiledOn row, observationForm row, observationAccession row)
      map provenance rows `shouldBe`
        [ (Just (fromGregorian 2024 11 20), Just "10-K", Just "0000829224-24-000057")
        , (Just (fromGregorian 2025 1 28), Just "10-Q", Just "0000829224-25-000014")
        , (Just (fromGregorian 2025 4 29), Just "10-Q", Just "0000829224-25-000034")
        , (Just (fromGregorian 2025 7 29), Just "10-Q", Just "0000829224-25-000058")
        , (Just (fromGregorian 2025 11 14), Just "10-K", Just "0000829224-25-000114")
        ]
      finish `shouldReturn` [0]

  describe "companyMeasures" $
    it "looks up income and shares with their own units and periods from one request" $ do
      cik <- expectJust (parseCik "829224")
      (client, finish) <- recorded [factsRoute]
      facts <- expectRight =<< companyMeasures client cik
      catalogue facts `shouldBe`
        [ (Concept "dei" "EntityCommonStockSharesOutstanding", ["shares"])
        , (Concept "us-gaap" "Assets", ["USD"])
        , (Concept "us-gaap" "NetIncomeLoss", ["USD"])
        ]
      income <- expectJust (income2024 facts)
      shares <- expectJust (shares2024 facts)
      map observationMeasurement income `shouldBe`
        [Measurement (Duration (fromGregorian 2023 10 2) (fromGregorian 2024 9 29)) 3760900000]
      map observationMeasurement shares `shouldBe`
        [Measurement (Instant (fromGregorian 2024 11 13)) 1133800000]
      map observationAccession (income ++ shares) `shouldBe` replicate 2 (Just "0000829224-24-000057")
      let instant = Instant (fromGregorian 2024 11 13)
      selectFacts (Concept "us-gaap" "NetIncomeLoss") "shares" instant facts `shouldBe` Nothing
      selectFacts (Concept "us-gaap" "NetIncomeLoss") "USD" instant facts `shouldBe` Just []
      finish `shouldReturn` [0]

  describe "assetsFrame and sourceFiling" $
    it "keeps actual dates and joins the Starbucks row by accession" $ do
      parseFramePeriod "CY2024Q5I" `shouldBe` Nothing
      period <- expectJust (parseFramePeriod "CY2024Q3I")
      cik <- expectJust (parseCik "829224")
      (client, finish) <- recorded [frameRoute, submissionsRoute]
      frame <- expectRight =<< assetsFrame client period
      frameReportedCount frame `shouldBe` Just 5752
      comparison frame `shouldBe`
        [ (Just "Starbucks Corporation", Measurement (Instant (fromGregorian 2024 9 29)) 31339300000, "USD")
        , (Just "CHIPOTLE MEXICAN GRILL, INC.", Measurement (Instant (fromGregorian 2024 9 30)) 9011670000, "USD")
        ]
      row <- case filter ((== cik) . frameCik) (frameRows frame) of
        [starbucks] -> pure starbucks
        _ -> fail "Expected one Starbucks row"
      filing <- expectJust =<< expectRight =<< sourceFiling client row
      accession filing `shouldBe` frameAccession row
      filedOn filing `shouldBe` fromGregorian 2025 11 14
      form filing `shouldBe` "10-K"
      finish `shouldReturn` [0, 125000000]

type FilingRow = (Text, Text, Text, Text)

withSubmissions :: [FilingRow] -> IO (Client, IO [Word64])
withSubmissions rows = do
  tickers <- fixture tickerRoute
  let body = encode $ object
        [ "cik" .= ("829224" :: Text)
        , "filings" .= object ["recent" .= object
            [ "accessionNumber" .= [number | (number, _, _, _) <- rows]
            , "form" .= [kind | (_, kind, _, _) <- rows]
            , "filingDate" .= [date | (_, _, date, _) <- rows]
            , "primaryDocument" .= [document | (_, _, _, document) <- rows]
            ]]
        ]
  scripted [(tickerRoute, (status200, tickers)), (submissionsRoute, (status200, body))]

issuerRow :: Int -> Text -> Text -> Value
issuerRow cik ticker title = object ["cik_str" .= cik, "ticker" .= ticker, "title" .= title]

recorded :: [Route] -> IO (Client, IO [Word64])
recorded routes = traverse reply routes >>= scripted
  where reply route = do
          body <- fixture route
          pure (route, (status200, body))

scripted :: [(Route, (Status, Lazy.ByteString))] -> IO (Client, IO [Word64])
scripted replies = do
  clock <- virtualClock
  (send, finish) <- replay clock replies
  client <- expectRight =<< clientWithTransport exampleIdentity clock send
  pure (client, finish)

expectRight :: Show e => Either e a -> IO a
expectRight = either (fail . show) pure

expectJust :: Maybe a -> IO a
expectJust = maybe (fail "Expected Just") pure
