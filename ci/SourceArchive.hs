{-# LANGUAGE InterruptibleFFI #-}

-- Keep this tooling module and SourceArchiveFixtures.hs in sync across the
-- SEC EDGAR API and Client repositories.
module SourceArchive
  ( Archive
  , againstReference
  , againstSource
  , copyArchive
  , fileNames
  , stageArchive
  ) where

import qualified Codec.Compression.Zlib.Internal as Zlib
import Control.Exception (bracket, onException)
import Control.Monad (forM_, unless)
import Data.Bits ((.&.))
import qualified Data.ByteString as Bytes
import qualified Data.ByteString.Char8 as Char8
import qualified Data.ByteString.Internal as ByteString
import Data.Char (digitToInt)
import Data.List (isSuffixOf, unfoldr)
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import Data.Word (Word8)
import Foreign.C.Error (throwErrnoIfMinus1RetryMayBlock)
import Foreign.C.Types (CInt (..), CSize (..))
import Foreign.Ptr (Ptr)
import GHC.Conc (threadWaitRead)
import System.Directory (createDirectoryIfMissing, listDirectory)
import System.FilePath.Posix ((</>), takeDirectory)
import System.IO (IOMode (ReadMode, WriteMode), hClose, openBinaryFile, withBinaryFile)
import System.Posix.Files (getSymbolicLinkStatus, isDirectory, isRegularFile)
import System.Posix.IO (FdOption (CloseOnExec, NonBlockingRead), closeFd, handleToFd, setFdOption)
import System.Posix.Types (CSsize (..), Fd (..))

data Member = Directory | Regular Bytes.ByteString

newtype Archive = Archive (Map.Map FilePath Member)

againstReference :: FilePath -> FilePath -> IO Archive
againstReference reference candidate = do
  Archive expected <- readArchive reference
  actual@(Archive members) <- readArchive candidate
  checkInventory (Map.keysSet expected) (Map.keysSet members)
  forM_ (Map.toList expected) $ \(name, wanted) ->
    case (wanted, Map.lookup name members) of
      (Directory, Just Directory) -> pure ()
      (Regular contents, Just (Regular bytes)) -> do
        require (Bytes.length contents == Bytes.length bytes) ("Archive member size differs: " ++ name)
        require (contents == bytes) ("Archive contents differ: " ++ name)
      _ -> fail ("Archive member type differs: " ++ name)
  pure actual

-- Stack and Cabal can differ in which ancestor directories they record.
-- Derive the permitted directories from the exact list of package files.
againstSource :: FilePath -> FilePath -> [FilePath] -> FilePath -> IO Archive
againstSource root top paths candidate = do
  actual@(Archive members) <- readArchive candidate
  let expected = Set.fromList (map (top </>) paths)
      directories = Set.fromList (concatMap parents (Set.toList expected))
  checkInventory expected (Set.fromList (fileNames actual))
  forM_ (Map.toList members) $ \(name, member) ->
    case member of
      Directory -> require (Set.member name directories) ("Unexpected archive directory: " ++ name)
      Regular bytes -> do
        let source = root </> drop (length top + 1) name
        status <- getSymbolicLinkStatus source
        require (isRegularFile status) ("Expected regular source file: " ++ source)
        contents <- Bytes.readFile source
        require (contents == bytes) ("Archive contents differ: " ++ name)
  pure actual

fileNames :: Archive -> [FilePath]
fileNames (Archive members) = [name | (name, Regular _) <- Map.toList members]

-- The caller owns an empty staging directory. Write the validated bytes
-- directly so compression, path resolution and metadata are interpreted once.
stageArchive :: FilePath -> Archive -> IO [FilePath]
stageArchive destination (Archive members) = do
  status <- getSymbolicLinkStatus destination
  require (isDirectory status) ("Expected archive staging directory: " ++ destination)
  contents <- listDirectory destination
  require (null contents) ("Expected empty archive staging directory: " ++ destination)
  forM_ (Map.toList members) $ \(name, member) -> do
    let path = destination </> name
    case member of
      Directory -> createDirectoryIfMissing True path
      Regular bytes -> do
        createDirectoryIfMissing True (takeDirectory path)
        Bytes.writeFile path bytes
  pure (Map.keys members)

checkInventory :: Set.Set FilePath -> Set.Set FilePath -> IO ()
checkInventory expected actual = do
  let extra = Set.difference actual expected
      missing = Set.difference expected actual
  require (Set.null extra) ("Unexpected archive paths: " ++ show (Set.toList extra))
  require (Set.null missing) ("Missing archive paths: " ++ show (Set.toList missing))

-- Leave headroom for gzip framing and compression overhead above a full TAR.
compressedLimit, expandedLimit, memberLimit, memberCountLimit :: Int
compressedLimit = 33 * 1024 * 1024
expandedLimit = 32 * 1024 * 1024
memberLimit = 16 * 1024 * 1024
memberCountLimit = 128

-- Transfer ownership before reading through the descriptor. Keeping the
-- initial binary open preserves the handle opener's interruption semantics.
withArchiveInput :: FilePath -> (Fd -> IO a) -> IO a
withArchiveInput path use = bracket acquire closeFd $ \fd -> do
  setFdOption fd CloseOnExec True
  setFdOption fd NonBlockingRead True
  use fd
  where
    acquire = do
      input <- openBinaryFile path ReadMode
      handleToFd input `onException` hClose input

foreign import ccall interruptible "read"
  readFd :: CInt -> Ptr Word8 -> CSize -> IO CSsize

-- Read without prefetch. A short read is progress, while zero marks EOF.
-- Wait interruptibly if a pipe or other nonblocking source is temporarily empty.
readCompressedChunk :: Fd -> Int -> IO Bytes.ByteString
readCompressedChunk fd@(Fd raw) remaining = do
  let count = min (32 * 1024) (remaining + 1)
  chunk <- ByteString.createAndTrim count $ \buffer ->
    fromIntegral <$> throwErrnoIfMinus1RetryMayBlock "archive read"
      (readFd raw buffer (fromIntegral count)) (threadWaitRead fd)
  require (Bytes.length chunk <= remaining) "Oversized compressed archive"
  pure chunk

copyArchive :: FilePath -> FilePath -> IO ()
copyArchive source destination =
  withArchiveInput source $ \input ->
    withBinaryFile destination WriteMode $ \output ->
      let copy remaining = do
            chunk <- readCompressedChunk input remaining
            unless (Bytes.null chunk) $ do
              Bytes.hPut output chunk
              copy (remaining - Bytes.length chunk)
      in copy compressedLimit

readArchive :: FilePath -> IO Archive
readArchive path = withArchiveInput path $ \handle -> do
  let params = Zlib.defaultDecompressParams {Zlib.decompressAllMembers = True}
      invalid reason = fail ("Invalid gzip stream: " ++ path ++ ": " ++ reason)
      collect compressed expanded chunks stream = case stream of
        Zlib.DecompressInputRequired supply -> do
          chunk <- readCompressedChunk handle compressed
          supply chunk >>= collect (compressed - Bytes.length chunk) expanded chunks
        Zlib.DecompressOutputAvailable chunk next -> do
          let size = Bytes.length chunk
          require (size <= expanded) "Oversized TAR archive"
          next >>= collect compressed (expanded - size) (chunk : chunks)
        Zlib.DecompressStreamEnd unused
          | Bytes.null unused -> pure (Bytes.concat (reverse chunks))
          | otherwise -> invalid "data after the last gzip member"
        Zlib.DecompressStreamError err -> invalid (show err)
  -- Require gzip framing and check every trailer before interpreting tar.
  bytes <- collect compressedLimit expandedLimit [] (Zlib.decompressIO Zlib.gzipFormat params)
  either fail pure (readTar bytes)

readTar :: Bytes.ByteString -> Either String Archive
readTar = go Map.empty
  where
    go members bytes = do
      let (header, rest) = Bytes.splitAt 512 bytes
      ensure (Bytes.length header == 512) "Missing or incomplete TAR end marker or header"
      if zero header
        then do
          ensure (Bytes.length rest >= 512 && zero (Bytes.take 512 rest)) "Missing or damaged TAR end marker"
          ensure (zero rest) "Unexpected data after TAR end marker"
          ensure (Bytes.length rest `mod` 512 == 0) "Incomplete padding block after TAR end marker"
          ensure (not (Map.null members)) "Empty TAR archive"
          forM_ (Map.keys members) $ \name ->
            forM_ (parents name) $ \parent ->
              case Map.lookup parent members of
                Just (Regular _) -> Left ("Regular archive member is a parent path: " ++ parent)
                _ -> Right ()
          pure (Archive members)
        else do
          let field offset width = Bytes.take width (Bytes.drop offset header)
              kind = Bytes.index header 156
              directory = kind == 53
          ensure (Map.size members < memberCountLimit) "Too many TAR archive members"
          claimed <- octal "checksum" (field 148 8)
          let checksum = Bytes.foldl' (\total byte -> total + fromIntegral byte) (8 * 32)
                (field 0 148 <> Bytes.drop 156 header)
          ensure (claimed == checksum) "Invalid TAR header checksum"
          forM_ [("uid", 108, 8), ("gid", 116, 8),
                 ("mtime", 136, 12)] $ \(label, offset, width) ->
            validateMetadata label (field offset width)
          ensure (kind == 0 || kind == 48 || directory) ("Unexpected TAR member typeflag: " ++ show kind)
          name <- memberPath directory header
          ensure (Map.notMember name members) ("Duplicate archive path: " ++ name)
          mode <- octal "mode" (field 100 8)
          ensure (portableMode directory mode) ("Nonportable TAR mode: " ++ name)
          size <- octal "member size" (field 124 12)
          ensure (size <= toInteger memberLimit) "Oversized TAR member"
          ensure (not directory || size == 0) "TAR directory has data"
          let padded = 512 * ((fromIntegral size + 511) `div` 512)
              (payload, remaining) = Bytes.splitAt padded rest
              (contents, padding) = Bytes.splitAt (fromIntegral size) payload
          ensure (Bytes.length payload == padded) "Truncated TAR member payload"
          ensure (zero padding) "Nonzero TAR member padding"
          go (Map.insert name (if directory then Directory else Regular contents) members) remaining

memberPath :: Bool -> Bytes.ByteString -> Either String FilePath
memberPath directory header = do
  let field offset width = Char8.unpack (Bytes.take width (Bytes.drop offset header))
      magic = field 257 8
  ensure (magic `elem` ["ustar\0\&00", "ustar  \0", replicate 8 '\0']) "Unsupported TAR header format"
  raw <- terminated (field 0 100)
  prefix <- if magic == "ustar\0\&00" then terminated (field 345 155) else pure ""
  let path = if null prefix then raw else prefix ++ "/" ++ raw
      name = if directory && "/" `isSuffixOf` path then take (length path - 1) path else path
      components = unfoldr split (Just name)
  ensure (not (null raw) && all valid components) ("Unsafe archive path: " ++ show path)
  pure name
  where
    terminated field =
      let (name, padding) = break (== '\0') field
      in name <$ ensure (all (== '\0') padding) "Nonzero TAR path padding"
    split Nothing = Nothing
    split (Just path) = case break (== '/') path of
      (name, '/' : rest) -> Just (name, Just rest)
      (name, _) -> Just (name, Nothing)
    valid part = part `notElem` ["", ".", ".."]
      && all (\ch -> ch >= ' ' && ch <= '~' && ch `notElem` "\\:") part

octal :: String -> Bytes.ByteString -> Either String Integer
octal field bytes = do
  let (digits, padding) = span (\ch -> ch >= '0' && ch <= '7') (dropWhile (== ' ') (Char8.unpack bytes))
  ensure (not (null digits) && not (null padding) && all (`elem` " \0") padding)
    ("Invalid TAR octal " ++ field)
  pure (List.foldl' (\n digit -> n * 8 + toInteger (digitToInt digit)) 0 digits)

-- Source files are read as data. Explicit directories must be readable and
-- traversable. Never accept special permission bits or stage any header mode.
portableMode :: Bool -> Integer -> Bool
portableMode directory mode =
  mode <= 0o777 && if directory
    then mode .&. 0o500 == 0o500
    else mode .&. 0o400 == 0o400 && mode .&. 0o111 == 0

-- These header numbers are ignored when staging. Accept blank fields and
-- GNU base-256 metadata, while validating the ordinary octal representation.
validateMetadata :: String -> Bytes.ByteString -> Either String ()
validateMetadata label bytes
  | Bytes.all (`elem` [0, 32]) bytes = pure ()
  | Bytes.take 1 bytes `elem` map Bytes.singleton [128, 255] = pure ()
  | otherwise = () <$ octal label bytes

parents :: FilePath -> [FilePath]
parents = takeWhile (/= ".") . iterate takeDirectory . takeDirectory

zero :: Bytes.ByteString -> Bool
zero = Bytes.all (== 0)

ensure :: Bool -> String -> Either String ()
ensure ok message = unless ok (Left message)

require :: Bool -> String -> IO ()
require ok message = unless ok (fail message)
