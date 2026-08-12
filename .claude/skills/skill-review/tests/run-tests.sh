#!/opt/homebrew/bin/bash
# Run all skill-review test suites.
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
    "$TESTS_DIR/skill-signals.bats" \
    "$TESTS_DIR/decision-signals.bats" \
    "$TESTS_DIR/vale-signals.bats" \
    "$TESTS_DIR/check-rule-families-sync.bats" \
    "$TESTS_DIR/check-portability.bats" \
    "$TESTS_DIR/list-portable.bats" \
    "$TESTS_DIR/refresh-graph.bats"
