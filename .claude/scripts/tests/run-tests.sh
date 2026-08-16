#!/usr/bin/env bash
# Run all .claude/scripts test suites.
# Usage: ./run-tests.sh [bats options]
#   ./run-tests.sh       # run all suites
#   ./run-tests.sh -T    # show timing per test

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

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found. Install with:" >&2
    echo "  brew install bats-core" >&2
    exit 1
fi

exec bats "$@" \
    "$TESTS_DIR/test-isolation.bats" \
    "$TESTS_DIR/tool-resolver.bats" \
    "$TESTS_DIR/yq-helpers.bats" \
    "$TESTS_DIR/diagnostic-log.bats" \
    "$TESTS_DIR/cli-preflight.bats" \
    "$TESTS_DIR/ensure-bot-gh.bats" \
    "$TESTS_DIR/resync-worktree-after-squash.bats" \
    "$TESTS_DIR/check-doc-links.bats" \
    "$TESTS_DIR/check-bash-hazards.bats" \
    "$TESTS_DIR/check-md-structure.bats" \
    "$TESTS_DIR/parse-test-log.bats" \
    "$TESTS_DIR/check-plan-structure.bats" \
    "$TESTS_DIR/plan-bug-verify.bats" \
    "$TESTS_DIR/check-coding-standards-index.bats" \
    "$TESTS_DIR/check-agents-claude-sync.bats" \
    "$TESTS_DIR/check-workflow-parity.bats" \
    "$TESTS_DIR/parse-plan-id.bats" \
    "$TESTS_DIR/retrofit-plan-names.bats" \
    "$TESTS_DIR/plan-labels.bats" \
    "$TESTS_DIR/plan-bug.bats" \
    "$TESTS_DIR/plan-bug-cmd-import.bats" \
    "$TESTS_DIR/plan-bug-backfill-close.bats" \
    "$TESTS_DIR/plan-bug-enumerate.bats" \
    "$TESTS_DIR/plan-project.bats" \
    "$TESTS_DIR/plan-import.bats" \
    "$TESTS_DIR/plan-reimport.bats" \
    "$TESTS_DIR/plan-cutover.bats" \
    "$TESTS_DIR/plan-migrate.bats" \
    "$TESTS_DIR/plan-resolve.bats" \
    "$TESTS_DIR/plan-concurrency.bats" \
    "$TESTS_DIR/plan-store-lock.bats" \
    "$TESTS_DIR/check-gitbug-cs-budget.bats" \
    "$TESTS_DIR/gitbug-store-access-regression.bats" \
    "$TESTS_DIR/bench-gitbug-cs.bats" \
    "$TESTS_DIR/plan-stop-triage.bats" \
    "$TESTS_DIR/plan-review-complete.bats" \
    "$TESTS_DIR/js-syntax-gate.bats" \
    "$TESTS_DIR/spec-gate.bats" \
    "$TESTS_DIR/emitters.bats" \
    "$TESTS_DIR/check-scripting-language-policy.bats" \
    "$TESTS_DIR/block-scripting-language-policy.bats" \
    "$TESTS_DIR/assert-bot-identity.bats" \
    "$TESTS_DIR/block-master-push.bats" \
    "$TESTS_DIR/block-zsh-hazards.bats" \
    "$TESTS_DIR/plan-land-prep.bats" \
    "$TESTS_DIR/plan-tag-on-merge.bats" \
    "$TESTS_DIR/plan-index-fill-on-land.bats" \
    "$TESTS_DIR/build-executable-index.bats" \
    "$TESTS_DIR/session-context-growth.bats"
