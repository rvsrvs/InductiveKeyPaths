#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Common source contracts for every shipped .grok/workflows/*.rhai.

load 'lib/rhai-assert.bash'

EXPECTED_STEMS=(
    issue-compliance-check
    issue-fix
    issue-fix-sweep
    issue-triage
    plan-implement
    plan-review
    plan-review-complete
    session-audit
    session-refine
    skill-review
    stop-review-sweep
    wiki-audit
    workflow-create
)

@test "every expected Rhai workflow file exists" {
    local stem
    for stem in "${EXPECTED_STEMS[@]}"; do
        assert_rhai_exists "$stem"
    done
}

@test "no extra .rhai beside the expected inventory (README excluded)" {
    local dir extra stem found
    dir="$(rhai_workflows_dir)"
    extra=0
    for f in "$dir"/*.rhai; do
        stem="$(basename "$f" .rhai)"
        found=0
        for e in "${EXPECTED_STEMS[@]}"; do
            [[ "$e" == "$stem" ]] && found=1 && break
        done
        if [[ "$found" -eq 0 ]]; then
            echo "unexpected rhai: $stem" >&2
            extra=1
        fi
    done
    [[ "$extra" -eq 0 ]]
}

@test "Rhai meta uses host field when_to_use, never whenToUse as a key" {
    local dir f
    dir="$(rhai_workflows_dir)"
    for f in "$dir"/*.rhai; do
        if grep -qE '^[[:space:]]*whenToUse:' "$f"; then
            echo "FAIL  $(basename "$f"): meta key whenToUse — Grok host requires when_to_use" >&2
            return 1
        fi
    done
}

@test "each Rhai workflow has matching meta.name, complete(), and is not a stub" {
    local stem f
    for stem in "${EXPECTED_STEMS[@]}"; do
        f="$(rhai_file "$stem")"
        assert_contains "$f" "name: \"$stem\""
        assert_contains "$f" "let meta = #{"
        assert_contains "$f" "complete("
        assert_not_stub "$f"
    done
}

@test "check-workflow-parity.sh agrees on all JS/Rhai pairs" {
    local root
    root="$(git rev-parse --show-toplevel)"
    /opt/homebrew/bin/bash "$root/.claude/scripts/check-workflow-parity.sh"
}
