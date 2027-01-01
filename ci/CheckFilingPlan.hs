{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Exception (bracket)
import Control.Monad (unless, void)
import Data.Aeson (Value, encode, object, (.=))
import Data.Aeson.Types (Pair)
import qualified Data.ByteString as Bytes
import qualified Data.ByteString.Lazy as Lazy
import Data.Char (isHexDigit, toLower)
import Data.List (isInfixOf)
import qualified Data.Set as Set
import System.Directory (copyFile, getCurrentDirectory, getTemporaryDirectory, removePathForcibly)
import System.Environment (getArgs)
import System.Exit (die)
import System.FilePath ((</>))
import System.IO.Error (ioeGetErrorString, ioeGetFileName, tryIOError)
import System.Posix.Temp (mkdtemp)
import Verification.Cabal.Origin (Expected(..), verifyOrigin)
import Verification.Cabal.Plan
  ( Origin(..), Plan, SHA256, Unit, decodePlan, depends, origin
  , packageName, packageVersion, parseSHA256, readPlan, select, sha256, unitId
  )

main :: IO ()
main = do
  args <- getArgs
  result <- tryIOError $ case args of
    ["--self-test"] -> selfTest
    ["--help"] -> putStrLn usage
    _ -> do
      (api, client) <- either fail pure (parseOptions (Nothing, Nothing) args)
      project <- getCurrentDirectory
      plan <- readPlan ("dist-newstyle" </> "cache" </> "plan.json")
      checkPlan project plan api client >>= mapM_ putStrLn
  case result of
    Left err -> do
      let location = maybe "" (++ ": ") (ioeGetFileName err)
      die ("Cannot verify filing plan: " ++ location ++ ioeGetErrorString err)
    Right () -> pure ()

usage :: String
usage = "Usage: check-filing-plan [--self-test | "
  ++ "[--api-git COMMIT | --api-archive FILE SHA256] "
  ++ "[--client-git COMMIT | --client-archive FILE SHA256]]"

data Candidate = GitCommit String | Archive FilePath SHA256

parseOptions :: (Maybe Candidate, Maybe Candidate) -> [String]
             -> Either String (Maybe Candidate, Maybe Candidate)
parseOptions options [] = Right options
parseOptions options (option:rest) = case (option, rest) of
  ("--api-git", rev:more) -> gitCandidate rev >>= \source -> addApi source more
  ("--client-git", rev:more) -> gitCandidate rev >>= \source -> addClient source more
  ("--api-archive", path:digest:more) -> archiveCandidate path digest >>= \source -> addApi source more
  ("--client-archive", path:digest:more) -> archiveCandidate path digest >>= \source -> addClient source more
  _ -> Left ("Unexpected or incomplete option " ++ show option ++ "\n" ++ usage)
  where
    addApi source next = case options of
      (Nothing, client) -> parseOptions (Just source, client) next
      _ -> Left "Specify at most one API candidate"
    addClient source next = case options of
      (api, Nothing) -> parseOptions (api, Just source) next
      _ -> Left "Specify at most one Client candidate"
    gitCandidate rev
      | length rev == 40 && all isHexDigit rev && all (\c -> toLower c == c) rev = Right (GitCommit rev)
      | otherwise = Left "Expected a full lowercase Git commit"
    archiveCandidate path hex = case parseSHA256 hex of
      Just digest | show digest == hex -> Right (Archive path digest)
      _ -> Left "Expected a lowercase archive SHA-256"

releaseVersion :: String
releaseVersion = "0.1.0.0"

data Release = Release String SHA256 SHA256

apiRelease, clientRelease :: Release
apiRelease = Release "sec-edgar-api"
  (pin "7a48265db0a9e1fa432a58925b8cb22d69418c79848a031af5cd3854f4d9904f")
  (pin "c9629846fba6ed805027540cdc5dc6820f04ad7e3c1740da30824c30b0bf351b")
clientRelease = Release "sec-edgar-client"
  (pin "5afaf652d9fdf69831f6c9ba45e579044671cf1d38e7723d6c74c7b685ab3976")
  (pin "3de707a123e699a3be1732236c4b572f7a4d0fe025270c76da5068d577bca416")

pin :: String -> SHA256
pin hex = maybe (error ("Invalid release pin: " ++ hex)) id (parseSHA256 hex)

gitUrl :: String -> String
gitUrl name = "https://github.com/black-belt-badger/" ++ name ++ ".git"

checkPlan :: FilePath -> Plan -> Maybe Candidate -> Maybe Candidate -> IO [String]
checkPlan cwd plan apiCandidate clientCandidate = do
  let target name component = either fail pure (select plan name component)
  (app, mainExe) <- target "filing-replay" "exe:filing-replay"
  (api, _) <- target "sec-edgar-api" "lib"
  (public, clientLibrary) <- target "sec-edgar-client" "lib"
  (private, clientInternal) <- target "sec-edgar-client" "lib:client-internal"
  void (verifyOrigin app (packageVersion app) (FromCheckout cwd))
  require "Expected both public libraries in filing-replay and no direct private dependency"
    (Set.fromList [unitId api, unitId public] `Set.isSubsetOf` depends mainExe
      && Set.notMember (unitId private) (depends mainExe))
  require "Expected the Client to use the same API as filing-replay"
    (Set.member (unitId private) (depends clientLibrary) && Set.member (unitId api) (depends clientInternal))
  require "Client components have different origins or versions"
    (packageVersion private == packageVersion public && origin private == origin public)
  sequence [checkSource apiRelease apiCandidate api, checkSource clientRelease clientCandidate public]

require :: String -> Bool -> IO ()
require message ok = unless ok (fail message)

checkSource :: Release -> Maybe Candidate -> Unit -> IO String
checkSource (Release name archive descriptor) candidate unit = do
  expected <- case candidate of
    Just (GitCommit rev) -> pure (FromGit (gitUrl name) rev)
    Just (Archive path digest) -> pure (FromArchive path digest)
    Nothing -> case origin unit of
      -- The shared decoder accepts only the two signed Hackage URIs.
      Hackage uri _ _ -> pure (FromHackage uri archive descriptor)
      _ -> fail (name ++ ": expected the signed Hackage index")
  verified <- verifyOrigin unit releaseVersion expected
  (source, digest) <- case verified of
    Hackage _ digest _ -> pure ("secure-repo hackage.haskell.org (repo-tar)", digest)
    Git _ rev digest -> pure ("git " ++ rev, digest)
    LocalTar _ digest -> pure ("local-tar", digest)
    _ -> fail (name ++ ": expected a distributable library source")
  pure (unwords [packageName unit, releaseVersion, source, "SHA256", show digest])

selfTest :: IO ()
selfTest = do
  cwd <- getCurrentDirectory
  temp <- getTemporaryDirectory
  bracket (mkdtemp (temp </> "filing-plan-")) removePathForcibly $ \work -> do
    let archive = work </> "candidate.tar.gz"
        alternate = work </> "same-bytes.tar.gz"
        bytes = "candidate"
        wanted = sha256 bytes
        candidate = Just (Archive archive wanted)
        rev = replicate 40 'a'
        signed = hackageSource "secure-repo" apiRelease
        local = sourceWithDigest (object ["type" .= ("local-tar" :: String), "path" .= archive]) wanted
        git = sourceWithDigest (object
          ["type" .= ("source-repo" :: String), "source-repo" .= object
            ["type" .= ("git" :: String), "location" .= gitUrl "sec-edgar-api", "tag" .= rev]]) wanted
        project appDeps privateDeps apiSource extra = fixture cwd appDeps privateDeps apiSource extra
        ordinary source = project ["api", "client"] ["api"] source []
        check rows api = do
          plan <- either fail pure (decodePlan rows)
          void (checkPlan cwd plan api Nothing)
    check (ordinary signed) Nothing
    reject "secure Hackage origin" (check (ordinary (hackageSource "remote-repo" apiRelease)) Nothing)
    reject "same API as filing-replay" (check (project ["api", "client"] [] signed []) Nothing)
    reject "same API as filing-replay" $
      check (project ["api", "client"] ["other"] signed
        [unitRow "other" "other-api" "lib" [] signed]) Nothing
    reject "no direct private dependency" (check (project ["api", "client", "private"] ["api"] signed []) Nothing)
    reject "ambiguous sec-edgar-api lib" $
      check (project ["api", "client"] ["api"] signed
        [unitRow "second-api" "sec-edgar-api" "lib" [] signed]) Nothing
    let Release name archivePin _ = apiRelease
        differentRevision = hackageSource "secure-repo" (Release name archivePin wanted)
    reject "descriptor digest" (check (ordinary differentRevision) Nothing)
    Bytes.writeFile archive bytes
    copyFile archive alternate
    reject "unexpected source type" (check (ordinary signed) candidate)
    check (ordinary local) candidate
    reject "signed Hackage index" (check (ordinary local) Nothing)
    reject "source digest" (check (ordinary local) (Just (Archive archive archivePin)))
    reject "canonical path" (check (ordinary local) (Just (Archive alternate wanted)))
    Bytes.writeFile archive "replacement"
    reject "file digest" (check (ordinary local) candidate)
    check (ordinary git) (Just (GitCommit rev))
    reject "Git revision" (check (ordinary git) (Just (GitCommit (replicate 40 'b'))))
  putStrLn "Filing plan accepted the intended sources and rejected substitutions"

reject :: String -> IO () -> IO ()
reject reason action = do
  result <- tryIOError action
  case result of
    Left err | reason `isInfixOf` ioeGetErrorString err -> pure ()
    Left err -> fail ("Expected " ++ reason ++ ", got " ++ ioeGetErrorString err)
    Right () -> fail ("Accepted a substitution for " ++ reason)

fixture :: FilePath -> [String] -> [String] -> [Pair] -> [Value] -> Bytes.ByteString
fixture cwd appDeps privateDeps apiSource extra = Lazy.toStrict (encode (object
  [ "cabal-version" .= ("3.16.1.0" :: String), "compiler-id" .= ("ghc-9.10.3" :: String)
  , "compiler-abi" .= ("test" :: String), "arch" .= ("x86_64" :: String), "os" .= ("linux" :: String)
  , "install-plan" .=
      ([ unitRow "app" "filing-replay" "exe:filing-replay" appDeps
          ["pkg-src" .= object ["type" .= ("local" :: String), "path" .= cwd]]
       , unitRow "api" "sec-edgar-api" "lib" [] apiSource
       , unitRow "client" "sec-edgar-client" "lib" ["private"] signed
       , unitRow "private" "sec-edgar-client" "lib:client-internal" privateDeps signed
       ] ++ extra)
  ]))
  where
    signed = hackageSource "secure-repo" clientRelease

unitRow :: String -> String -> String -> [String] -> [Pair] -> Value
unitRow ident name part dependencies source = object
  ([ "id" .= ident, "pkg-name" .= name, "pkg-version" .= releaseVersion
   , "type" .= ("configured" :: String), "style" .= ("local" :: String)
   , "component-name" .= part, "depends" .= dependencies, "exe-depends" .= ([] :: [String])
   ] ++ source)

hackageSource :: String -> Release -> [Pair]
hackageSource repository (Release _ archive descriptor) =
  ("pkg-cabal-sha256" .= show descriptor) : sourceWithDigest (object
    ["type" .= ("repo-tar" :: String), "repo" .= object
      ["type" .= repository, "uri" .= ("https://hackage.haskell.org/" :: String)]]) archive

sourceWithDigest :: Value -> SHA256 -> [Pair]
sourceWithDigest source digest = ["pkg-src" .= source, "pkg-src-sha256" .= show digest]
