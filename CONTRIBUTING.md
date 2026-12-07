# Contributing to sec-edgar-client

Discuss substantial changes in the owning issue and define an observable
acceptance check before implementation. Keep request preparation and
decoding in `sec-edgar-api`. Exercise public client behavior through the
[tutorial examples](manual/README.md) and Hspec with recorded responses
and injected transport and time. Keep automated tests offline with
respect to the SEC. Preserve [fixture provenance](examples/responses/README.md)
and keep credentials and personal contact information out of fixtures and
logs. Use the [security policy](SECURITY.md) for private reporting.

## Verify and reproduce CI

Install the tools in the [verification guide](README.md#verify) and arrange
[individual Git access to the pinned API](README.md#access-the-pinned-api).
Edit `package.yaml` and regenerate `sec-edgar-client.cabal` with
`hpack --force` using Hpack 0.39.6.

```sh
runghc ci/Verify.hs
runghc scripts/Tutorials.hs
```

The verifier builds with warnings as errors, runs the seeded Hspec suite
in the checkout and in both source archives, builds Haddock, and runs an
installed-package consumer and the offline tutorials from each archive.
The command `runghc scripts/Verify.hs` remains available for existing
automation and accepts the same optional compiler version.

For a CI failure, reproduce the [compiler plan](README.md#verify) and
the exact SHA selected by the job. CI verifies the PR head and proposed
merge on all six Linux compilers. Push and manual jobs check the
triggering revision. Record the SHA, compiler, archive digests and
verification results in the pull request. Check both the head and
proposed merge before integration.

## Review a source archive

Use the reviewed checkout on Linux with GHC 9.10.3, Stack 3.11.1,
cabal-install 3.16.1.0, GNU gzip and GNU coreutils on `PATH`, and system zlib
development headers (`zlib1g-dev` on Debian and Ubuntu).

```sh
review_dir="$(mktemp -d)"
cabal sdist --output-directory="$review_dir"
sha256sum "$review_dir/sec-edgar-client-0.1.0.0.tar.gz"
```

Set `archive` to the artifact under review and `expected_sha256` to its
recorded lowercase digest. Set `review_dir` to an existing scratch directory
with room for the archive. From the same checkout, run this rehearsal.

```sh
(
  set -eu
  stack --system-ghc --no-install-ghc --lock-file error-on-write \
    exec --package zlib -- runghc -package=zlib -ici ci/ReviewArchive.hs \
    "$archive" "$expected_sha256" "$review_dir/source"
  cd "$review_dir/source/sec-edgar-client-0.1.0.0"
  stack --system-ghc --no-install-ghc --lock-file error-on-write \
    test --run-tests --rerun-tests --ghc-options="-Wall -Wcompat -Werror" \
    --test-arguments=--seed=9124 --haddock --no-haddock-deps \
    --no-haddock-hyperlink-source
  # The consumer below uses the archive build and its locked dependencies.
  mkdir -p .stack-work/consumer
  cat > .stack-work/consumer/Main.hs <<'HASKELL'
{-# LANGUAGE OverloadedStrings #-}
import qualified SEC.Edgar.Client as Client

main :: IO ()
main = do
  result <- Client.newClient "Example Reviewer review@example.invalid"
  case result of
    Left err -> fail (show err)
    Right _ -> putStrLn "EDGAR client constructed"
HASKELL
  installed_db="$(stack --system-ghc --no-install-ghc --lock-file error-on-write path --local-pkg-db)"
  client_unit="$(ghc-pkg --no-user-package-db --package-db="$installed_db" field sec-edgar-client id --simple-output)"
  stack --system-ghc --no-install-ghc --lock-file error-on-write exec -- \
    ghc --make -i -hide-all-packages -Wall -Werror -package base \
    -package-id "$client_unit" -outputdir .stack-work/consumer \
    -o .stack-work/consumer/check-client .stack-work/consumer/Main.hs
  .stack-work/consumer/check-client
  runghc scripts/Tutorials.hs
)
```

The verifier checks a private copy against the recorded digest and a fresh
Cabal reference. It uses the Stack snapshot's zlib package to validate gzip
framing and every member's trailer through end of input. It checks tar
checksums, both tar end blocks and zero padding, and compares exact paths,
types and regular file bytes. It creates the staging directory after
verification and writes the checked contents. The installed-package consumer prints
`EDGAR client constructed`. The tutorials replay the bundled responses.

Pass `--self-test` in place of the three archive arguments to run the archive
fixtures. The full verifier also runs these fixtures. They use GNU gzip
to produce gzip inputs and GNU coreutils for the digest check. The API and client
maintain identical local tooling so review works from either checkout and
its Cabal archive. When changing `SourceArchive.hs` or
`SourceArchiveFixtures.hs`, replay the fixtures in each package that carries
a copy, including the Ollama packages.

The previous command path, `scripts/ReviewArchive.hs`, also forwards the
same arguments when invoked through Stack with zlib available.

Tags, uploads and publication require separate maintainer approval.
See the [package boundaries](design/architecture.md) for component responsibilities.
