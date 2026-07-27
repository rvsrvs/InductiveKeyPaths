#!/usr/bin/env bats
# Tests for gh-pr-merge/scripts/plan-final-tag.sh — the extracted Step 3
# plan-final detection + version-tag derivation.
#
# The script resolves plan files from the real repo `plans/` dir, so these
# cases exercise stable committed plans: Plan2.md (integer, 9 phases) and
# Plan2.16.md (Dewey sub-plan, 7 phases).
load 'lib/test-utils.bash'

# ---------------------------------------------------------------------------
# Mid-plan phase: not final, no VERSION_TAG
# ---------------------------------------------------------------------------

@test "mid-plan phase: IS_PLAN_FINAL=false, no VERSION_TAG" {
    run bash "$PLAN_FINAL_TAG" --plan 2.16 --phase 3
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "false" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}

# ---------------------------------------------------------------------------
# Plan-final phase (integer plan): final, VERSION_TAG=0.N.0
# ---------------------------------------------------------------------------

@test "plan-final integer plan: IS_PLAN_FINAL=true, VERSION_TAG=0.2.0" {
    run bash "$PLAN_FINAL_TAG" --plan 2 --phase 9
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.0" ]
}

# ---------------------------------------------------------------------------
# Plan-final phase (Dewey sub-plan): final, VERSION_TAG=0.N.M
# ---------------------------------------------------------------------------

@test "plan-final Dewey sub-plan: IS_PLAN_FINAL=true, VERSION_TAG=0.2.16" {
    run bash "$PLAN_FINAL_TAG" --plan 2.16 --phase 7
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.16" ]
}

# ---------------------------------------------------------------------------
# PR-title parsing: reproduces 0.2.15 on the 2.15 final PR
# ---------------------------------------------------------------------------

@test "PR title of 2.15 final reproduces 0.2.15" {
    run bash "$PLAN_FINAL_TAG" --title "Plan 2.15 · Phase 9 — Commit & Tag"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2.15" ]
    [ "$(emitted "$output" PHASE)" = "9" ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.15" ]
}

# ---------------------------------------------------------------------------
# Plan-level PR title (whole-plan landing): inherently plan-final.
# Reproduces the bug where gh-pr-create drafts a plan-level title but the
# detector only understood the phase-level form and silently dropped the tag.
# ---------------------------------------------------------------------------

@test "plan-level PR title reproduces 0.2.16 without a phase number" {
    run bash "$PLAN_FINAL_TAG" --title "Plan 2.16 — scriptability review and script-extract skill (0.2.16)"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2.16" ]
    [ "$(emitted "$output" TITLE_FORM)" = "plan-level" ]
    [ "$(emitted "$output" PHASE)" = "$(emitted "$output" MAX_PHASE)" ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.16" ]
}

# ---------------------------------------------------------------------------
# Title parsing failures and bad input
# ---------------------------------------------------------------------------

@test "unparseable PR title: exits 2 (distinct from not-plan-final so the caller halts)" {
    run bash "$PLAN_FINAL_TAG" --title "just some text"
    [ "$status" -eq 2 ]
}

@test "missing plan file: exits 1" {
    run bash "$PLAN_FINAL_TAG" --plan 99 --phase 1
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Release-kind header (Plan 3.2 D2/D3): header present → land-time path emits
# RELEASE=<kind> and NO VERSION_TAG; header absent → legacy VERSION_TAG.
#
# These build a throwaway git repo mirroring the layout the script needs
# (a `plans/` dir plus `.claude/scripts/parse-plan-id.sh`), so a plan file
# carrying a `> **Release:** <kind>` header can be exercised without adding one
# to a real plan (Plan 3.2 deliberately carries none).
# ---------------------------------------------------------------------------

# setup_plan <plan-body-after-header-block>
#   Creates $TMP as a git repo with plans/Plan7.md whose content is the given
#   body, and a copy of parse-plan-id.sh + this script under it.
setup_plan() {
    TMP="$(mktemp -d)"
    local real_git
    real_git="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$real_git" init --quiet
        "$real_git" config user.email t@t.t
        "$real_git" config user.name t
        "$real_git" commit --quiet --allow-empty -m init
    )
    mkdir -p "$TMP/plans" "$TMP/.claude/scripts" "$TMP/.claude/skills/gh-pr-merge/scripts"
    cp "$REPO_ROOT/.claude/scripts/parse-plan-id.sh" "$TMP/.claude/scripts/parse-plan-id.sh"
    cp "$PLAN_FINAL_TAG" "$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh"
    printf '%s\n' "$1" >"$TMP/plans/Plan7.md"
}

teardown() {
    [[ -n "${TMP:-}" ]] && rm -rf "$TMP"
    return 0
}

@test "plan-final with Release header: emits RELEASE=minor, no VERSION_TAG" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** minor\n\n## Phase 1 — Only\n')"
    run bash -c "cd '$TMP' && bash '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" RELEASE)" = "minor" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}

@test "plan-final with Release: major header: emits RELEASE=major" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** major\n\n## Phase 1 — Only\n')"
    run bash -c "cd '$TMP' && bash '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" RELEASE)" = "major" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}

@test "plan-final without Release header: legacy VERSION_TAG, no RELEASE" {
    setup_plan "$(printf '# Plan 7\n\n## Phase 1 — Only\n')"
    run bash -c "cd '$TMP' && bash '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.7.0" ]
    [ -z "$(emitted "$output" RELEASE)" ]
}

@test "mid-plan with Release header: no RELEASE, no VERSION_TAG" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** patch\n\n## Phase 1 — A\n\n## Phase 2 — B\n')"
    run bash -c "cd '$TMP' && bash '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "false" ]
    [ -z "$(emitted "$output" RELEASE)" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}
