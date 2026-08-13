#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/retrofit-plan-names.sh — the Plan 3.8 Phase 5
# historical filename retrofit mapper.
#
# Each case builds a throwaway git repo with a `plans/` dir, an annotated version
# tag whose creation date is pinned, and a copy of parse-plan-id.sh + the script
# under test, so the deterministic slug/date/version derivation is exercised
# hermetically — the mapping never depends on the real repo's tags.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/retrofit-plan-names.sh"
    PARSE="$(git rev-parse --show-toplevel)/.claude/scripts/parse-plan-id.sh"
    TMP="$(mktemp -d)"
    GIT="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$GIT" init --quiet
        "$GIT" config user.email t@t.t
        "$GIT" config user.name t
        "$GIT" config commit.gpgsign false
        "$GIT" commit --quiet --allow-empty -m init
    )
    mkdir -p "$TMP/plans" "$TMP/.claude/scripts"
    cp "$PARSE" "$TMP/.claude/scripts/parse-plan-id.sh"
    cp "$SCRIPT" "$TMP/.claude/scripts/retrofit-plan-names.sh"
}

teardown() {
    [[ -n "${TMP:-}" ]] && rm -rf "$TMP"
    return 0
}

# write_plan <PlanN.md basename> <H1 line>
write_plan() {
    printf '%s\n\n## Overview\n\nBody.\n' "$2" >"$TMP/plans/$1"
}

# write_plan_with_release <basename> <H1> <release-kind>
write_plan_with_release() {
    printf '%s\n\n> **Release:** %s\n\n## Overview\n\nBody.\n' "$2" "$3" \
        >"$TMP/plans/$1"
}

# commit_plans
# Track + commit whatever is in plans/ so `git mv` (used by --apply) has a
# tracked source — the real repo always has its plan files committed.
commit_plans() {
    (
        cd "$TMP" || exit 1
        "$GIT" add plans
        "$GIT" commit -q -m "add plans"
    )
}

# tag_dated <version> <YYYY-MM-DD>
# Create an annotated tag whose creatordate is the given date.
tag_dated() {
    (
        cd "$TMP" || exit 1
        GIT_COMMITTER_DATE="$2T12:00:00" "$GIT" tag -a "$1" -m "release $1"
    )
}

run_retrofit() {
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/scripts/retrofit-plan-names.sh' $*"
}

# --- Dry-run mapping is deterministic --------------------------------------

@test "dry-run maps Dewey integer plan to date-slug with legacy version" {
    write_plan "Plan3.md" "# Plan 3 — InductiveWritableKeyPath: Read-Write Lenses"
    tag_dated "0.3.0" "2026-07-26"
    run_retrofit
    [ "$status" -eq 0 ]
    [[ "$output" == *"plans/Plan3.md -> plans/2026-07-26-inductivewritablekeypath-read-write-lenses.md  (0.3.0)"* ]]
}

@test "dry-run maps Dewey sub-plan to date-slug with 0.N.M version" {
    write_plan "Plan2.2.md" "# Plan 2.2 — String-keyed Component Paths"
    tag_dated "0.2.2" "2026-07-15"
    run_retrofit
    [ "$status" -eq 0 ]
    [[ "$output" == *"plans/Plan2.2.md -> plans/2026-07-15-string-keyed-component-paths.md  (0.2.2)"* ]]
}

@test "dry-run strips the 'InductiveKeyPath — Plan N:' prefix form" {
    write_plan "Plan1.md" "# InductiveKeyPath — Plan 1: Prism Protocol Layer"
    tag_dated "0.1.0" "2026-07-09"
    run_retrofit
    [ "$status" -eq 0 ]
    [[ "$output" == *"plans/Plan1.md -> plans/2026-07-09-prism-protocol-layer.md  (0.1.0)"* ]]
}

@test "dry-run does not modify or rename any file" {
    write_plan "Plan3.md" "# Plan 3 — InductiveWritableKeyPath: Read-Write Lenses"
    tag_dated "0.3.0" "2026-07-26"
    run_retrofit
    [ -f "$TMP/plans/Plan3.md" ]
    [ ! -e "$TMP/plans/2026-07-26-inductivewritablekeypath-read-write-lenses.md" ]
    # shellcheck disable=SC2314  # standalone negation is the suite-wide idiom
    ! grep -q 'Landed:' "$TMP/plans/Plan3.md"
}

# --- Skips: in-flight, non-Dewey, untagged ---------------------------------

@test "Plan3.8.md (former Dewey boundary) is now retrofitted like any other" {
    write_plan "Plan3.8.md" "# Plan 3.8 — Date-Slug Plan Naming"
    tag_dated "0.3.8" "2026-07-28"
    run_retrofit
    [ "$status" -eq 0 ]
    [[ "$output" == *"plans/Plan3.8.md -> plans/2026-07-28-date-slug-plan-naming.md  (0.3.8)"* ]]
}

@test "landed Plans 3.6 and 3.7 are in scope (retrofitted)" {
    write_plan "Plan3.6.md" "# Plan 3.6 — Root-Doc Regularization"
    write_plan "Plan3.7.md" "# Plan 3.7 — Non-Copyable Variants"
    tag_dated "0.3.6" "2026-07-27"
    tag_dated "0.3.7" "2026-07-27"
    run_retrofit
    [ "$status" -eq 0 ]
    [[ "$output" == *"plans/Plan3.6.md -> plans/2026-07-27-root-doc-regularization.md  (0.3.6)"* ]]
    [[ "$output" == *"plans/Plan3.7.md -> plans/2026-07-27-non-copyable-variants.md  (0.3.7)"* ]]
}

