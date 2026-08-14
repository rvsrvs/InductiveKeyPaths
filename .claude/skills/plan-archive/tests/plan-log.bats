#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for plan-archive/scripts/plan-log.sh
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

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
    run "$BREW_BASH" "$PLAN_LOG" 2.5
    [ "$status" -eq 0 ]
}

@test "no commits: plan file is unchanged" {
    _create_plan_file 2.5
    local before; before=$(cat "$(_plan_file 2.5)")
    $BREW_BASH" "$PLAN_LOG" 2.5
    local after; after=$(cat "$(_plan_file 2.5)")
    [ "$before" = "$after" ]
}

# ---------------------------------------------------------------------------
# With phase commits
# ---------------------------------------------------------------------------

@test "with commits: exits 0" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    run "$BREW_BASH" "$PLAN_LOG" 3 --base HEAD~1
    [ "$status" -eq 0 ]
}

@test "with commits: appends Implementation History section" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    $BREW_BASH" "$PLAN_LOG" 3 --base HEAD~1
    grep -q "## Implementation History" "$(_plan_file 3)"
}

@test "with commits: section contains phase commit message" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    $BREW_BASH" "$PLAN_LOG" 3 --base HEAD~1
    grep -q "Foundation" "$(_plan_file 3)"
}

@test "with commits: section contains commit SHA" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    local sha; sha=$(git -C "$FIXTURE_ROOT" rev-parse --short HEAD)
    $BREW_BASH" "$PLAN_LOG" 3 --base HEAD~1
    grep -q "$sha" "$(_plan_file 3)"
}

@test "multiple commits: all appear in section" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    add_phase_commit 3 2 "Implementation"
    add_phase_commit 3 3 "Docs"
    $BREW_BASH" "$PLAN_LOG" 3 --base HEAD~3
    grep -q "Foundation"     "$(_plan_file 3)"
    grep -q "Implementation" "$(_plan_file 3)"
    grep -q "Docs"           "$(_plan_file 3)"
}

@test "multiple commits: appear in chronological order (oldest first)" {
    _create_plan_file 3
    add_phase_commit 3 1 "AAA-First"
    add_phase_commit 3 2 "ZZZ-Second"
    $BREW_BASH" "$PLAN_LOG" 3 --base HEAD~2
    local pos_first;  pos_first=$(grep -n  "AAA-First"  "$(_plan_file 3)" | cut -d: -f1)
    local pos_second; pos_second=$(grep -n "ZZZ-Second" "$(_plan_file 3)" | cut -d: -f1)
    [ "$pos_first" -lt "$pos_second" ]
}

@test "filters by plan ID: commits for other plans excluded" {
    _create_plan_file 3
    add_phase_commit 3   1 "Plan-Three-Work"
    add_phase_commit 2.5 1 "Plan-TwoFive-Work"
    $BREW_BASH" "$PLAN_LOG" 3 --base HEAD~2
    grep -q  "Plan-Three-Work"   "$(_plan_file 3)"
    ! grep -q "Plan-TwoFive-Work" "$(_plan_file 3)"
}

# ---------------------------------------------------------------------------
# Date-slug labels (Plan 3.8 dual-form)
#
# A slug plan's file is named <slug>.md and its phase commit subjects lead with
# the bare slug label — `<slug> · Phase N — Title` — with no `Plan ` prefix.
# ---------------------------------------------------------------------------

_slug="2026-07-27-affine-traversal"

_create_slug_plan_file() {
    printf "# Plan %s — Test\n\nOverview.\n" "$_slug" > "$FIXTURE_ROOT/plans/${_slug}.md"
}

_add_slug_phase_commit() {
    local phase_num="$1" title="$2"
    git -C "$FIXTURE_ROOT" commit --allow-empty -q \
        -m "${_slug} · Phase ${phase_num} — ${title}"
}

@test "date-slug: resolves <slug>.md and appends Implementation History" {
    _create_slug_plan_file
    _add_slug_phase_commit 1 "Foundation"
    $BREW_BASH" "$PLAN_LOG" "$_slug" --base HEAD~1
    grep -q "## Implementation History" "$FIXTURE_ROOT/plans/${_slug}.md"
    grep -q "Foundation"                "$FIXTURE_ROOT/plans/${_slug}.md"
}

@test "date-slug: bare-slug commit subject is captured (no Plan prefix)" {
    _create_slug_plan_file
    _add_slug_phase_commit 2 "SlugBodyWork"
    $BREW_BASH" "$PLAN_LOG" "$_slug" --base HEAD~1
    grep -q "SlugBodyWork" "$FIXTURE_ROOT/plans/${_slug}.md"
}

@test "date-slug: missing slug plan file exits 1" {
    run "$BREW_BASH" "$PLAN_LOG" "$_slug"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Idempotency
# ---------------------------------------------------------------------------

@test "idempotent: second call skips without modifying file" {
    _create_plan_file 3
    add_phase_commit 3 1 "Foundation"
    $BREW_BASH" "$PLAN_LOG" 3 --base HEAD~1
    local after_first; after_first=$(cat "$(_plan_file 3)")

    run "$BREW_BASH" "$PLAN_LOG" 3 --base HEAD~1
    [ "$status" -eq 0 ]
    local after_second; after_second=$(cat "$(_plan_file 3)")
    [ "$after_first" = "$after_second" ]
}

# ---------------------------------------------------------------------------
# Error cases
# ---------------------------------------------------------------------------

@test "missing plan file: exits 1" {
    run "$BREW_BASH" "$PLAN_LOG" 99
    [ "$status" -eq 1 ]
}

@test "no plan-id argument: exits 1" {
    run "$BREW_BASH" "$PLAN_LOG"
    [ "$status" -eq 1 ]
}
