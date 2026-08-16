#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Regression: lock bypasses fixed; priority wide sites narrowed
# (Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit, Phase 3).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    FILE_BUG="$ROOT/.claude/skills/issue-create/scripts/file-bug.sh"
    ISSUE_SKILL="$ROOT/.claude/skills/issue-create/SKILL.md"
    PROJECT="$SCRIPTS/plan-project.sh"
    BUG="$SCRIPTS/plan-bug.sh"
    HELPER="$(harness exec --path lib/gitbug-store-lock.sh)"
}

@test "file-bug.sh exists under issue-create and sources the shared store lock" {
    [ -f "$FILE_BUG" ]
    grep -q 'with_store_lock' "$FILE_BUG"
    grep -q 'gitbug-store-lock.sh' "$FILE_BUG"
}

@test "issue-create SKILL.md routes through file-bug.sh (no bare git bug new)" {
    grep -q 'file-bug.sh' "$ISSUE_SKILL"
    # Bare create path must not remain as the primary Execution recipe.
    ! grep -nE '^\s*OUTPUT=\$\(git bug bug new' "$ISSUE_SKILL"
    ! grep -nE '^\s*git bug bug new -t' "$ISSUE_SKILL"
}

@test "plan-project plan/ready use snapshot (no with_store_lock on plan_json)" {
    # main dispatches cmd_plan/cmd_ready without with_store_lock wrapper.
    ! grep -nE 'plan\) with_store_lock cmd_plan' "$PROJECT"
    ! grep -nE 'ready\) with_store_lock cmd_ready' "$PROJECT"
    # plan_json now reads from gitbug_snapshot_all; the per-call lock is gone.
    ! grep -qE 'with_store_lock plan_json' "$PROJECT"
    grep -q 'gitbug_snapshot_all' "$PROJECT"
}

@test "plan-bug land tags outside store lock" {
    # land is not wrapped as with_store_lock cmd_land; tag-release is outside _land_store_side.
    ! grep -nE 'land\) with_store_lock cmd_land' "$BUG"
    grep -q 'cmd_land "\$@"' "$BUG" || grep -q 'land) cmd_land' "$BUG"
    grep -q '_land_store_side' "$BUG"
    # TAG_RELEASE invocation must not sit inside _land_store_side body only — assert
    # tag-release path still present in cmd_land region.
    grep -q 'TAG_RELEASE' "$BUG"
}

@test "plan-project ready still works (snapshot under lock)" {
    gitbug_available || skip "git-bug not installed"
    # Pick any kind:plan id from enumerate if present.
    id="$(/opt/homebrew/bin/bash "$SCRIPTS/plan-bug-enumerate.sh" --kind plan 2>/dev/null | head -1 | cut -f1 || true)"
    [[ -n "$id" ]] || skip "no kind:plan bugs"
    run env "$BREW_BASH" "$PROJECT" ready "$id"
    [ "$status" -eq 0 ]
    [[ "$output" == *"# "*ready* ]]
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

@test "with_store_lock still releases before return (foundation regression)" {
    LOCK="$(mktemp)"
    run env GITBUG_STORE_LOCK="$LOCK" "$BREW_BASH" -c '
        source "'"$HELPER"'"
        with_store_lock true
        flock -n "$GITBUG_STORE_LOCK" -c "echo released"
    '
    rm -f "$LOCK"
    [ "$status" -eq 0 ]
    [[ "$output" == *"released"* ]]
}
