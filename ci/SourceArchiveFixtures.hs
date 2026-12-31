module SourceArchiveFixtures (archiveFixtures, archiveFixturesWith) where

import qualified Codec.Compression.Zlib as Zlib
import Control.Exception (IOException, bracket, try)
import Control.Monad (forM_, replicateM_, unless, void, when)
import Data.Bits ((.&.), xor)
import qualified Data.ByteString as Bytes
import qualified Data.ByteString.Char8 as Char8
import qualified Data.ByteString.Lazy as Lazy
import Data.List (isInfixOf)
import System.Directory
  ( createDirectory, doesPathExist, getTemporaryDirectory, removePathForcibly )
import System.Exit (ExitCode (ExitSuccess))
import System.FilePath ((</>))
import System.IO (IOMode (AppendMode, WriteMode), withBinaryFile)
import System.Posix.Files (fileMode, getFileStatus, setFileCreationMask)
import System.Posix.Temp (mkdtemp)
import System.Process (CreateProcess (std_out), StdStream (UseHandle), proc, withCreateProcess, waitForProcess)
import Text.Printf (printf)
import Verification.Archive.Source
  ( Archive, Policy (SecEdgar), againstReference, againstSource, stageArchive )

archiveFixtures :: IO ()
archiveFixtures = archiveFixturesWith []

