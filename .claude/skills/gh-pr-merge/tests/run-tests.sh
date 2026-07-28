#!/opt/homebrew/bin/bash
# Run all gh-pr-merge test suites.
# Usage: ./run-tests.sh [bats options]
#   ./run-tests.sh       # run all suites
#   ./run-tests.sh -T    # show timing per test

set -euo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found. Install with:" >&2
    echo "  brew install bats-core" >&2
    exit 1
fi

exec bats "$@" \
    "$TESTS_DIR/plan-final-tag.bats" \
    "$TESTS_DIR/next-version.bats" \
    "$TESTS_DIR/tag-release.bats"
