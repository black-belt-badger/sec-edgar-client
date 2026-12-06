# sec-edgar-client

A private Haskell/Stack library for executing operations prepared by [sec-edgar-api](https://github.com/black-belt-badger/sec-edgar-api). The current package builds and exports an empty client module. The first client behavior is specified in the [latest annual filing tutorial](docs/tutorials/latest-annual-filing.md).

Use GHC 9.10.3 and Stack 3.11.1. Run `./scripts/verify.sh` to build the library and run the offline suite with warnings treated as errors. See [AGENTS.md](AGENTS.md) for the delivery workflow.
