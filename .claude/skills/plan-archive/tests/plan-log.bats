#!/usr/bin/env bats
# Tests for plan-archive/scripts/plan-log.sh
load 'lib/test-utils.bash'

setup()    { setup_fixture; }
teardown() { teardown_fixture; }

_plan_file() { echo "$FIXTURE_ROOT/plans/Plan${1}.md"; }

_create_plan_file() {
    local id="$1"
    printf "# Plan %s — Test\n\nOverview.\n" "$id" > "$(_plan_file "$id")"
}

# ---------------------------------------------------------------------------
# No phase commits
# ---------------------------------------------------------------------------

@test "no commits: exits 0" {
    _create_plan_file 2.5
    run bash "$PLAN_LOG" 2.5
    [ "$status" -eq 0 ]
}

@test "no commits: plan file is unchanged" {
    _create_plan_file 2.5
    local before; before=$(cat "$(_plan_file 2.5)")
    bash "$PLAN_LOG" 2.5
    local after; after=$(cat "$(_plan_file 2.5)")
    [ "$before" = "$after" ]
}

# ---------------------------------------------------------------------------
# With phase commits
# ---------------------------------------------------------------------------

@test "with commits: exits 0" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    run bash "$PLAN_LOG" 3 --base HEAD~1
    [ "$status" -eq 0 ]
}

@test "with commits: appends Implementation History section" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    bash "$PLAN_LOG" 3 --base HEAD~1
    grep -q "## Implementation History" "$(_plan_file 3)"
}

@test "with commits: section contains phase commit message" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    bash "$PLAN_LOG" 3 --base HEAD~1
    grep -q "Foundation" "$(_plan_file 3)"
}

@test "with commits: section contains commit SHA" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    local sha; sha=$(git -C "$FIXTURE_ROOT" rev-parse --short HEAD)
    bash "$PLAN_LOG" 3 --base HEAD~1
    grep -q "$sha" "$(_plan_file 3)"
}

@test "multiple commits: all appear in section" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    add_phase_commit 3 2 "Implementation"
    add_phase_commit 3 3 "Docs"
    bash "$PLAN_LOG" 3 --base HEAD~3
    grep -q "Foundation"     "$(_plan_file 3)"
    grep -q "Implementation" "$(_plan_file 3)"
    grep -q "Docs"           "$(_plan_file 3)"
}

@test "multiple commits: appear in chronological order (oldest first)" {
    _create_plan_file 3
    add_phase_commit 3 1 "AAA-First"
    add_phase_commit 3 2 "ZZZ-Second"
    bash "$PLAN_LOG" 3 --base HEAD~2
    local pos_first;  pos_first=$(grep -n  "AAA-First"  "$(_plan_file 3)" | cut -d: -f1)
    local pos_second; pos_second=$(grep -n "ZZZ-Second" "$(_plan_file 3)" | cut -d: -f1)
    [ "$pos_first" -lt "$pos_second" ]
}

@test "filters by plan ID: commits for other plans excluded" {
    _create_plan_file 3
    add_phase_commit 3   1 "Plan-Three-Work"
    add_phase_commit 2.5 1 "Plan-TwoFive-Work"
    bash "$PLAN_LOG" 3 --base HEAD~2
    grep -q  "Plan-Three-Work"   "$(_plan_file 3)"
    ! grep -q "Plan-TwoFive-Work" "$(_plan_file 3)"
}

# ---------------------------------------------------------------------------
# Idempotency
# ---------------------------------------------------------------------------

@test "idempotent: second call skips without modifying file" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    bash "$PLAN_LOG" 3 --base HEAD~1
    local after_first; after_first=$(cat "$(_plan_file 3)")

    run bash "$PLAN_LOG" 3 --base HEAD~1
    [ "$status" -eq 0 ]
    local after_second; after_second=$(cat "$(_plan_file 3)")
    [ "$after_first" = "$after_second" ]
}

# ---------------------------------------------------------------------------
# Error cases
# ---------------------------------------------------------------------------

@test "missing plan file: exits 1" {
    run bash "$PLAN_LOG" 99
    [ "$status" -eq 1 ]
}

@test "no plan-id argument: exits 1" {
    run bash "$PLAN_LOG"
    [ "$status" -eq 1 ]
}
