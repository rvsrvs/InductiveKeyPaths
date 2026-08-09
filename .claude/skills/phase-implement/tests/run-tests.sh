#!/opt/homebrew/bin/bash
# Run all phase-implement test suites.
# Usage: ./run-tests.sh [bats options]
set -euo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found. Install with: brew install bats-core" >&2
    exit 1
fi

exec bats "$@" \
    "$TESTS_DIR/check-plan-file.bats" \
    "$TESTS_DIR/parse-args.bats"
