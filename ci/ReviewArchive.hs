{-# LANGUAGE CPP #-}

module Main (main) where

import Control.Exception (bracket, bracketOnError)
import Control.Monad (forM_, unless, void)
import SourceArchive (Archive, againstReference, againstSource, copyArchive, stageArchive)
import SourceArchiveFixtures (archiveFixturesWith)
import System.Directory
  ( createDirectory, getTemporaryDirectory, listDirectory
  , removePathForcibly, withCurrentDirectory
  )
import System.Environment (getArgs, lookupEnv, setEnv, unsetEnv)
import System.Exit (die)
import System.FilePath ((</>), takeDirectory)
import System.IO (IOMode (ReadWriteMode), withBinaryFile)
import System.Posix.Files (createNamedPipe)
import System.Posix.Temp (mkdtemp)
import System.Process (callProcess, readProcess)
import System.Timeout (timeout)

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["--self-test"] -> do
      archiveFixturesWith [reviewFixture]
      cancellationFixture
    ["--check-source", root, top, inventory, candidate, destination] -> do
      paths <- lines <$> readFile inventory
      archive <- againstSource root top paths candidate
      void (stage destination archive)
    [candidate, digest, destination] -> review buildReference candidate digest destination >>= mapM_ putStrLn
    _ -> die "Usage: ReviewArchive ARCHIVE SHA256 NEW_STAGING_DIRECTORY (see CONTRIBUTING.md)"

-- Cancel while the writer holds a FIFO open without supplying EOF.
cancellationFixture :: IO ()
cancellationFixture = do
  temporary <- getTemporaryDirectory
  bracket (mkdtemp (temporary </> "archive-cancel.")) removePathForcibly $ \work ->
    bracket (lookupEnv "TMPDIR") (maybe (unsetEnv "TMPDIR") (setEnv "TMPDIR")) $ \_ -> do
      setEnv "TMPDIR" work
      let fifo = work </> "source.fifo"
          destination = work </> "staged"
          direct = againstSource work "package" [] fifo >>= void . stage destination
          private = void (review (const (fail "Unexpected reference build")) fifo (replicate 64 '0') destination)
      createNamedPipe fifo 0o600
      withBinaryFile fifo ReadWriteMode $ \_ ->
        forM_ [direct, private] $ \verify -> do
          result <- timeout 100000 verify
          unless (result == Nothing) (fail "Archive read returned before FIFO cancellation")
          remaining <- listDirectory work
          unless (remaining == ["source.fifo"]) (fail "Cancellation left a staging directory or private copy")
      putStrLn "Archive cancellation fixtures passed"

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
stage destination archive =
  bracketOnError (createDirectory destination) (const (removePathForcibly destination)) $
    \_ -> stageArchive destination archive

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
