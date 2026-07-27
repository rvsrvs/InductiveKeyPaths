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
# Title parsing failures and bad input block with exit 1
# ---------------------------------------------------------------------------

@test "unparseable PR title: exits 1" {
    run bash "$PLAN_FINAL_TAG" --title "just some text"
    [ "$status" -eq 1 ]
}

@test "missing plan file: exits 1" {
    run bash "$PLAN_FINAL_TAG" --plan 99 --phase 1
    [ "$status" -eq 1 ]
}