@test "non-Dewey plan file (DRAFT) is skipped" {
    write_plan "PlanBorrowedWitnessUpgrades-DRAFT.md" "# Plan (draft) — Upgrades"
    run_retrofit
    [ "$status" -eq 0 ]
    [[ "$output" != *"DRAFT"* ]]
}

@test "untagged (unlanded) plan is skipped" {
    write_plan "Plan9.md" "# Plan 9 — Unlanded"
    run_retrofit
    [ "$status" -eq 0 ]
    [[ "$output" != *"Plan9.md ->"* ]]
}

# --- --apply performs git mv + idempotent Landed stamp ---------------------

@test "--apply renames via git mv and stamps Landed after Release header" {
    write_plan_with_release "Plan3.5.md" \
        "# Plan 3.5 — Verification-Loop Patterns" "patch"
    commit_plans
    tag_dated "0.3.5" "2026-07-27"
    run_retrofit --apply
    [ "$status" -eq 0 ]
    local new="$TMP/plans/2026-07-27-verification-loop-patterns.md"
    [ -f "$new" ]
    [ ! -e "$TMP/plans/Plan3.5.md" ]
    # Landed stamped, exactly one, immediately after the Release line.
    grep -qxF '> **Landed:** 0.3.5' "$new"
    [ "$(grep -c '^> \*\*Landed:\*\*' "$new")" -eq 1 ]
    run grep -nE '^> \*\*(Release|Landed):\*\*' "$new"
    [[ "${lines[0]}" == *'**Release:**'* ]]
    [[ "${lines[1]}" == *'**Landed:**'* ]]
    # git recorded the rename (path is staged/tracked under the new name).
    run "$BREW_BASH" -c "cd '$TMP' && '$GIT' status --porcelain plans"
    [[ "$output" == *"2026-07-27-verification-loop-patterns.md"* ]]
}

@test "--apply stamps Landed after the H1 when no Release header exists" {
    write_plan "Plan1.md" "# InductiveKeyPath — Plan 1: Prism Protocol Layer"
    commit_plans
    tag_dated "0.1.0" "2026-07-09"
    run_retrofit --apply
    [ "$status" -eq 0 ]
    local new="$TMP/plans/2026-07-09-prism-protocol-layer.md"
    [ -f "$new" ]
    grep -qxF '> **Landed:** 0.1.0' "$new"
    [ "$(grep -c '^> \*\*Landed:\*\*' "$new")" -eq 1 ]
    # Landed appears immediately after the H1.
    [ "$(head -3 "$new" | grep -c '^# ')" -eq 1 ]
    run grep -nF '> **Landed:** 0.1.0' "$new"
    [[ "${lines[0]}" == 3:* ]]
}

@test "--apply prepends Landed into an existing header blockquote (no MD028 blank split)" {
    # A pre-3.5 plan: H1 then a Version-target blockquote, no Release header.
    # The stamp must join that blockquote as its first line — NOT sit in a
    # separate blockquote split off by a blank line (markdownlint MD028).
    # shellcheck disable=SC2016  # backticks are literal markdown code spans, not shell
    printf '# Plan 2.3 — Separate Hierarchy\n\n> **Version target:** `0.2.3`\n> **Depends on:** `0.2.2`\n\n## Overview\n\nBody.\n' \
        >"$TMP/plans/Plan2.3.md"
    commit_plans
    tag_dated "0.2.3" "2026-07-16"
    run_retrofit --apply
    [ "$status" -eq 0 ]
    local new="$TMP/plans/2026-07-16-separate-hierarchy.md"
    [ -f "$new" ]
    grep -qxF '> **Landed:** 0.2.3' "$new"
    [ "$(grep -c '^> \*\*Landed:\*\*' "$new")" -eq 1 ]
    # Landed and Version-target are consecutive `>` lines (no blank between).
    run grep -nE '^>' "$new"
    [[ "${lines[0]}" == *'**Landed:**'* ]]
    [[ "${lines[1]}" == *'**Version target:**'* ]]
    # No blank line inside the blockquote: the two lines are consecutive.
    run grep -nF '> **Landed:** 0.2.3' "$new"
    local landed_ln="${lines[0]%%:*}"
    run grep -nF '> **Version target:**' "$new"
    local vt_ln="${lines[0]%%:*}"
    [ "$((vt_ln - landed_ln))" -eq 1 ]
}

@test "--apply Landed stamp is idempotent (replaces a pre-existing Landed line)" {
    # Seed a plan that already carries a stale Landed line (e.g. the template
    # placeholder). The stamp must REPLACE it, leaving exactly one.
    printf '# Plan 3.5 — Verification-Loop Patterns\n\n> **Release:** patch\n> **Landed:** _assigned at land_\n\n## Overview\n\nBody.\n' \
        >"$TMP/plans/Plan3.5.md"
    commit_plans
    tag_dated "0.3.5" "2026-07-27"
    run_retrofit --apply
    [ "$status" -eq 0 ]
    local new="$TMP/plans/2026-07-27-verification-loop-patterns.md"
    [ -f "$new" ]
    grep -qxF '> **Landed:** 0.3.5' "$new"
    [ "$(grep -c '^> \*\*Landed:\*\*' "$new")" -eq 1 ]
    # shellcheck disable=SC2314  # standalone negation is the suite-wide idiom
    ! grep -q '_assigned at land_' "$new"
}

# --- usage --------------------------------------------------------------------

@test "unknown argument → exit 1" {
    run_retrofit --bogus
    [ "$status" -eq 1 ]
}
