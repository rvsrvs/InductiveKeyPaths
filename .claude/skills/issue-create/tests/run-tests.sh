#!/opt/homebrew/bin/bash
# Run all issue-create test suites.
# Usage: ./run-tests.sh [bats options]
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
    "$TESTS_DIR/file-bug.bats" \
    "$TESTS_DIR/issue-create-actionability.bats" \
    "$TESTS_DIR/issue-create-plan.bats"
