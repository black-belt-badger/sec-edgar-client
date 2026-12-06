# sec-edgar-client

A private Haskell/Stack library for executing operations prepared by [sec-edgar-api](https://github.com/black-belt-badger/sec-edgar-api). The current package builds and exports an empty client module. Start with the [latest annual filing tutorial](docs/tutorials/latest-annual-filing.md), or browse the [complete tutorial set](docs/tutorials/README.md) for all five operations, failure handling, replay, pacing and live setup. The client calls are proposed. The tutorial index includes a working offline walkthrough of the pinned API.

Use GHC 9.10.3 and Stack 3.11.1. Run `./scripts/verify.sh` to build the library and run the offline suite with warnings treated as errors. See [AGENTS.md](AGENTS.md) for the delivery workflow.
