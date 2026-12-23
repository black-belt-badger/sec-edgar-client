"""Verify actual input consumption through both ReviewArchive entry points on Linux."""

import argparse
import gzip
import hashlib
import os
from pathlib import Path
import re
import select
import shutil
import subprocess
from tempfile import TemporaryDirectory
import time

LIMIT = 33 * 1024 * 1024
TAIL = bytes(range(1, 128))
TIMEOUT = 60


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def at_limit(archive, target):
    # Grow a valid source archive with an empty gzip member. Its comment adds
    # compressed bytes while leaving the expanded TAR and all entries intact.
    empty = gzip.compress(b"", mtime=0)
    padding = LIMIT - archive.stat().st_size - len(empty) - 1
    require(padding >= 0, "source archive leaves no room for the empty gzip member")
    with archive.open("rb") as original, target.open("wb") as stream:
        shutil.copyfileobj(original, stream)
        stream.write(empty[:3] + b"\x10" + empty[4:10])
        stream.write(b"a" * padding)
        stream.write(b"\0" + empty[10:])
    require(target.stat().st_size == LIMIT, "incorrect exact-limit fixture size")


def feed_fifo(command, fifo, boundary, tail, env, root):
    # A spare read end keeps the pipe alive so the parent can measure unread
    # bytes after ReviewArchive closes its end. Deposit the 127-byte tail in
    # one write (smaller than PIPE_BUF), then keep the writer open until exit.
    os.mkfifo(fifo)
    fd = os.open(fifo, os.O_RDWR | os.O_NONBLOCK)
    try:
        deadline = time.monotonic() + TIMEOUT
        with subprocess.Popen(command, env=env, cwd=root, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, encoding="utf-8") as child:
            try:
                def feed(chunk):
                    view = memoryview(chunk)
                    while view:
                        remaining = deadline - time.monotonic()
                        require(remaining > 0 and select.select([], [fd], [], max(0, remaining))[1],
                                "timed out feeding ReviewArchive FIFO")
                        view = view[os.write(fd, view):]

                with boundary.open("rb") as stream:
                    for chunk in iter(lambda: stream.read(4096), b""):
                        feed(chunk)
                feed(tail)
                _, errors = child.communicate(timeout=max(0, deadline - time.monotonic()))
            finally:
                if child.poll() is None:
                    child.kill()
                    child.wait()
        unread = b""
        while True:
            try:
                unread += os.read(fd, 4096)
            except BlockingIOError:
                break
        return child.returncode, errors, unread
    finally:
        os.close(fd)


def measure_regular(command, source, probe, env, root):
    measured_env = dict(env, LD_PRELOAD=str(probe), MEASURE_READ_PATH=str(source))
    result = subprocess.run(command, env=measured_env, cwd=root,
                            capture_output=True, encoding="utf-8", timeout=TIMEOUT)
    read = re.findall(r"^Source read bytes: (\d+)$", result.stderr, re.MULTILINE)
    unread = re.findall(r"^Unread source bytes at close: (\d+)$", result.stderr, re.MULTILINE)
    require(len(read) == len(unread) == 1, f"missing or ambiguous source measurements: {result.stderr}")
    return result, int(read[0]), int(unread[0])


