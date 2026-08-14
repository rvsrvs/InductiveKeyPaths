#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-labels.sh — the git-bug plan-tracking grammar
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 1).
#
# Two concerns are exercised:
#   1. GRAMMAR — every reserved label form emits and validates; malformed parts
#      and labels are rejected; the phase-comment header round-trips.
#   2. DISCRIMINATOR FIXTURE — against a hermetic git-bug repo holding one
#      kind:plan bug and one kind:bug bug, the canonical plan filter returns
#      exactly the plan and the canonical bug filter returns exactly the bug
#      (Emphasis A: a plan never appears in a bug view, a bug never in a plan
#      view). Both the native `--label` flag and the `jq` projector filter are
#      asserted, since Phase 0 blessed both as canonical.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/plan-labels.sh"
}

# ===========================================================================
# Grammar — emit
# ===========================================================================

@test "emit kind plan → kind:plan" {
    run "$BREW_BASH" "$SCRIPT" emit kind plan
    [ "$status" -eq 0 ]
    [ "$output" = "kind:plan" ]
}

@test "emit kind bug → kind:bug" {
    run "$BREW_BASH" "$SCRIPT" emit kind bug
    [ "$status" -eq 0 ]
    [ "$output" = "kind:bug" ]
}

@test "emit type swift-macro / tooling" {
    run "$BREW_BASH" "$SCRIPT" emit type swift-macro
    [ "$status" -eq 0 ]
    [ "$output" = "type:swift-macro" ]
    run "$BREW_BASH" "$SCRIPT" emit type tooling
    [ "$output" = "type:tooling" ]
}

@test "emit slug accepts a date-slug" {
    run "$BREW_BASH" "$SCRIPT" emit slug 2026-07-28-plans-as-a-git-bug-backed-crdt-dag
    [ "$status" -eq 0 ]
    [ "$output" = "slug:2026-07-28-plans-as-a-git-bug-backed-crdt-dag" ]
}

@test "emit release patch/minor/major" {
    run "$BREW_BASH" "$SCRIPT" emit release patch
    [ "$output" = "release:patch" ]
    run "$BREW_BASH" "$SCRIPT" emit release minor
    [ "$output" = "release:minor" ]
    run "$BREW_BASH" "$SCRIPT" emit release major
    [ "$output" = "release:major" ]
}

@test "emit landed accepts a semver" {
    run "$BREW_BASH" "$SCRIPT" emit landed 0.3.9
    [ "$status" -eq 0 ]
    [ "$output" = "landed:0.3.9" ]
}

@test "emit priority high/med/low" {
    run "$BREW_BASH" "$SCRIPT" emit priority high
    [ "$output" = "priority:high" ]
    run "$BREW_BASH" "$SCRIPT" emit priority med
    [ "$output" = "priority:med" ]
    run "$BREW_BASH" "$SCRIPT" emit priority low
    [ "$output" = "priority:low" ]
}

@test "emit phase composes phase/<slug>:<state>" {
    run "$BREW_BASH" "$SCRIPT" emit phase label-grammar in-progress
    [ "$status" -eq 0 ]
    [ "$output" = "phase/label-grammar:in-progress" ]
}

# --- emit rejects malformed parts ------------------------------------------

@test "emit kind with bad value → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit kind widget
    [ "$status" -eq 1 ]
}

@test "emit type with bad value → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit type swift
    [ "$status" -eq 1 ]
}

@test "emit slug rejects a non-date slug → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit slug affine-traversal
    [ "$status" -eq 1 ]
}

@test "emit slug rejects an un-zero-padded date → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit slug 2026-7-1-x
    [ "$status" -eq 1 ]
}

@test "emit release with bad kind → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit release hotfix
    [ "$status" -eq 1 ]
}

@test "emit landed rejects a non-semver → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit landed 0.3
    [ "$status" -eq 1 ]
}

@test "emit priority with a bad level → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit priority urgent
    [ "$status" -eq 1 ]
}

@test "emit phase rejects a bad state → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit phase x frozen
    [ "$status" -eq 1 ]
}

@test "emit phase rejects an uppercase slug → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit phase Bad complete
    [ "$status" -eq 1 ]
}

