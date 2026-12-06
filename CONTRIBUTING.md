# Contributing to sec-edgar-client

Discuss substantial changes before opening a focused pull request. Keep
route preparation and decoding in `sec-edgar-api`. Exercise public client
behavior through the [tutorials](docs/tutorials/README.md) and Hspec.
Inject transport and time to test request starts and failures offline.

Use the tool versions and checkout instructions in the
[README](README.md#run-the-tutorials-offline). Edit `package.yaml`,
regenerate `sec-edgar-client.cabal` with Hpack 0.39.6 using `hpack --force`
and run `runghc scripts/Verify.hs` followed by
`runghc scripts/Tutorials.hs`. Report the compiler, test and source archive
results. Keep credentials and personal contact information out of fixtures
and logs. Preserve the [fixture provenance](examples/responses/README.md).

Use the [security policy](SECURITY.md) for private reporting.
