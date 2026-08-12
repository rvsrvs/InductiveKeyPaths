#!/opt/homebrew/bin/bash
# Run the broken-suite fixture test suite.
# Exits non-zero because broken.bats always fails — by design.
set -euo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found" >&2
    exit 1
fi

exec bats "$TESTS_DIR/broken.bats"