@test "emit with an unknown kind → exit 1" {
    run "$BREW_BASH" "$SCRIPT" emit widget foo
    [ "$status" -eq 1 ]
}

# ===========================================================================
# Grammar — validate-label
# ===========================================================================

@test "validate-label accepts every well-formed reserved label" {
    for l in kind:plan kind:bug type:swift-macro type:tooling \
        slug:2026-07-28-a-plan release:patch landed:1.2.3 \
        priority:high priority:med priority:low \
        phase/label-grammar:not-started phase/x:in-progress \
        phase/y:complete phase/z:blocked; do
        run "$BREW_BASH" "$SCRIPT" validate-label "$l"
        [ "$status" -eq 0 ] || {
            echo "expected valid: $l"
            false
        }
    done
}

@test "validate-label rejects malformed labels" {
    for l in "" kind:widget type:swift slug:not-a-date release:hotfix \
        landed:0.3 priority:urgent "phase/Bad:complete" "phase/x:frozen" "phase/x" \
        "unknown:thing" "plain-label"; do
        run "$BREW_BASH" "$SCRIPT" validate-label "$l"
        [ "$status" -eq 1 ] || {
            echo "expected invalid: $l"
            false
        }
    done
}

# ===========================================================================
# Grammar — comment header (write-once node/deps block)
# ===========================================================================

@test "header emits the canonical write-once block with deps" {
    run "$BREW_BASH" "$SCRIPT" header projector plan-crud,label-grammar
    [ "$status" -eq 0 ]
    [ "$output" = "<!-- node: projector --><!-- deps: plan-crud,label-grammar -->" ]
}

@test "header emits an empty deps block when no deps given" {
    run "$BREW_BASH" "$SCRIPT" header housekeeping
    [ "$status" -eq 0 ]
    [ "$output" = "<!-- node: housekeeping --><!-- deps:  -->" ]
}

@test "header rejects a bad node slug → exit 1" {
    run "$BREW_BASH" "$SCRIPT" header Bad-Node
    [ "$status" -eq 1 ]
}

@test "header rejects a bad dep token → exit 1" {
    run "$BREW_BASH" "$SCRIPT" header ok "good,Bad Dep"
    [ "$status" -eq 1 ]
}

@test "parse-header extracts node and deps from a header line" {
    local h
    h="$("$BREW_BASH" "$SCRIPT" header projector label-grammar,plan-crud)"
    run "$BREW_BASH" "$SCRIPT" parse-header --node "$h"
    [ "$output" = "projector" ]
    run "$BREW_BASH" "$SCRIPT" parse-header --deps "$h"
    [ "$output" = "label-grammar,plan-crud" ]
}

@test "parse-header --deps is empty when the header has no deps" {
    local h
    h="$("$BREW_BASH" "$SCRIPT" header housekeeping)"
    run "$BREW_BASH" "$SCRIPT" parse-header --deps "$h"
    [ "$output" = "" ]
}

@test "parse-header reads the header from a multi-line comment body" {
    local body
    body=$'<!-- node: projector --><!-- deps: label-grammar -->\n## Phase\n\nGoal.\n'
    run "$BREW_BASH" "$SCRIPT" parse-header --node "$body"
    [ "$output" = "projector" ]
    run "$BREW_BASH" "$SCRIPT" parse-header --deps "$body"
    [ "$output" = "label-grammar" ]
}

@test "parse-header reads the header from a body FILE" {
    local f
    f="$(mktemp)"
    printf '<!-- node: importer --><!-- deps: projector -->\nbody\n' >"$f"
    run "$BREW_BASH" "$SCRIPT" parse-header --node "$f"
    rm -f "$f"
    [ "$output" = "importer" ]
}

@test "parse-header rejects a body that does not open with a header → exit 1" {
    run "$BREW_BASH" "$SCRIPT" parse-header --node $'## just markdown\nno header'
    [ "$status" -eq 1 ]
}

@test "parse-header rejects an unknown field → exit 1" {
    run "$BREW_BASH" "$SCRIPT" parse-header --status "<!-- node: x --><!-- deps:  -->"
    [ "$status" -eq 1 ]
}

