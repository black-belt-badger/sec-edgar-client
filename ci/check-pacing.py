"""Compile the pacing model once, then check safety and three required traces."""

import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
from tempfile import TemporaryDirectory
import time

ROOT = Path(__file__).resolve().parents[1]
TOOLS = Path(os.environ.get("QUINT_TOOLS_DIR", ROOT / ".stack-work/pacing-tools"))
QUINT = "0.35.1"
APALACHE = "0.62.4"


def asset(work, repo, version, name, digest):
    cached = TOOLS / name
    target = work / name
    if cached.exists():
        shutil.copyfile(cached, target)
    else:
        url = f"https://github.com/{repo}/releases/download/v{version}/{name}"
        subprocess.run(["curl", "-fsSL", "--retry", "2", "--max-time", "120",
                        "-o", target, url], check=True)
    with target.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
            raise RuntimeError(f"Incorrect SHA-256 for {name}")
    if not cached.exists():
        TOOLS.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(target, cached)
    return target


def compile_model(work):
    quint = asset(work, "quint-co/quint", QUINT, "quint-linux-amd64",
                  "f0fd6a0ce630fe581efb36af075d61a33a1d7070645deaca733d94b7860a6ec5")
    bundle = asset(work, "apalache-mc/apalache", APALACHE, "apalache.tgz",
                   "8ac8488422c30d552735bae11b92a2d014d8e02e8608702acc08f9a2d8a9abb2")
    quint.chmod(0o700)
    dist = work / f"apalache-dist-{APALACHE}"
    dist.mkdir()
    subprocess.run(["tar", "-xzf", bundle, "-C", dist], check=True)
    jar = dist / "apalache/lib/apalache.jar"
    env = dict(os.environ, QUINT_HOME=str(work), APALACHE_JAR=str(jar))
    shutil.copyfile(ROOT / "design/pacing/Pacing.qnt", work / "Pacing.qnt")
    # Keep concurrent runs independent of an existing local Apalache server.
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    subprocess.run([quint, "compile", "Pacing.qnt", "--target=tlaplus", "--out=Pacing.tla",
                    f"--apalache-version={APALACHE}", f"--server-endpoint=localhost:{port}"],
                   cwd=work, env=env, check=True, timeout=90)
    return jar


def check(work, jar, step, invariants, expected_ticks=None):
    config = work / "Pacing.cfg"
    config.write_text(f"INIT init\nNEXT {step}\nINVARIANTS {invariants}\n")
    trace = f"{step}.json"
    print(f"Checking {step} against {invariants}", flush=True)
    result = subprocess.run(
        ["java", "-XX:+UseParallelGC", "-Xmx512m", "-cp", jar, "tlc2.TLC",
         "-workers", "1", "-fp", "0", "-deadlock", "-dumpTrace", "json", trace, "Pacing.tla"],
        cwd=work, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
    log = result.stdout
    coverage = re.search(r"^\d+ states generated, ([1-9]\d*) distinct states found, (\d+) states left on queue\.$",
                         log, re.MULTILINE)
    if not coverage:
        raise RuntimeError(log)
    print(coverage.group())
    if expected_ticks is None:
        if (result.returncode != 0 or "Model checking completed. No error has been found." not in log
                or coverage.groups() != ("154464", "0")):
            raise RuntimeError(log)
        return

    errors = [line for line in log.splitlines() if line.startswith("Error:")]
    if result.returncode != 12 or errors != [f"Error: Invariant {invariants} is violated.",
                                             "Error: The behavior up to this point is:"]:
        raise RuntimeError(log)
    print(f"Expected violation of {invariants} (TLC exit 12)")
    states = [state["s"] for _, state in json.loads((work / trace).read_text())["counterexample"]["state"]]
    for state in states:
        phases = " ".join(call["phase"] for call in state["calls"])
        print(f"  tick {state['now']}  owner {state['owner']}  stamp {state['stamp']:2}  {phases}")
    starts = states[-1]["starts"]
    print("  Starts:", ", ".join(f"{e['host']} at {e['at'] * 62.5:g} ms" for e in starts))
    if [e["at"] for e in starts] != expected_ticks:
        raise RuntimeError(f"Unexpected start times in {trace}")
    if step == "faultyStep":
        second = starts[1]["caller"] - 1
        if not any(len(s["starts"]) == 2 and s["stamp"] == 0 and
                   s["calls"][second]["phase"] == "cancelledFlight" for s in states):
            raise RuntimeError("Missing rollback after in-flight cancellation")


def main():
    start = time.monotonic()
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    dirty = subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT)
    java = subprocess.check_output(["java", "--version"], text=True).splitlines()[0]
    if not re.match(r"\S+ 21[. ]", java):
        raise RuntimeError(f"Expected Java 21, found {java}")
    print(f"Revision {revision}{' (modified)' if dirty else ''}")
    print(f"Quint {QUINT}, Apalache {APALACHE} with bundled TLC, {java}", flush=True)
    with TemporaryDirectory() as directory:
        work = Path(directory)
        jar = compile_model(work)
        check(work, jar, "step", "spaced latestStart startsAgree oneRelease")
        check(work, jar, "step", "noOverlap", [0, 2])
        check(work, jar, "recoveryStep", "noRecovery", [0, 2, 4])
        check(work, jar, "faultyStep", "spaced", [0, 2, 2])
    print(f"All pacing checks passed in {time.monotonic() - start:.1f} s")


if __name__ == "__main__":
    main()
