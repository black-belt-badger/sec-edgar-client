# Build a downstream Cabal application

## Run the signed Hackage releases

This historical replay uses sec-edgar-api and sec-edgar-client 0.1.0.0
from the signed index. The [release record](https://github.com/black-belt-badger/sec-edgar-client/issues/5#issuecomment-8006982014)
identifies the Client source at [v0.1.0.0](https://github.com/black-belt-badger/sec-edgar-client/tree/v0.1.0.0).
The [application](../examples/downstream/Main.hs) imports only the public
`SEC.Edgar`, `SEC.Edgar.Operations` and `SEC.Edgar.Client` modules.

With GHC 9.10.3, cabal-install 3.16.1.0 and the
[system prerequisites](../CONTRIBUTING.md#build-prerequisites), run the
following in a shell. Only setup and building need network access. The
published Client supplies the example and recordings. The new project
contains just the application, with the [manifest](../examples/downstream/filing-replay.cabal)
pinning both library versions. Copy only the dependency constraints from
the shipped Git project so neither source override is active.

```sh
release_dir="$(mktemp -d)"
(
  set -eu
  cd "$release_dir"
  cabal update
  cabal get sec-edgar-client-0.1.0.0
)
client="$release_dir/sec-edgar-client-0.1.0.0"
filing_index="2026-12-23T20:56:35Z"

new_filing_project() (
  set -eu
  cd "$1"
  cp "$client/examples/downstream/Main.hs" "$client/examples/downstream/filing-replay.cabal" .
  {
    echo 'packages: .'
    echo 'active-repositories: hackage.haskell.org'
    printf 'index-state: %s\n' "$filing_index"
    sed -n '/^constraints:/,$p' "$client/examples/downstream/cabal.project.git"
  } > cabal.project
)

run_filing_project() (
  set -eu
  cd "$1"
  fixtures="$client/examples/responses"
  cabal build filing-replay
  cabal run --offline filing-replay -- \
    "$fixtures/recent-eight-k.json" "$fixtures/primary-eight-k.htm" "$fixtures/submissions.json"
  cabal exec --offline -- runghc -i "$client/ci/Consumer.hs" "$fixtures/company_tickers.json"
)

indexed="$(mktemp -d)"
new_filing_project "$indexed" && run_filing_project "$indexed"
```

Look for these results after the build.

```text
Read 137 fixture bytes
No readable 8-K
Recorded HTTP 503
Missing primary document: no archive request
Installed EDGAR libraries resolved SBUX and rejected a missing User-Agent offline
```

The example interprets recorded submissions with `interpretResponse`, matches
the selected URL to the local HTML and checks an unsuccessful submissions
response. It calls `Client.readPrimaryDocument` for a filing without a URL.
The [consumer](../ci/Consumer.hs) checks both libraries again. Neither program
contacts the SEC. The [packaged walkthrough](read-filing.md) separately
exercises the Client send path with an injected transport and an archive
403. See [live setup](live-setup.md) for opt-in HTTPS use.

## Verify the selected libraries

Keep the shell variables above. From the root of **this revision** of the
Client checkout or its unpacked source distribution, run the
[plan checker](../ci/check-filing-plan) with GHC 9.10.3 and Stack 3.11.1.
Its [tools plan](../ci/filing-plan/stack.yaml) supplies the pinned Cabal plan reader.
The first invocation can download and build it. The published 0.1.0.0 archive predates this checker.

```sh
checker="$PWD/ci/check-filing-plan"
(cd "$indexed" && bash "$checker")
```

The checker reads `dist-newstyle/cache/plan.json` in the project just run.
It follows the public library IDs used by `filing-replay`, checks that the
Client uses the same API and verifies both Client components. For the
release, the checker verifies the pinned archive and Cabal descriptor
digests selected by the signed index snapshot. Expect these archive digests.

| Package | Source | SHA-256 |
| --- | --- | --- |
| sec-edgar-api 0.1.0.0 | Hackage `secure-repo`, `repo-tar` | `7a48265db0a9e1fa432a58925b8cb22d69418c79848a031af5cd3854f4d9904f` |
| sec-edgar-client 0.1.0.0 | Hackage `secure-repo`, `repo-tar` | `5afaf652d9fdf69831f6c9ba45e579044671cf1d38e7723d6c74c7b685ab3976` |

Record the project index state, compiler, checker output
and replay results together. A plan alone only shows the selection. A
matching version or successful replay alone cannot establish the source.
Keep full plans, local paths and identifying headers out of public evidence.

## Replay history from the development archive

For the original 0.1.0.0 development rehearsal, start from the [reviewed Client extract](../CONTRIBUTING.md#review-a-source-archive)
for [#30](https://github.com/black-belt-badger/sec-edgar-client/issues/30) and
run `runghc scripts/Tutorials.hs` at its root. The [history lesson](filing-history.md)
shows the expected GETs, rows and two failed reads. Use the bundled Stack
plan and lock. This Client needs API
[`8add567aad7d500335524f9a0f35ea761e9e9bc7`](https://github.com/black-belt-badger/sec-edgar-api/tree/8add567aad7d500335524f9a0f35ea761e9e9bc7).
Both source versions still say 0.1.0.0. The indexed pair above supports
the earlier 8-K example and lacks the history operations.

## Check candidate archives

Start a fresh project per combination. Set `client` to the absolute path of
the [reviewed Client extract](../CONTRIBUTING.md#review-a-source-archive)
for the example and fixtures. Set `api_tar` and `client_tar` to the approved
source archive paths and `api_sha` and `client_sha` to the **independently
recorded** SHA-256 values. Use the same functions and checker as above.

```sh
(
  set -eu
  pair="$(mktemp -d)"
  new_filing_project "$pair"
  cp "$api_tar" "$pair/api.tar.gz"
  cp "$client_tar" "$pair/client.tar.gz"
  cd "$pair"
  printf '%s  api.tar.gz\n%s  client.tar.gz\n' "$api_sha" "$client_sha" | sha256sum --check
  echo 'packages: api.tar.gz client.tar.gz' >> cabal.project
  run_filing_project "$pair"
  bash "$checker" --api-archive api.tar.gz "$api_sha" --client-archive client.tar.gz "$client_sha"
)
```

For a Client compatible with the signed API, test just the Client
replacement in a fresh directory. The original 0.1.0.0 history rehearsal needed the paired development API.
The published Client 0.1.1.0 supports indexed API 0.1.1.0. Client 0.1.3.0
requires API 0.1.3.0 or later within the 0.1 series for complete submissions.
The commands and checker in this section target the 0.1.0.0 archives. Copy and hash just `client.tar.gz`, list only that archive
on the added `packages` line and pass only
`--client-archive client.tar.gz "$client_sha"`. For an API replacement
alone, use the published Client extract and just the API archive and flag.
Each requested `local-tar` must match the specified path and digest in the
plan and the bytes on disk. An omitted flag requires the indexed release.

Try the following counterexample against the original indexed project.
It must exit nonzero even if the API archive has the same version and bytes.
Discard the evidence if a replacement check falls back to the index.

```sh
(cd "$indexed" && bash "$checker" --api-archive "$api_tar" "$api_sha")
```

## Use the public Git pair for development

The current [Stack plan](../stack.yaml) pins the published API 0.1.3.1 archive. The [Cabal Git example](../examples/downstream/cabal.project.git)
pins both repositories, including an older Client baseline. Neither proves
use of the indexed pair. This checks the earlier 8-K caller. Use the
published fixtures for this baseline and the Git plan from **this revision**
of the Client checkout or unpacked development archive.

```sh
client="$release_dir/sec-edgar-client-0.1.0.0"
(
  set -eu
  git_app="$(mktemp -d)"
  new_filing_project "$git_app"
  cp "$PWD/examples/downstream/cabal.project.git" "$git_app/cabal.project"
  printf 'index-state: %s\n' "$filing_index" >> "$git_app/cabal.project"
  run_filing_project "$git_app"
  cd "$git_app"
  bash "$checker" \
    --api-git 8add567aad7d500335524f9a0f35ea761e9e9bc7 \
    --client-git 58b354eee58c0c5c11260df798d261ce42b13418
)
```

Check a different Git candidate by updating the corresponding project
`tag` and supplying the intended full commit independently to the checker.
Keep the dependency constraints for every route. The floors follow
[HSEC-2026-0007](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0007.html),
[HSEC-2026-0008](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0008.html),
[HSEC-2026-0016](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0016.html),
[HSEC-2026-0018](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0018.html)
and [HSEC-2026-0019](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0019.html).

## Check the 0.1.3.1 pair

Keep the historical project and checker above separate. To test Client
0.1.3.1 before publication, use the reviewed Client tarball and indexed
API 0.1.3.1. Set `client` to the matching unpacked root, `client_tar` to
the absolute archive path and `client_sha` to the reviewed SHA-256.
Start with a signed index covering the [API publication](https://github.com/black-belt-badger/black-belt-badger/issues/167#issuecomment-8280876638)
and prepare dependencies before the offline replay.

```sh
(
  set -eu
  printf '%s  %s\n' "$client_sha" "$client_tar" | sha256sum --check
  work="$(mktemp -d)"
  cd "$work"
  cp "$client/examples/downstream/Main.hs" .
  sed 's/== 0\.1\.0\.0/== 0.1.3.1/g' "$client/examples/downstream/filing-replay.cabal" > filing-replay.cabal
  {
    printf 'packages: . "%s"\n' "$client_tar"
    echo 'active-repositories: hackage.haskell.org'
    echo 'index-state: 2027-01-01T12:10:10Z'
    sed -n '/^constraints:/,$p' "$client/examples/downstream/cabal.project.git"
  } > cabal.project
  cabal build --only-dependencies filing-replay
  cabal build --offline filing-replay
  fixtures="$client/examples/responses"
  "$(cabal list-bin --offline filing-replay)" "$fixtures/recent-eight-k.json" \
    "$fixtures/primary-eight-k.htm" "$fixtures/submissions.json"
  cabal exec --offline -- runghc -i "$client/ci/Consumer.hs" "$fixtures/company_tickers.json"
  printf 'Review %s/dist-newstyle/cache/plan.json\n' "$work"
)
```

Check the four filing results and the SBUX and invalid identity result
shown above. In the actual plan follow the executable's direct public
Client and API unit IDs. The public Client depends on `client-internal`,
which must depend on that same API unit. Both Client units must use the
reviewed `local-tar` path and digest. Reject a same-version substitute.
Require the Hackage secure `repo-tar` for the API, source SHA-256
`d6a1bf163d3430dd5fe39fbec6607d1d80c35ef74b18656a2bd2be2be541e581`
and effective Cabal SHA-256
`385692664dddb99d732fa39ebd38e8cb4c55b677f68614195b955f47a0d73cb0`.
For a published pair use a fresh signed index covering both releases,
list only the application under `packages`, and verify both source and
effective descriptor digests against [the publication record](https://github.com/black-belt-badger/black-belt-badger/issues/167).