@test "validate-comment accepts a well-formed multi-line body" {
    run "$BREW_BASH" "$SCRIPT" validate-comment $'<!-- node: x --><!-- deps: y,z -->\n## Phase\nbody'
    [ "$status" -eq 0 ]
}

@test "validate-comment rejects a body without a header → exit 1" {
    run "$BREW_BASH" "$SCRIPT" validate-comment $'## Phase\nno header here'
    [ "$status" -eq 1 ]
}

# ===========================================================================
# postamble-header / is-postamble (bug 94c176b part a)
# ===========================================================================

@test "postamble-header prints the canonical marker" {
    run "$BREW_BASH" "$SCRIPT" postamble-header
    [ "$status" -eq 0 ]
    [ "$output" = "<!-- postamble -->" ]
}

@test "is-postamble accepts a body opening with the marker" {
    run "$BREW_BASH" "$SCRIPT" is-postamble $'<!-- postamble -->\n\n## Open Questions\n\nWhat about X?'
    [ "$status" -eq 0 ]
}

@test "is-postamble rejects a body that does not open with the marker" {
    run "$BREW_BASH" "$SCRIPT" is-postamble $'## Open Questions\n\nWhat about X?'
    [ "$status" -eq 1 ]
}

@test "is-postamble rejects a phase-node header (distinct marker families)" {
    run "$BREW_BASH" "$SCRIPT" is-postamble $'<!-- node: phase-1 --><!-- deps:  -->\nbody'
    [ "$status" -eq 1 ]
}

# ===========================================================================
# Dispatch errors
# ===========================================================================

@test "no subcommand → exit 1 (usage)" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
}

@test "unknown subcommand → exit 1" {
    run "$BREW_BASH" "$SCRIPT" frobnicate
    [ "$status" -eq 1 ]
}

# ===========================================================================
# Discriminator fixture (Emphasis A) — plan never in a bug view; bug never in
# a plan view. Uses a hermetic git-bug repo so the split is proven end-to-end
# against the real CLI, not just the grammar in isolation.
# ===========================================================================

# gitbug_available — skip the fixture on a host without git-bug.
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || command -v git >/dev/null 2>&1 &&
        git bug version >/dev/null 2>&1
}

setup_gitbug_fixture() {
    GB_TMP="$(mktemp -d)"
    GB_OLD_PWD="$PWD"
    git init -q "$GB_TMP"
    cd "$GB_TMP" || return 1
    git config user.email t@t.local
    git config user.name "Test Suite"
    git config commit.gpgsign false
    git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1

    # One kind:plan bug, one kind:bug bug — the two entities that share refs/bugs/*.
    PLAN_ID="$(git bug bug new --non-interactive -t "the plan" -m "plan body" | head -n1 | awk '{print $1}')"
    BUG_ID="$(git bug bug new --non-interactive -t "a real bug" -m "bug body" | head -n1 | awk '{print $1}')"
    git bug bug label new "$PLAN_ID" "$("$BREW_BASH" "$SCRIPT" emit kind plan)" >/dev/null 2>&1
    git bug bug label new "$BUG_ID" "$("$BREW_BASH" "$SCRIPT" emit kind bug)" >/dev/null 2>&1
}

teardown_gitbug_fixture() {
    cd "$GB_OLD_PWD" || return 1
    rm -rf "$GB_TMP"
    unset GB_TMP GB_OLD_PWD PLAN_ID BUG_ID
}

@test "native --label filter returns exactly the plan for kind:plan" {
    gitbug_available || skip "git-bug not installed"
    setup_gitbug_fixture
    run git bug bug --label "kind:plan"
    teardown_gitbug_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"the plan"* ]]
    [[ "$output" != *"a real bug"* ]]
}

@test "native --label filter returns exactly the bug for kind:bug" {
    gitbug_available || skip "git-bug not installed"
    setup_gitbug_fixture
    run git bug bug --label "kind:bug"
    teardown_gitbug_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"a real bug"* ]]
    [[ "$output" != *"the plan"* ]]
}

