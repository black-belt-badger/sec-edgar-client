"""Verify the public libraries used by filing-replay in a Cabal 3.16 plan."""

import argparse
import hashlib
import json
from pathlib import Path
import re
from tempfile import TemporaryDirectory


VERSION = "0.1.0.0"
RELEASES = {
    "sec-edgar-api": "7a48265db0a9e1fa432a58925b8cb22d69418c79848a031af5cd3854f4d9904f",
    "sec-edgar-client": "5afaf652d9fdf69831f6c9ba45e579044671cf1d38e7723d6c74c7b685ab3976",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_source(unit, expected):
    name = unit["pkg-name"]
    source = unit["pkg-src"]
    digest = unit["pkg-src-sha256"]
    require(unit["pkg-version"] == VERSION, f"{name}: expected {VERSION}")
    require(re.fullmatch("[0-9a-f]{64}", digest), f"{name}: invalid source digest")
    if expected is None:
        repo = source.get("repo", {})
        require(source["type"] == "repo-tar" and repo.get("type") == "secure-repo"
                and repo.get("uri") in ("https://hackage.haskell.org/", "http://hackage.haskell.org/"),
                f"{name}: expected the signed Hackage index")
        require(digest == RELEASES[name], f"{name}: unexpected release digest")
        origin = "secure-repo hackage.haskell.org (repo-tar)"
    elif isinstance(expected, str):
        git = {"type": "git", "location": f"https://github.com/black-belt-badger/{name}.git",
               "tag": expected}
        require(re.fullmatch("[0-9a-f]{40}", expected) and source["type"] == "source-repo"
                and source["source-repo"] == git, f"{name}: expected the specified Git commit")
        origin = f"git {expected}"
    else:
        archive, wanted = expected
        require(source["type"] == "local-tar" and Path(source["path"]).resolve() == Path(archive).resolve(),
                f"{name}: expected the specified local archive")
        with Path(archive).open("rb") as stream:
            require(digest == wanted == hashlib.file_digest(stream, "sha256").hexdigest(),
                    f"{name}: plan, archive and expected digest must agree")
        origin = "local-tar"
    return f"{name} {VERSION} {origin} SHA256 {digest}"


def check_plan(units, api=None, client=None):
    def component(package, target):
        matches = [u for u in units if u["pkg-name"] == package and u.get("component-name") == target]
        require(len(matches) == 1, f"Expected exactly one {package} {target}")
        return matches[0]

    app = component("filing-replay", "exe:filing-replay")
    operations = component("sec-edgar-api", "lib")
    public = component("sec-edgar-client", "lib")
    private = component("sec-edgar-client", "lib:client-internal")
    require(app["pkg-src"]["type"] == "local" and Path(app["pkg-src"]["path"]).resolve() == Path.cwd(),
            "Expected a filing-replay plan from the current project")
    require({operations["id"], public["id"]} <= set(app["depends"])
            and private["id"] not in app["depends"], "Expected both public libraries in filing-replay")
    require(private["id"] in public["depends"] and operations["id"] in private["depends"],
            "Expected the Client to use the same API as filing-replay")
    require(all(private[key] == public[key] for key in ("pkg-version", "pkg-src", "pkg-src-sha256")),
            "Client components have different sources")
    return check_source(operations, api), check_source(public, client)


def self_test():
    def library(package):
        return {"id": package, "pkg-name": package, "pkg-version": VERSION, "component-name": "lib",
                "pkg-src": {"type": "repo-tar", "repo": {"type": "secure-repo",
                                                        "uri": "https://hackage.haskell.org/"}},
                "pkg-src-sha256": RELEASES[package]}

    api = library("sec-edgar-api")
    client = dict(library("sec-edgar-client"), depends=["private"])
    private = dict(client, id="private", depends=[api["id"]])
    private["component-name"] = "lib:client-internal"
    app = {"pkg-name": "filing-replay", "component-name": "exe:filing-replay",
           "pkg-src": {"type": "local", "path": str(Path.cwd())},
           "depends": [api["id"], client["id"]]}
    units = [app, api, client, private]

    def reject(expected):
        try:
            check_plan(units, api=expected)
        except ValueError:
            return
        raise RuntimeError("Accepted a substituted filing dependency")

    check_plan(units)
    api["pkg-src"]["repo"]["type"] = "remote-repo"
    reject(None)
    api["pkg-src"]["repo"]["type"] = "secure-repo"
    private["depends"] = []
    reject(None)
    private["depends"] = [api["id"]]
    with TemporaryDirectory() as work:
        archive = Path(work) / "candidate.tar.gz"
        archive.write_bytes(b"candidate")
        digest = hashlib.sha256(b"candidate").hexdigest()
        expected = (archive, digest)
        reject(expected)  # Same version, silently resolved from the index.
        api["pkg-src"] = {"type": "local-tar", "path": str(archive)}
        api["pkg-src-sha256"] = digest
        check_plan(units, api=expected)
        reject(None)
        reject((archive, RELEASES["sec-edgar-api"]))
        archive.write_bytes(b"replacement")
        reject(expected)
    commit = "a" * 40
    api["pkg-src"] = {"type": "source-repo", "source-repo": {
        "type": "git", "location": "https://github.com/black-belt-badger/sec-edgar-api.git", "tag": commit}}
    check_plan(units, api=commit)
    reject("b" * 40)
    print("Filing plan accepted the intended sources and rejected substitutions")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    for package in ("api", "client"):
        group = parser.add_mutually_exclusive_group()
        group.add_argument(f"--{package}-archive", dest=package, nargs=2, metavar=("FILE", "SHA256"))
        group.add_argument(f"--{package}-git", dest=package, metavar="COMMIT")
    args = parser.parse_args()
    if args.self_test:
        if args.api is not None or args.client is not None:
            parser.error("--self-test cannot verify candidate sources")
        self_test()
        return
    plan = json.loads(Path("dist-newstyle/cache/plan.json").read_bytes())
    for result in check_plan(plan["install-plan"], args.api, args.client):
        print(result)


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, TypeError) as error:
        raise SystemExit(f"Cannot verify filing plan: {error}") from None
