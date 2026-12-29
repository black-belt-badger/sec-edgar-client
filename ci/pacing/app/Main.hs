{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (unless)
import Data.Aeson (FromJSON(..), Value, eitherDecodeStrict, withObject, (.:))
import Data.Aeson.Types (Parser, parseEither)
import qualified Data.ByteString.Char8 as BS
import Data.List (intercalate)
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

traceStates :: Value -> Parser [State]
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
  let errors = filter ("Error:" `BS.isPrefixOf`) (BS.lines (diagnostics result))
  unless (exitCode result == ExitFailure 12 && errors ==
    [BS.pack ("Error: Invariant " ++ invariant ++ " is violated."), "Error: The behavior up to this point is:"]) $
    reject result
  let invalid message = die (step ++ "/" ++ invariant ++ ": " ++ message)
  bytes <- maybe (invalid "missing TLC trace") pure (traceJSON result)
  states <- either invalid pure (eitherDecodeStrict bytes >>= parseEither traceStates)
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

main :: IO ()
main = withCompiledModel "design/pacing/Pacing.qnt" $ \model -> do
  result <- check model "step" ["spaced", "latestStart", "startsAgree", "oneRelease"]
  unless (exitCode result == ExitSuccess &&
      maybe False (\c -> distinct c == 154464 && queued c == 0) (coverage result) &&
      "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  witness model "step" "noOverlap" [0,2]
  witness model "recoveryStep" "noRecovery" [0,2,4]
  witness model "faultyStep" "spaced" [0,2,2]
  putStrLn "All pacing checks passed"
