#!/opt/homebrew/bin/bash
# Run the passing-suite fixture test suite.
# Exits 0 — by design, to exercise the TESTS_PASS=1 signal path.
set -euo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found" >&2
    exit 1
fi

exec bats "$TESTS_DIR/helper.bats"
