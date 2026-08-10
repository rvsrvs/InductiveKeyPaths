#!/opt/homebrew/bin/bash
# when: running session-audit tests — validates detect-deterministic-llm.sh for all three
#       detection patterns (DETERMINISTIC_PROMPT, IDENTICAL_SCHEMA, THRESHOLD_COMPARISON).
# usage: /opt/homebrew/bin/bash run-tests.sh
# approved: no
# Run all session-audit test suites.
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
    "$TESTS_DIR/detect-deterministic-llm.bats" \
    "$TESTS_DIR/session-timing-audit.bats" \
    "$TESTS_DIR/test-session-interrupt-audit.bats" \
    "$TESTS_DIR/test-session-allowlist-update.bats"
