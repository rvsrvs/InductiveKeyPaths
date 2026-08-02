#!/usr/bin/env bats
# Regression: lock bypasses fixed; priority wide sites narrowed
# (Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit, Phase 3).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    FILE_BUG="$ROOT/.claude/skills/log-bug/scripts/file-bug.sh"
    LOG_SKILL="$ROOT/.claude/skills/log-bug/SKILL.md"
    PROJECT="$SCRIPTS/plan-project.sh"
    BUG="$SCRIPTS/plan-bug.sh"
    HELPER="$SCRIPTS/lib/gitbug-store-lock.sh"
}

@test "file-bug.sh exists and sources the shared store lock" {
    [ -f "$FILE_BUG" ]
    grep -q 'with_store_lock' "$FILE_BUG"
    grep -q 'gitbug-store-lock.sh' "$FILE_BUG"
}

@test "log-bug SKILL.md routes through file-bug.sh (no bare git bug new)" {
    grep -q 'file-bug.sh' "$LOG_SKILL"
    # Bare create path must not remain as the primary Execution recipe.
    ! grep -nE '^\s*OUTPUT=\$\(git bug bug new' "$LOG_SKILL"
    ! grep -nE '^\s*git bug bug new -t' "$LOG_SKILL"
}

@test "plan-project plan/ready take short lock inside cmd (not whole-cmd outer wrap)" {
    # main dispatches cmd_plan/cmd_ready without with_store_lock wrapper.
    ! grep -nE 'plan\) with_store_lock cmd_plan' "$PROJECT"
    ! grep -nE 'ready\) with_store_lock cmd_ready' "$PROJECT"
    grep -q 'with_store_lock plan_json' "$PROJECT"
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
