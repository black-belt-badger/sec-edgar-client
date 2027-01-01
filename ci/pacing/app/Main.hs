{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (forM_, unless)
import Data.Aeson (FromJSON(..), Object, Value(..), eitherDecodeStrict, encode, toJSON, withObject, (.:))
import Data.Aeson.Key (Key)
import qualified Data.Aeson.KeyMap as KeyMap
import Data.Aeson.Types (Parser, parseEither)
import qualified Data.ByteString.Char8 as BS
import qualified Data.ByteString.Lazy.Char8 as Lazy
import Data.List (intercalate)
import System.Environment (getArgs)
import System.Exit (ExitCode(..), die)
import Text.Printf (printf)
import Verification.Quint

data Start = Start
  { caller :: Int
  , host :: String
  , at :: Integer
  }

instance FromJSON Start where
  parseJSON = withObject "start" $ \entry ->
    Start <$> entry .: "caller" <*> entry .: "host" <*> entry .: "at"

data State = State
  { now :: Integer
  , owner :: Int
  , stamp :: Integer
  , phases :: [String]
  , starts :: [Start]
  }

instance FromJSON State where
  parseJSON = withObject "pacing state" $ \state -> do
    calls <- state .: "calls"
    callPhases <- traverse (withObject "caller state" (.: "phase")) calls
    State <$> state .: "now" <*> state .: "owner" <*> state .: "stamp"
          <*> pure callPhases <*> state .: "starts"

traceStates :: FromJSON a => Value -> Parser [a]
traceStates = withObject "trace" $ \trace -> do
  counterexample <- trace .: "counterexample"
  entries <- counterexample .: "state" :: Parser [(Int, Value)]
  traverse (withObject "TLC state" (.: "s") . snd) entries

check :: Model -> String -> [String] -> IO Result
check model step properties = do
  putStrLn ("Checking " ++ step ++ " against " ++ unwords properties)
  result <- runCheck model (Check "init" step properties ["-workers","1","-fp","0","-deadlock"])
  case coverage result of
    Just c | generated c >= 0 && distinct c > 0 && queued c >= 0 ->
      printf "%d states generated, %d distinct states found, %d states left on queue.\n"
        (generated c) (distinct c) (queued c)
    _ -> reject result
  pure result

reject :: Result -> IO a
reject result = die ("Unexpected TLC result (" ++ show (exitCode result) ++ ")\n" ++ BS.unpack (diagnostics result))

rollbackAfterCancellation :: [Start] -> [State] -> Bool
rollbackAfterCancellation (_ : second : _) = any rolledBack
  where
    rolledBack state = length (starts state) == 2 && stamp state == 0 &&
      lookup (caller second) (zip [1..] (phases state)) == Just "cancelledFlight"
rollbackAfterCancellation _ = const False

showStart :: Start -> String
showStart entry =
  let (whole, fraction) = (at entry * 625) `divMod` 10
      milliseconds = show whole ++ if fraction == 0 then "" else "." ++ show fraction
  in host entry ++ " at " ++ milliseconds ++ " ms"

witness :: Model -> String -> String -> [Integer] -> IO ()
witness model step invariant expectedTicks = do
  result <- check model step [invariant]
  let invalid message = die (step ++ "/" ++ invariant ++ ": " ++ message)
  states <- violation invariant result
  final <- case reverse states of
    [] -> invalid "empty TLC trace"
    state : _ -> pure state
  putStrLn ("Expected violation of " ++ invariant ++ " (TLC exit 12)")
  mapM_ (\state -> printf "  tick %d  owner %d  stamp %2d  %s\n"
    (now state) (owner state) (stamp state) (unwords (phases state))) states
  let observedTicks = map at (starts final)
  putStrLn ("  Starts: " ++ intercalate ", " (map showStart (starts final)))
  unless (observedTicks == expectedTicks) $
    invalid ("Unexpected start times: expected ticks " ++ show expectedTicks ++ ", observed " ++ show observedTicks)
  unless (step /= "faultyStep" || rollbackAfterCancellation (starts final) states) $
    invalid "Missing rollback after in-flight cancellation"

violation :: FromJSON a => String -> Result -> IO [a]
violation invariant result = do
  let errors = filter ("Error:" `BS.isPrefixOf`) (BS.lines (diagnostics result))
  unless (exitCode result == ExitFailure 12 && errors ==
    [BS.pack ("Error: Invariant " ++ invariant ++ " is violated."), "Error: The behavior up to this point is:"]) $
    reject result
  bytes <- maybe (die ("Missing TLC trace for " ++ invariant)) pure (traceJSON result)
  either die pure (eitherDecodeStrict bytes >>= parseEither traceStates)

checkPacing :: IO ()
checkPacing = withCompiledModel "design/pacing/Pacing.qnt" $ \model -> do
  result <- check model "step" ["spaced", "latestStart", "startsAgree", "oneRelease"]
  unless (exitCode result == ExitSuccess &&
      maybe False (\c -> distinct c == 154464 && queued c == 0) (coverage result) &&
      "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  witness model "step" "noOverlap" [0,2]
  witness model "recoveryStep" "noRecovery" [0,2,4]
  witness model "faultyStep" "spaced" [0,2,2]
  putStrLn "All pacing checks passed"

data TransportState = TransportState Int String Object

instance FromJSON TransportState where
  parseJSON = withObject "transport state" $ \state ->
    TransportState <$> state .: "id" <*> state .: "phase" <*> state .: "wire"

printObservation :: Int -> Object -> IO ()
printObservation caseId wire = printf "  T%02d %s\n" caseId (Lazy.unpack (encode wire))

transportControls :: [(String, Int, [(Key, Value)])]
transportControls =
  [ ("duplicateAgentStep", 2, [("agents", toJSON (2 :: Int))])
  , ("retryRedirectStep", 6, [("gets", toJSON (2 :: Int)), ("status", toJSON (302 :: Int))])
  , ("interimFinalStep", 5, [("status", toJSON (103 :: Int)), ("outcome", String "UnsuccessfulStatus")])
  , ("decodeStatusStep", 6, [("status", toJSON (302 :: Int)), ("route", String "gzip"), ("outcome", String "TransportError")])
  , ("acceptRepeatedStep", 9, [("route", String "plain"), ("outcome", String "Success")])
  , ("acceptUnsupportedStep", 10, [("route", String "plain"), ("outcome", String "Success")])
  , ("acceptLateStep", 11, [("route", String "gzip"), ("outcome", String "Success")])
  , ("acceptJunkStep", 12, [("route", String "gzip"), ("outcome", String "Success")])
  , ("collapseErrorStep", 13, [("interpretedPayload", Bool True), ("outcome", String "TransportError")])
  , ("swallowCancelStep", 16, [("closed", Bool True), ("outcome", String "TransportError")])
  , ("leakResponseStep", 16, [("acquired", Bool True), ("closed", Bool False), ("outcome", String "Cancelled")])
  ]

checkTransport :: IO ()
checkTransport = withCompiledModel "design/transport/Transport.qnt" $ \model -> do
  let properties = ["exactObservations", "noWireDuringCreation", "statusBeforeBody"]
  result <- check model "step" properties
  unless (exitCode result == ExitSuccess &&
      coverage result == Just (Coverage 127 127 0) &&
      "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result

  replay <- check model "step" (properties ++ ["noCompleteReplay"])
  states <- violation "noCompleteReplay" replay
  let finished = [(caseId, wire) | TransportState caseId "done" wire <- states]
  unless (map fst finished == [0..18]) $ die "Incomplete transport case replay"
  putStrLn "Reached all allowed observations (TLC exit 12, noCompleteReplay)"
  mapM_ (uncurry printObservation) finished

  forM_ transportControls $ \(step, expectedId, fields) -> do
    result' <- check model step ["exactObservations"]
    trace <- violation "exactObservations" result'
    case reverse trace of
      TransportState caseId "done" wire : _
        | caseId == expectedId, all (\(key, value) -> KeyMap.lookup key wire == Just value) fields -> do
            putStrLn ("Rejected " ++ step ++ " (TLC exit 12, exactObservations)")
            printObservation caseId wire
      _ -> die ("Unexpected terminal observation for " ++ step ++ "\n" ++ BS.unpack (diagnostics result'))
  putStrLn "All transport checks passed"

data RetrievalObservation = RetrievalObservation [String] [String]
  deriving (Eq, Show)

instance FromJSON RetrievalObservation where
  parseJSON = withObject "retrieval observation" $ \obs ->
    RetrievalObservation <$> obs .: "gets" <*> obs .: "result"

data RetrievalState = RetrievalState Int String RetrievalObservation

instance FromJSON RetrievalState where
  parseJSON = withObject "retrieval state" $ \state ->
    RetrievalState <$> state .: "id" <*> state .: "phase" <*> state .: "obs"

retrievalControls :: [(String, Int, RetrievalObservation)]
retrievalControls =
  [ ("dropRepeatsStep", 3, RetrievalObservation ["root", "017", "001"]
      ["rows", "r1", "a1", "a2", "b1"])
  , ("collapseRowsStep", 3, RetrievalObservation ["root", "017", "001", "017"]
      ["rows", "r1", "a2"])
  , ("hideMissingStep", 4, RetrievalObservation ["root"] ["rows", "r1", "r2", "r3", "r4", "r5"])
  , ("continueHistoryStep", 7, RetrievalObservation ["root", "017", "001", "017"]
      ["rows", "r1", "a1", "a2", "a1", "a2"])
  , ("swallowCancelStep", 9, RetrievalObservation ["root", "001"]
      ["clientError", "ConnectionTimeout"])
  , ("conflateEmptyStep", 11, RetrievalObservation ["primaryUrl"] ["none"])
  , ("fallbackStep", 13, RetrievalObservation ["legacyUrl", "fallbackUrl"]
      ["some", "fallbackBytes"])
  , ("synthesizeUrlStep", 16, RetrievalObservation ["index", "nestedText"]
      ["complete", "namedPrimary", "nestedText", "wholeSubmission"])
  , ("extractDocumentStep", 15, RetrievalObservation ["index", "nestedText"]
      ["complete", "blankName", "nestedText", "selectedDocument"])
  ]

printRetrieval :: Int -> RetrievalObservation -> IO ()
printRetrieval caseId (RetrievalObservation gets result) =
  printf "  R%02d GETs %s result %s\n" caseId (show gets) (show result)

checkRetrieval :: IO ()
checkRetrieval = withCompiledModel "design/retrieval/Retrieval.qnt" $ \model -> do
  let properties = ["exactObservations", "requestPrefixes", "noEarlyResult"]
  result <- check model "step" properties
  unless (exitCode result == ExitSuccess &&
      coverage result == Just (Coverage 98 98 0) &&
      "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result

  replay <- check model "step" (properties ++ ["noCompleteReplay"])
  states <- violation "noCompleteReplay" replay
  let finished = [(caseId, obs) | RetrievalState caseId "done" obs <- states]
  unless (map fst finished == [0..22]) $ die "Incomplete retrieval case replay"
  putStrLn "Reached all allowed observations (TLC exit 12, noCompleteReplay)"
  mapM_ (uncurry printRetrieval) finished

  forM_ retrievalControls $ \(step, expectedId, expectedObs) -> do
    result' <- check model step ["exactObservations"]
    trace <- violation "exactObservations" result'
    case reverse trace of
      RetrievalState caseId "done" obs : _
        | caseId == expectedId, obs == expectedObs -> do
            putStrLn ("Rejected " ++ step ++ " (TLC exit 12, exactObservations)")
            printRetrieval caseId obs
      _ -> die ("Unexpected terminal observation for " ++ step ++ "\n" ++ BS.unpack (diagnostics result'))
  putStrLn "All retrieval checks passed"

main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> checkPacing
    ["--transport"] -> checkTransport
    ["--retrieval"] -> checkRetrieval
    _ -> die "Usage: check-pacing [--transport | --retrieval]"
