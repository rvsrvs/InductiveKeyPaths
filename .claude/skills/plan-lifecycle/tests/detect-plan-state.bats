#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for plan-lifecycle/scripts/detect-plan-state.sh — the four-state plan
# detector (MISSING | UNREVIEWED | IN_PROGRESS | COMPLETE).
#
# detect-plan-state.sh resolves plan files from `git rev-parse --show-toplevel`,
# so each test runs inside a throwaway git repo with its own plans/ dir. That
# keeps the real repo untouched and lets us pin every state with temp fixtures.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    TMP_REPO="$(mktemp -d)"
    cd "$TMP_REPO"
    git init -q
    mkdir plans
    # detect-plan-state.sh routes through the shared resolver (plan-resolve.sh),
    # which resolves the plan file via parse-plan-id.sh and — post-cutover (Plan
    # 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5) — the git-bug graph.
    # Symlink the real scripts dir so every sibling the script sources is present.
    # With no git-bug store in this throwaway repo, plan-resolve.sh reports
    # SOURCE=file, so these tests exercise the reversible file-checklist fallback
    # exactly as before the rewire.
    mkdir -p .claude
    ln -s "$(dirname "$PARSE_PLAN_ID")" .claude/scripts
}

teardown() {
    cd /
    rm -rf "$TMP_REPO"
}

# ---------------------------------------------------------------------------
# MISSING — the plan file does not exist
# ---------------------------------------------------------------------------

@test "MISSING: no plan file" {
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5
    [ "$status" -eq 0 ]
    [ "$output" = "MISSING" ]
}

# ---------------------------------------------------------------------------
# UNREVIEWED — plan exists but no item is checked
# ---------------------------------------------------------------------------

@test "UNREVIEWED: plan exists, zero [x] items" {
    printf -- '- [ ] item one\n- [ ] item two\n' > plans/Plan5.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5
    [ "$status" -eq 0 ]
    [ "$output" = "UNREVIEWED" ]
}

@test "UNREVIEWED: plan with no checklist items at all" {
    printf -- '# Plan 5\n\nSome prose, no checklist.\n' > plans/Plan5.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5
    [ "$status" -eq 0 ]
    [ "$output" = "UNREVIEWED" ]
}

# ---------------------------------------------------------------------------
# IN_PROGRESS — at least one [x] and at least one [ ] / [~] / [!]
# ---------------------------------------------------------------------------

@test "IN_PROGRESS: some [x], some [ ]" {
    printf -- '- [x] done\n- [ ] todo\n' > plans/Plan5.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5
    [ "$status" -eq 0 ]
    [ "$output" = "IN_PROGRESS" ]
}

@test "IN_PROGRESS: [x] alongside [~] in-progress marker" {
    printf -- '- [x] done\n- [~] wip\n' > plans/Plan5.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5
    [ "$status" -eq 0 ]
    [ "$output" = "IN_PROGRESS" ]
}

@test "IN_PROGRESS: [x] alongside [!] blocked marker" {
    printf -- '- [x] done\n- [!] blocked\n' > plans/Plan5.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5
    [ "$status" -eq 0 ]
    [ "$output" = "IN_PROGRESS" ]
}

# ---------------------------------------------------------------------------
# COMPLETE — every checklist item is [x]
# ---------------------------------------------------------------------------

@test "COMPLETE: all [x]" {
    printf -- '- [x] one\n- [x] two\n- [x] three\n' > plans/Plan5.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5
    [ "$status" -eq 0 ]
    [ "$output" = "COMPLETE" ]
}

# ---------------------------------------------------------------------------
# Dewey-decimal plan ids resolve to Plan<N>.md
# ---------------------------------------------------------------------------

@test "COMPLETE: Dewey sub-plan id (2.16) resolves to Plan2.16.md" {
    printf -- '- [x] one\n- [x] two\n' > plans/Plan2.16.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 2.16
    [ "$status" -eq 0 ]
    [ "$output" = "COMPLETE" ]
}

# ---------------------------------------------------------------------------
# Date-slug plan ids resolve to <slug>.md (Plan 3.8 dual-form)
# ---------------------------------------------------------------------------

@test "MISSING: date-slug with no plan file" {
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 2026-07-27-affine-traversal
    [ "$status" -eq 0 ]
    [ "$output" = "MISSING" ]
}

@test "IN_PROGRESS: date-slug resolves to <slug>.md" {
    printf -- '- [x] done\n- [ ] todo\n' > plans/2026-07-27-affine-traversal.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 2026-07-27-affine-traversal
    [ "$status" -eq 0 ]
    [ "$output" = "IN_PROGRESS" ]
}

@test "COMPLETE: date-slug resolves to <slug>.md" {
    printf -- '- [x] one\n- [x] two\n' > plans/2026-07-27-affine-traversal.md
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 2026-07-27-affine-traversal
    [ "$status" -eq 0 ]
    [ "$output" = "COMPLETE" ]
}

# ---------------------------------------------------------------------------
# Bad input
# ---------------------------------------------------------------------------

@test "malformed plan id: resolver rejects, exits non-zero" {
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 2026-7-1-x
    [ "$status" -ne 0 ]
}

@test "no argument: exits 1" {
    run "$BREW_BASH" "$DETECT_PLAN_STATE"
    [ "$status" -eq 1 ]
}

@test "too many arguments: exits 1" {
    run "$BREW_BASH" "$DETECT_PLAN_STATE" 5 6
    [ "$status" -eq 1 ]
}