archiveFixturesWith :: [FilePath -> FilePath -> FilePath -> IO ()] -> IO ()
archiveFixturesWith entryPoints = do
  temporary <- getTemporaryDirectory
  bracket (mkdtemp (temporary </> "archive-fixtures.")) removePathForcibly $ \work -> do
    let ref = work </> "reference.tar.gz"
        candidate = work </> "candidate.tar.gz"
        raw = work </> "fixture.tar"
        contents = Char8.pack "checked\n"
        entry = regular "package/README.md" contents
        directory = tarHeader "package/" '5' 0
        members = directory <> entry
        end = Bytes.replicate 1024 0
        block = Bytes.replicate 512 0
        writeTar destination bytes = Bytes.writeFile raw bytes >> compress raw destination
        checkers paths =
          [ stageVerified (againstReference SecEdgar ref)
          , stageVerified (againstSource SecEdgar work "package" paths)
          ] ++ map ($ ref) entryPoints
        verifyAll paths label = forM_ (zip [(1 :: Int)..] (checkers paths)) $ \(index, verify) -> do
          let destination = work </> (label ++ "-" ++ show index)
          verify candidate destination
          actual <- Bytes.readFile (destination </> "package/README.md")
          expected <- Bytes.readFile (work </> "README.md")
          unless (actual == expected) (fail "Valid archive did not stage the expected bytes")
        rejectFor paths label diagnostic = forM_ (checkers paths) $ \verify -> do
          let destination = work </> "rejected"
          result <- try (verify candidate destination)
          case result of
            Left exception
              | diagnostic `isInfixOf` show (exception :: IOException) -> pure ()
              | otherwise -> fail (label ++ ": unexpected error: " ++ show exception)
            Right _ -> fail (label ++ ": accepted malformed archive")
          exists <- doesPathExist destination
          when exists (fail (label ++ ": staged a rejected archive"))
        reject = rejectFor ["README.md"]
    Bytes.writeFile (work </> "README.md") contents
    writeTar ref (members <> end)
    original <- Bytes.readFile ref
    writeTar candidate Bytes.empty
    emptyMember <- Bytes.readFile candidate

    writeTar candidate (end <> block)
    lastMember <- Bytes.readFile candidate
    writeTar candidate members
    firstMember <- Bytes.readFile candidate
    forM_ [("single", original), ("concatenated", firstMember <> lastMember)] $ \(label, valid) -> do
      Bytes.writeFile candidate valid
      verifyAll ["README.md"] label
    -- The same ordinary tar in another compression format must fail before staging.
    Lazy.writeFile candidate (Zlib.compress (Lazy.fromStrict (members <> end)))
    reject "zlib format" "Invalid gzip stream"
    Bytes.writeFile candidate (original <> Char8.pack "\n")
    reject "data after gzip" "Invalid gzip stream"
    forM_
      [ ("gzip checksum", flipByte (Bytes.length original - 8) original)
      , ("gzip size", flipByte (Bytes.length original - 1) original)
      , ("gzip trailer", Bytes.take (Bytes.length original - 8) original)
      , ("later gzip trailer", original <> Bytes.take (Bytes.length emptyMember - 8) emptyMember)
      ] $ \(label, damaged) -> do
        Bytes.writeFile candidate damaged
        reject label "Invalid gzip stream"
    let rawCases =
          [ ("missing TAR end", members, "TAR end marker")
          , ("one TAR end block", members <> block, "TAR end marker")
          , ("damaged second TAR end block", members <> flipByte 512 end, "TAR end marker")
          , ("trailing TAR member", members <> end <> entry, "data after TAR end marker")
          , ("partial TAR padding block", members <> end <> Bytes.singleton 0, "padding block")
          , ("TAR header checksum", flipByte 0 members <> end, "header checksum")
          , ("TAR mode", withChecksum (Bytes.take 100 directory <> Char8.pack "x" <> Bytes.drop 101 directory)
              <> entry <> end, "Invalid TAR octal mode")
          , ("unreadable file", directory <> withMode "0000000" entry <> end, "Nonportable TAR mode")
          , ("executable file", directory <> withMode "0000744" entry <> end, "Nonportable TAR mode")
          , ("special file permissions", directory <> withMode "0004644" entry <> end, "Nonportable TAR mode")
          , ("special directory permissions", withMode "0002755" directory <> entry <> end, "Nonportable TAR mode")
          , ("unreadable directory", withMode "0000311" directory <> entry <> end, "Nonportable TAR mode")
          , ("unsearchable directory", withMode "0000644" directory <> entry <> end, "Nonportable TAR mode")
          , ("truncated TAR payload", directory <> Bytes.take 516 entry, "Truncated TAR member payload")
          , ("nonzero TAR payload padding", directory <> flipByte 520 entry <> end, "TAR member padding")
          , ("duplicate path", members <> entry <> end, "Duplicate archive path")
          , ("unsafe parent", members <> regular "package/../escape" contents <> end, "Unsafe archive path")
          , ("absolute path", members <> regular "/package/extra" contents <> end, "Unsafe archive path")
          , ("file parent", members <> regular "package/README.md/child" contents <> end, "is a parent path")
          , ("link member", members <> tarHeader "package/link" '2' 0 <> end, "member typeflag")
          , ("extra member", members <> regular "package/extra" contents <> end, "Unexpected archive paths")
          , ("missing member", directory <> end, "Missing archive paths")
          , ("changed bytes", directory <> regular "package/README.md" (Char8.pack "changed\n") <> end, "Archive contents differ")
          ]
    forM_ rawCases $ \(label, bytes, diagnostic) -> do
      writeTar candidate bytes
      reject label diagnostic

    let restricted = withMode "0000500" directory <> withMode "0000400" entry <> end
    writeTar ref restricted
    writeTar candidate restricted
    bracket (setFileCreationMask 0o077) setFileCreationMask $ \_ -> do
      -- A fresh directory can inherit setgid from its parent.
      let controlRoot = work </> "fresh-modes"
          controlDir = controlRoot </> "package"
          controlFile = controlDir </> "README.md"
      createDirectory controlRoot
      createDirectory controlDir
      Bytes.writeFile controlFile contents
      directoryMode <- fileMode <$> getFileStatus controlDir
      regularMode <- fileMode <$> getFileStatus controlFile
      verifyAll ["README.md"] "restricted-modes"
      forM_ (zip [(1 :: Int)..] (checkers ["README.md"])) $ \(index, _) -> do
        let packageDir = work </> ("restricted-modes-" ++ show index) </> "package"
        forM_ [(packageDir, directoryMode), (packageDir </> "README.md", regularMode)] $ \(path, wanted) -> do
          mode <- fileMode <$> getFileStatus path
          unless (mode .&. 0o7777 == wanted .&. 0o7777) (fail "Staging did not use fresh file permissions")

    -- Keep the expected boundary independent of the parser's limit.
    let extraPaths = ["file-" ++ show n | n <- [(1 :: Int)..255]]
        withDirectory = directory <> entry <> extraEntries (take 254 extraPaths)
        filesOnly = entry <> extraEntries extraPaths
        extraEntries = Bytes.concat . map (\path -> regular ("package/" ++ path) Bytes.empty)
    forM_ extraPaths $ \path -> Bytes.writeFile (work </> path) Bytes.empty
    writeTar ref (withDirectory <> end)
    writeTar candidate (withDirectory <> end)
    verifyAll ("README.md" : take 254 extraPaths) "256-including-directory"
    writeTar ref (filesOnly <> end)
    writeTar candidate (filesOnly <> end)
    verifyAll ("README.md" : extraPaths) "256-files"
    writeTar candidate (directory <> filesOnly <> end)
    rejectFor ("README.md" : extraPaths) "257-including-directory" "Too many TAR archive members"
    writeTar candidate (filesOnly <> regular "package/overflow" Bytes.empty <> end)
    rejectFor ("README.md" : extraPaths) "257-files" "Too many TAR archive members"

    let edgeMember = Bytes.replicate (16 * 1024 * 1024) 0
        exactMember = directory <> regular "package/README.md" edgeMember <> end
        exactTar = exactMember <> Bytes.replicate (32 * 1024 * 1024 - Bytes.length exactMember) 0
    Bytes.writeFile (work </> "README.md") edgeMember
    writeTar ref exactMember
    writeTar candidate exactTar
    verifyAll ["README.md"] "exact-member-and-expanded-limits"
    writeTar candidate (exactTar <> block)
    reject "expanded TAR over limit" "Oversized TAR archive"
    writeTar candidate (directory <> regular "package/README.md" (edgeMember <> Bytes.singleton 0) <> end)
    reject "TAR member over limit" "Oversized TAR member"

    Bytes.writeFile (work </> "README.md") contents
    Bytes.writeFile ref original
    let compressedLimit = 33 * 1024 * 1024
    forM_ [compressedLimit, compressedLimit + 1] $ \size -> do
      Bytes.writeFile candidate original
      appendEmptyMembers candidate emptyMember (size - Bytes.length original)
      if size == compressedLimit
        then verifyAll ["README.md"] "exact-compressed-limit"
        else reject "compressed gzip over limit" "Oversized compressed archive"
    putStrLn "Archive fixtures passed"

