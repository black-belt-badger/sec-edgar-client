# Build a downstream Cabal application

This standalone application uses the public `SEC.Edgar`,
`SEC.Edgar.Operations` and `SEC.Edgar.Client` modules. Use GHC and Cabal
from the [build prerequisites](../CONTRIBUTING.md#build-prerequisites).
The complete source is [Main.hs](../examples/downstream/Main.hs) and its
[package manifest](../examples/downstream/filing-replay.cabal).

## Use the public Git pair

Run this from the root of a Client checkout or unpacked source archive. It
creates a separate Cabal project and supplies three bundled files as inputs.
On the first run, `cabal update` downloads the Hackage package index so
Cabal can resolve dependencies of the pinned packages.

```sh
source_dir="$PWD"
app_dir="$(mktemp -d)"
cp "$source_dir/examples/downstream/Main.hs" \
   "$source_dir/examples/downstream/filing-replay.cabal" "$app_dir"
cp "$source_dir/examples/downstream/cabal.project.git" "$app_dir/cabal.project"
(
  cd "$app_dir" &&
  cabal update &&
  cabal run filing-replay -- \
    "$source_dir/examples/responses/recent-eight-k.json" \
    "$source_dir/examples/responses/primary-eight-k.htm" \
    "$source_dir/examples/responses/submissions.json"
)
```

The [project file](../examples/downstream/cabal.project.git) builds the
public Client baseline `7464fb8366f0f94af82d319667646ec65ef9d1ad` with
API `5fb540bb558b923f6df2f5a29f87457e69fd9c70`. Cabal first downloads
sources and dependencies. These immutable commits provide the public Git
walkthrough, including the Client gzip fix. Use the actual candidate archives
for release verification. The executable makes no SEC requests.

```text
Read 137 fixture bytes
No readable 8-K
Recorded HTTP 503
Missing primary document: no archive request
```

The application supplies the submissions status and bytes directly to
`interpretResponse`. It matches the selected URL to the local HTML body,
and exercises an unsuccessful submissions response with a recorded
status and a synthetic HTML error body. It also calls the public
`Client.readPrimaryDocument` on a filing with an empty primary document.
The [packaged walkthrough](read-filing.md) exercises the actual Client
send path through the injected test transport, including an archive-side
403. Applications can use the [live constructor](live-setup.md) to run
the same workflow over HTTPS.

## Use candidate archives or indexed packages

For [candidate review](../CONTRIBUTING.md#track-candidate-and-publication),
set up the application directory as above, including the project file.
Copy the API and Client source archives into that directory.
In `cabal.project`, remove both `source-repository-package` blocks and
replace the `packages` line with this one. Keep the project's dependency
constraints. They also protect runs against the public Git pair, whose package
manifests predate these floors. See
[HSEC-2026-0007](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0007.html),
[HSEC-2026-0008](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0008.html),
[HSEC-2026-0016](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0016.html),
[HSEC-2026-0018](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0018.html)
and [HSEC-2026-0019](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0019.html).

```cabal
packages: . sec-edgar-api-0.1.0.0.tar.gz sec-edgar-client-0.1.0.0.tar.gz
```

Run `cabal update` in the application directory before the first
`cabal run filing-replay` there. The archives supply the two EDGAR packages
and Cabal still needs the index for their dependencies. Repeat the
`cabal run` invocation above with the same fixture paths.

After the API is indexed, remove its archive from the `packages` line
and retest with the same Client archive. After both packages are indexed,
use `packages: .` and repeat `cabal update` and `cabal run`.
The application's `build-depends` selects `0.1.0.0` of both libraries.
Use the fixtures from the matching Client source archive.
