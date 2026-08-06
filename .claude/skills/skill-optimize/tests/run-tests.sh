#!/opt/homebrew/bin/bash
set -euo pipefail
# run-tests.sh — bats test runner for skill-optimize scoring pipeline scripts
#
# Tests:
#   - prune-traces.sh: K=2 prunes correctly, K=5 with only 3 rounds prunes nothing,
#     boundary (last round always preserved), non-empty guard
#   - store-traces.sh: path construction, subsequent write overwrites cleanly
#
# Run with:
#   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-optimize/tests/run-tests.sh"

REPO=$(git rev-parse --show-toplevel)
TESTS_DIR="$REPO/.claude/skills/skill-optimize/tests"

/opt/homebrew/bin/bats "$TESTS_DIR/prune-traces.bats" "$TESTS_DIR/store-traces.bats" "$TESTS_DIR/ledger-append.bats"
