{-# LANGUAGE CPP #-}

module Main (main) where

import Control.Exception (bracket, onException)
import Control.Monad (unless, void)
import SourceArchive (Archive, againstReference, againstSource, copyArchive, stageArchive)
import SourceArchiveFixtures (archiveFixturesWith)
import System.Directory
  ( createDirectory, getTemporaryDirectory, listDirectory
  , removePathForcibly, withCurrentDirectory
  )
import System.Environment (getArgs)
import System.Exit (die)
import System.FilePath ((</>), takeDirectory)
import System.Posix.Temp (mkdtemp)
import System.Process (callProcess, readProcess)

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["--self-test"] -> archiveFixturesWith [reviewFixture]
    ["--check-source", root, top, inventory, candidate, destination] -> do
      paths <- lines <$> readFile inventory
      archive <- againstSource root top paths candidate
      void (stage destination archive)
    [candidate, digest, destination] -> review buildReference candidate digest destination >>= mapM_ putStrLn
    _ -> die "Usage: ReviewArchive ARCHIVE SHA256 NEW_STAGING_DIRECTORY (see CONTRIBUTING.md)"

reviewFixture :: FilePath -> FilePath -> FilePath -> IO ()
reviewFixture reference candidate destination = do
  digest <- sha256 candidate
  void (review (const (pure reference)) candidate digest destination)

review :: (FilePath -> IO FilePath) -> FilePath -> String -> FilePath -> IO [FilePath]
review referenceFor candidate digest destination = do
  unless (length digest == 64 && all (`elem` ("0123456789abcdef" :: String)) digest) $
    die "Expected a lowercase SHA-256 digest"
  temporary <- getTemporaryDirectory
  bracket (mkdtemp (temporary </> "edgar-review.")) removePathForcibly $ \work -> do
    let copy = work </> "candidate.tar.gz"
    copyArchive candidate copy
    actual <- sha256 copy
    unless (actual == digest) (die "Archive SHA-256 does not match the recorded digest")
    reference <- referenceFor work
    archive <- againstReference reference copy
    stage destination archive

stage :: FilePath -> Archive -> IO [FilePath]
stage destination archive = do
  createDirectory destination
  stageArchive destination archive `onException` removePathForcibly destination

sha256 :: FilePath -> IO String
sha256 path = takeWhile (/= ' ') <$> readProcess "sha256sum" ["--zero", "--", path] ""

buildReference :: FilePath -> IO FilePath
buildReference work = do
  let directory = work </> "reference"
  createDirectory directory
  withCurrentDirectory (takeDirectory __FILE__ </> "..") $
    callProcess "cabal" ["sdist", "--output-directory=" ++ directory]
  archives <- listDirectory directory
  case archives of
    [file] -> pure (directory </> file)
    _ -> die "Expected one Cabal reference archive"
