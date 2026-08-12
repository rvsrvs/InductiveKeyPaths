#!/opt/homebrew/bin/bash
# when: you want to run the verify skill's bats test suite
# usage: ./run-tests.sh [bats options]
# approved: no
# Run all verify test suites.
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
    "$TESTS_DIR/check-plan-exists.bats" \
    "$TESTS_DIR/get-verify-files.bats"
