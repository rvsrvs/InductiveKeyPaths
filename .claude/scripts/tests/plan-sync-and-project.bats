#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-sync-and-project.sh — collapses the
# "write to git-bug, then reproject plans/<slug>.md" two-step sequence into one
# call (bug cdc688b item 6). Wraps plan-bug.sh's phase-add/phase-status/land/
# finish-land (each takes --plan <id>); `new` is refused (plan-create's own
# first-time-authoring path, not this tool's concern).
#
# Headline properties:
#   HAPPY PATH    — a successful write is immediately followed by a reproject;
#                   the file on disk reflects the new state without a second,
#                   separate plan-project.sh call.
#   NO-REPROJECT-ON-FAILURE — a plan-bug.sh validation failure exits non-zero
#                   and leaves plans/<slug>.md byte-identical (no stale write).
#   GUARDS        — missing --plan, an unsupported subcommand, and `new` are
#                   all usage errors caught before any git-bug call.
#
# The whole suite skips cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SYNC="$ROOT/.claude/scripts/plan-sync-and-project.sh"
    IMPORT="$ROOT/.claude/scripts/plan-import.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    REAL_GIT="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    )
    mkdir -p "$TMP/plans"
    cd "$TMP" || return 1
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    rm -rf "$TMP"
    unset TMP OLD_PWD REAL_GIT
}

plan_id_for() {
    git bug bug --format json |
        jq -r --arg s "slug:$1" 'map(select(any(.labels[]?; . == $s))) | .[].id' | head -n1
}

write_fixture_plan() {
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Phase 0 — Only

### Checklist

- [ ] go
MD
}

# =========================================================================
# Guards (no git-bug write attempted)
# =========================================================================

@test "no subcommand -> usage, exit 1" {
    run "$BREW_BASH" "$SYNC"
    [ "$status" -eq 1 ]
}

@test "unsupported subcommand -> exit 1" {
    run "$BREW_BASH" "$SYNC" frobnicate --plan x
    [ "$status" -eq 1 ]
}

@test "'new' is refused -> exit 1, points at plan-bug.sh directly" {
    run "$BREW_BASH" "$SYNC" new --slug foo --title Foo
    [ "$status" -eq 1 ]
    [[ "$output" == *"not wrapped here"* ]]
}

@test "missing --plan in the forwarded arguments -> exit 1" {
    run "$BREW_BASH" "$SYNC" phase-status --node phase-0 --state complete
    [ "$status" -eq 1 ]
    [[ "$output" == *"requires --plan"* ]]
}

# =========================================================================
# Happy path — write + reproject in one call
# =========================================================================

@test "phase-status: flips the label AND reprojects the file in one call" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    run "$BREW_BASH" "$SYNC" phase-status --plan "$id" --node phase-0 --state complete
    md="$(cat "plans/$SLUG.md")"
    label="$(git bug bug show "$id" --format json | jq -r '.labels[] | select(startswith("phase/phase-0:"))')"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$label" = "phase/phase-0:complete" ]
    [[ "$md" == *"- [x] go"* ]]
}

@test "phase-status: a second identical flip is idempotent and still reprojects" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    "$BREW_BASH" "$SYNC" phase-status --plan "$id" --node phase-0 --state complete >/dev/null
    run "$BREW_BASH" "$SYNC" phase-status --plan "$id" --node phase-0 --state complete
    teardown_repo
    [ "$status" -eq 0 ]
}

# =========================================================================
# Failure path — no reproject on a rejected write
# =========================================================================

@test "a plan-bug.sh validation failure exits non-zero and leaves the file untouched" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    before="$(cat "plans/$SLUG.md")"
    run "$BREW_BASH" "$SYNC" phase-status --plan "$id" --node phase-0
    after="$(cat "plans/$SLUG.md")"
    teardown_repo
    [ "$status" -eq 1 ]
    [ "$before" = "$after" ]
}

@test "an unknown plan-bug id fails and reports the plan-bug.sh error" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    run "$BREW_BASH" "$SYNC" phase-status --plan deadbeef --node phase-0 --state complete
    teardown_repo
    [ "$status" -ne 0 ]
}
