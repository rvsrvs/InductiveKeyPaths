#!/opt/homebrew/bin/bash
# when: you want to run the xcode-build-expert skill's bats test suite
# usage: ./run-tests.sh [bats options]
# approved: no
# Run all xcode-build-expert test suites.
#   ./run-tests.sh       # run all suites
#   ./run-tests.sh -T    # show timing per test

set -euo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found. Install with:" >&2
    echo "  brew install bats-core" >&2
    exit 1
fi

exec bats "$@" \
    "$TESTS_DIR/detect-build-environment.bats"
