#!/bin/zsh
# The local gate: format and lint, tests, app build.
set -euo pipefail
cd "$(dirname "$0")/.."
swift format lint --strict --recursive Sources Tests
./build.sh --test
./build.sh