@test "jq projector filter isolates exactly the kind:plan bug" {
    gitbug_available || skip "git-bug not installed"
    setup_gitbug_fixture
    # The canonical projector filter blessed in Phase 0. .labels[]? tolerates the
    # null-labels shape git-bug emits for an unlabelled bug.
    run "$BREW_BASH" -c 'git bug bug --format json | jq -r "map(select(any(.labels[]?; . == \"kind:plan\"))) | .[].title"'
    teardown_gitbug_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"the plan"* ]]
    [[ "$output" != *"a real bug"* ]]
}

@test "jq projector filter isolates exactly the kind:bug bug" {
    gitbug_available || skip "git-bug not installed"
    setup_gitbug_fixture
    run "$BREW_BASH" -c 'git bug bug --format json | jq -r "map(select(any(.labels[]?; . == \"kind:bug\"))) | .[].title"'
    teardown_gitbug_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"a real bug"* ]]
    [[ "$output" != *"the plan"* ]]
}

# ===========================================================================
# parse-plan-phases — restored subcommand (bug ffcf8f731b32)
# ===========================================================================

@test "parse-plan-phases emits one line per Phase heading" {
    local f
    f="$(mktemp)"
    printf '## Phase 1 — Setup\n\nBody.\n\n## Phase 2 — Implementation\n\nMore.\n\n## Phase 3 — Cleanup\n' >"$f"
    run "$BREW_BASH" "$SCRIPT" parse-plan-phases "$f"
    rm -f "$f"
    [ "$status" -eq 0 ]
    [ "$(echo "$output" | wc -l | tr -d ' ')" -eq 3 ]
    [[ "$output" == *"1 Setup"* ]]
    [[ "$output" == *"2 Implementation"* ]]
    [[ "$output" == *"3 Cleanup"* ]]
}

@test "parse-plan-phases exits 1 with no file argument" {
    run "$BREW_BASH" "$SCRIPT" parse-plan-phases
    [ "$status" -eq 1 ]
}

@test "parse-plan-phases exits 1 for a nonexistent file path" {
    run "$BREW_BASH" "$SCRIPT" parse-plan-phases /tmp/no-such-plan-file-xyzzy.md
    [ "$status" -eq 1 ]
}

# ===========================================================================
# DATE_SLUG_RE single-source agreement (Plan 2026-07-30-land-path-hardening
# Phase 6 / 2b206ff) — plan-labels emit slug, plan-cutover is_schedulable_label,
# and plan-migrate is_schedulable_label accept/reject the same fixture set.
# ===========================================================================

@test "DATE_SLUG_RE consumers agree on a shared accept/reject fixture list" {
    local root cutover migrate
    root="$(git rev-parse --show-toplevel)"
    cutover="$root/.claude/scripts/plan-cutover.sh"
    migrate="$root/.claude/scripts/plan-migrate.sh"
    # Evaluate each consumer in its own brew-bash -c so sourcing cutover then migrate
    # in one shell does not collide on their readonly IMPORT/RESOLVE vars.
    consumer_ok() {
        local script="$1" sample="$2"
        # shellcheck disable=SC2016  # single-quoted: $1/$2 expand in the inner -c shell, not here
        "$BREW_BASH" -c 'source "$1"; is_schedulable_label "$2"' _ "$script" "$sample"
    }

    local accept reject sample
    accept=(
        "2026-07-28-a-fixture-plan"
        "2026-07-30-land-path-hardening"
        "2026-01-01-x"
    )
    reject=(
        "PlanBorrowedWitnessUpgrades-DRAFT"
        "2026-07-28-trailing-"
        "2026-07-28--double"
        "not-a-date"
        "Plan3.8"
        ""
    )
    for sample in "${accept[@]}"; do
        "$BREW_BASH" "$SCRIPT" emit slug "$sample" >/dev/null
        consumer_ok "$cutover" "$sample"
        consumer_ok "$migrate" "$sample"
    done
    for sample in "${reject[@]}"; do
        run "$BREW_BASH" "$SCRIPT" emit slug "$sample"
        [ "$status" -ne 0 ]
        run consumer_ok "$cutover" "$sample"
        [ "$status" -ne 0 ]
        run consumer_ok "$migrate" "$sample"
        [ "$status" -ne 0 ]
    done
}
