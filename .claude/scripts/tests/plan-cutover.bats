#!/usr/bin/env bats
# Tests for .claude/scripts/plan-cutover.sh — the store-IGNITION step for the
# plan-tracking CRDT DAG (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 2,
# Decision D2).
#
# The properties Phase 2 requires, as executable fixtures:
#
#   CUTOVER      — a pristine (empty) store, ignited from a fixture plans/*.md,
#                  ends holding a kind:plan bug and passing round-trip. A second
#                  cutover is a no-op (idempotent D2): no duplicate plan-bug.
#   GATE-ORDER   — the round-trip gate runs AFTER import (it reports MISMATCH for a
#                  not-yet-imported plan, so it cannot precede the first ignition);
#                  a clean ignition therefore exits 0.
#   VERIFY       — `verify` reports KIND_PLAN_COUNT and, with --plan, SOURCE=gitbug
#                  for an imported date-slug; it exits non-zero on an un-ignited
#                  store.
#   DRY-RUN      — --dry-run writes nothing (no kind:plan bug appears) but reports
#                  what import/retro-label would do.
#
# The whole suite skips cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    CUTOVER="$ROOT/.claude/scripts/plan-cutover.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a plans/ dir (mirrors
# plan-import.bats). Each cutover call inside runs against THIS empty store, so
# ignition here never touches the developer's real store.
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

# A single-phase date-slug plan file the importer accepts.
write_fixture_plan() {
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

## Phase 0 — Only

### Checklist

- [x] Done
MD
}

kind_plan_count() {
    git bug bug --format json | jq '[.[] | select(any(.labels[]?; . == "kind:plan"))] | length'
}

# =========================================================================
# Argument / dispatch guards (no git-bug needed)
# =========================================================================

@test "unknown subcommand → exit 1" {
    run bash "$CUTOVER" frobnicate
    [ "$status" -eq 1 ]
}

@test "--help → usage, exit 1" {
    run bash "$CUTOVER" --help
    [ "$status" -eq 1 ]
}

# =========================================================================
# cutover ignites an empty store; a second run is a no-op (idempotent)
# =========================================================================

@test "cutover ignites a pristine store: a kind:plan bug appears and round-trip passes" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    before="$(kind_plan_count)"
    run bash "$CUTOVER"
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$before" -eq 0 ]
    [ "$after" -eq 1 ]
    [[ "$output" == *"store ignited and round-trip clean"* ]]
}

@test "cutover is idempotent (a second run creates no duplicate plan-bug)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    bash "$CUTOVER" >/dev/null
    bash "$CUTOVER" >/dev/null
    n="$(git bug bug --format json | jq --arg s "slug:$SLUG" '[.[] | select(any(.labels[]?; . == $s))] | length')"
    teardown_repo
    [ "$n" -eq 1 ]
}

# =========================================================================
# --dry-run writes nothing
# =========================================================================

@test "cutover --dry-run writes no plan-bug but reports the planned import" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    run bash "$CUTOVER" --dry-run
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$after" -eq 0 ]
    [[ "$output" == *"dry-run only — store unchanged"* ]]
}

# =========================================================================
# verify reports state; SOURCE=gitbug for an imported date-slug
# =========================================================================

@test "verify on an un-ignited store exits non-zero" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    run bash "$CUTOVER" verify
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"KIND_PLAN_COUNT=0"* ]]
}

@test "verify --plan reports SOURCE=gitbug for an imported date-slug after cutover" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    bash "$CUTOVER" >/dev/null
    run bash "$CUTOVER" verify --plan "$SLUG"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"SOURCE=gitbug"* ]]
    [[ "$output" == *"KIND_PLAN_COUNT=1"* ]]
}
