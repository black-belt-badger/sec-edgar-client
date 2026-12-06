#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
stack --system-ghc --no-install-ghc --lock-file error-on-write test --ghc-options=-Werror
