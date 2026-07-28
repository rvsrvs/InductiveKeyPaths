#!/opt/homebrew/bin/bash
# Run all learning-capture test suites.
# Usage: ./run-tests.sh [bats options] [-- <filter>]
#   ./run-tests.sh                       # run all suites
#   ./run-tests.sh --filter "recurrence" # run only tests whose names match
#   ./run-tests.sh -T                    # show timing per test

set -euo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found. Install with:" >&2
    echo "  brew install bats-core" >&2
    exit 1
fi

exec bats "$@" \
    "$TESTS_DIR/capture.bats"