stageVerified :: (FilePath -> IO Archive) -> FilePath -> FilePath -> IO ()
stageVerified verify candidate destination = do
  archive <- verify candidate
  void (stageArchive destination archive)

flipByte :: Int -> Bytes.ByteString -> Bytes.ByteString
flipByte offset bytes =
  Bytes.take offset bytes <> Bytes.singleton (Bytes.index bytes offset `xor` 1) <> Bytes.drop (offset + 1) bytes

regular :: String -> Bytes.ByteString -> Bytes.ByteString
regular name contents =
  tarHeader name '0' size <> contents <> Bytes.replicate ((-size) `mod` 512) 0
  where size = Bytes.length contents

withMode :: String -> Bytes.ByteString -> Bytes.ByteString
withMode mode bytes =
  let (header, payload) = Bytes.splitAt 512 bytes
  in withChecksum (Bytes.take 100 header <> Char8.pack (mode ++ "\0") <> Bytes.drop 108 header) <> payload

tarHeader :: String -> Char -> Int -> Bytes.ByteString
tarHeader name kind size =
  withChecksum (Char8.pack (prefix ++ replicate 8 ' ' ++ suffix))
  where
    prefix = name ++ replicate (100 - length name) '\0'
      ++ (if kind == '5' then "0000755\0" else "0000644\0")
      ++ "0000000\0\&0000000\0" ++ printf "%011o\0" size ++ "00000000000\0"
    suffix = [kind] ++ replicate 100 '\0' ++ "ustar\0\&00" ++ replicate 247 '\0'

withChecksum :: Bytes.ByteString -> Bytes.ByteString
withChecksum header = prefix <> Char8.pack (printf "%06o\0 " checksum) <> suffix
  where
    prefix = Bytes.take 148 header
    suffix = Bytes.drop 156 header
    checksum = Bytes.foldl' (\n byte -> n + fromIntegral byte) (8 * 32 :: Int) (prefix <> suffix)

compress :: FilePath -> FilePath -> IO ()
compress input output = withBinaryFile output WriteMode $ \handle ->
  withCreateProcess (proc "gzip" ["-nc", "--", input]) {std_out = UseHandle handle} $ \_ _ _ child -> do
    exit <- waitForProcess child
    unless (exit == ExitSuccess) (fail "Could not compress archive fixture")

-- A gzip FEXTRA field grows the input without growing the expanded TAR.
-- Use empty members with valid trailers and a length-prefixed extra subfield.
appendEmptyMembers :: FilePath -> Bytes.ByteString -> Int -> IO ()
appendEmptyMembers path emptyMember bytes = withBinaryFile path AppendMode $ \handle -> do
  let chunkSize = 32 * 1024
      (chunks, rest) = bytes `divMod` chunkSize
      member size =
        let payload = size - Bytes.length emptyMember - 6
            lengthField n = Bytes.pack [fromIntegral n, fromIntegral (n `div` 256)]
        in Bytes.take 3 emptyMember <> Bytes.singleton 4 <> Bytes.take 6 (Bytes.drop 4 emptyMember)
          <> lengthField (payload + 4) <> Char8.pack "ED" <> lengthField payload
          <> Bytes.replicate payload 0 <> Bytes.drop 10 emptyMember
  replicateM_ (chunks - 1) (Bytes.hPut handle (member chunkSize))
  Bytes.hPut handle (member (chunkSize + rest))
