#!/usr/bin/env bash
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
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