def run(args, work):
    boundary = work / "boundary.gz"
    at_limit(args.archive, boundary)
    oversized = work / "oversized.gz"
    shutil.copyfile(boundary, oversized)
    with oversized.open("ab") as stream:
        stream.write(TAIL)
    boundary_digest = digest(boundary)
    oversized_digest = digest(oversized)
    probe = work / "archive-io-count.so"
    subprocess.run(["cc", "-Wall", "-Wextra", "-Werror", "-fPIC", "-shared",
                    Path(__file__).with_name("archive-io-count.c"), "-o", probe, "-ldl"],
                   check=True, timeout=TIMEOUT)
    files = [line.removeprefix("./") for line in args.inventory.read_text(encoding="utf-8").splitlines()]
    inventory = work / "files.txt"
    inventory.write_text("".join(f"{file}\n" for file in files), encoding="utf-8")
    env = dict(os.environ, TMPDIR=str(work))
    modes = ("direct", "private-copy")

    def command(mode, source, checksum, stage):
        if mode == "direct":
            return [args.review, "--check-source", args.root, args.top, inventory, source, stage]
        return [args.review, source, checksum, stage]

    def run_review(mode, source, checksum, stage):
        return subprocess.run(command(mode, source, checksum, stage), env=env, cwd=args.root,
                              capture_output=True, encoding="utf-8", timeout=TIMEOUT)

    def no_private_copy():
        require(not list(work.glob("edgar-review.*")), "private review directory leaked")

    mismatches = 0
    for mode in modes:
        stage = work / f"{mode}-accepted"
        result, read, unread = measure_regular(
            command(mode, boundary, boundary_digest, stage), boundary, probe, env, args.root)
        require(result.returncode == 0, f"{mode}: exact-limit archive refused: {result.stderr}")
        require(all((stage / args.top / file).read_bytes() == (args.root / file).read_bytes()
                    for file in files), f"{mode}: staged source bytes differ")
        no_private_copy()
        exact = read == LIMIT and unread == 0
        mismatches += not exact
        print(f"{mode} regular exact: staged byte-identical contents; read {read} bytes, "
              f"left {unread} unread; {'PASS' if exact else 'MISMATCH'}", flush=True)

        stage = work / f"{mode}-regular-refused"
        result, read, unread = measure_regular(
            command(mode, oversized, oversized_digest, stage), oversized, probe, env, args.root)
        require(result.returncode != 0 and "Oversized compressed archive" in result.stderr
                and not stage.exists(), f"{mode}: incorrect regular-file over-limit outcome: {result.stderr}")
        no_private_copy()
        bounded = read <= LIMIT + 1 and unread >= len(TAIL) - 1
        mismatches += not bounded
        print(f"{mode} regular oversized: refused; read {read} bytes, "
              f"left {unread} unread; {'PASS' if bounded else 'MISMATCH'}", flush=True)

        fifo = work / f"{mode}.fifo"
        stage = work / f"{mode}-refused"
        rc, errors, rejected = feed_fifo(
            command(mode, fifo, oversized_digest, stage), fifo, boundary, TAIL, env, args.root)
        require(rc != 0 and "Oversized compressed archive" in errors and not stage.exists(),
                f"{mode}: incorrect over-limit outcome: {errors}")
        no_private_copy()
        match = rejected == TAIL[1:]
        mismatches += not match
        print(f"{mode} FIFO oversized: refused; read {LIMIT + len(TAIL) - len(rejected)} bytes, "
              f"left {len(rejected)} unread; {'PASS' if match else 'MISMATCH'}", flush=True)

        existing = work / f"{mode}-existing"
        existing.mkdir()
        sentinel = existing / "keep"
        sentinel.write_bytes(b"keep")
        result = run_review(mode, boundary, boundary_digest, existing)
        require(result.returncode != 0 and "already exists" in result.stderr
                and sentinel.read_bytes() == b"keep", f"{mode}: existing destination: {result.stderr}")
        no_private_copy()

    stage = work / "wrong-digest"
    result = run_review("private-copy", boundary, "0" * 64, stage)
    require(result.returncode != 0 and "does not match the recorded digest" in result.stderr
            and not stage.exists(), f"wrong digest: {result.stderr}")
    no_private_copy()
    print(f"9 cases completed, {mismatches} I/O budget mismatches", flush=True)
    return int(mismatches != 0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("review", type=Path, help="compiled ci/ReviewArchive.hs")
    parser.add_argument("root", type=Path, help="package checkout or source extract")
    parser.add_argument("top", help="top-level directory in the Cabal source archive")
    parser.add_argument("inventory", type=Path, help="cabal sdist --list-only output")
    parser.add_argument("archive", type=Path, help="Cabal-produced source archive")
    args = parser.parse_args()
    args.review = args.review.resolve()
    args.root = args.root.resolve()
    args.inventory = args.inventory.resolve()
    args.archive = args.archive.resolve()

    # Each parent supplies its own mode and group, just like local review.
    with TemporaryDirectory(prefix="edgar-read-check-") as work:
        return run(args, Path(work))


if __name__ == "__main__":
    raise SystemExit(main())
