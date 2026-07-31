#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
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
# Plan 2026-07-29-verified-git-bug-store-migration Phase 3 adds the `chunked`
# deadlock-workaround subcommand and its properties:
#
#   CHUNKED      — `chunked` imports every plans/*.md ONE plan per fresh git-bug
#                  process; a pristine two-plan store ends with both imported and a
#                  clean round-trip (integration, needs git-bug).
#   RESUME       — a re-run SKIPs every already-imported plan (idempotent, resumable
#                  from a wedge) — integration, needs git-bug.
#   FAIL-FAST    — a mid-loop per-plan failure STOPS the run and NAMES the wedged
#                  plan; a timeout is reported as a wedge (aa5d54f). Unit-tested by
#                  sourcing the script and injecting a failing import — no git-bug.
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

# A SECOND single-phase date-slug plan file, so the chunked loop has >1 plan to
# import one-per-process and to skip on a resume run.
SLUG2="2026-07-29-a-second-fixture-plan"
write_fixture_plan2() {
    cat >"$TMP/plans/$SLUG2.md" <<'MD'
# A second fixture plan

> **Release:** patch
> **Type:** tooling

## Phase 0 — Only

### Checklist

- [x] Done
MD
}

# =========================================================================
# Argument / dispatch guards (no git-bug needed)
# =========================================================================

@test "unknown subcommand → exit 1" {
    run "$BREW_BASH" "$CUTOVER" frobnicate
    [ "$status" -eq 1 ]
}

@test "--help → usage, exit 1" {
    run "$BREW_BASH" "$CUTOVER" --help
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
    run "$BREW_BASH" "$CUTOVER"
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
    "$BREW_BASH" "$CUTOVER" >/dev/null
    "$BREW_BASH" "$CUTOVER" >/dev/null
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
    run "$BREW_BASH" "$CUTOVER" --dry-run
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
    run "$BREW_BASH" "$CUTOVER" verify
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"KIND_PLAN_COUNT=0"* ]]
}

@test "verify --plan reports SOURCE=gitbug for an imported date-slug after cutover" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$CUTOVER" >/dev/null
    run "$BREW_BASH" "$CUTOVER" verify --plan "$SLUG"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"SOURCE=gitbug"* ]]
    [[ "$output" == *"KIND_PLAN_COUNT=1"* ]]
}

# =========================================================================
# chunked — one plan per fresh process; resumable skip-done; fail-fast wedge
# =========================================================================

@test "chunked ignites a two-plan store one plan per process; round-trip clean" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    run "$BREW_BASH" "$CUTOVER" chunked
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$after" -eq 2 ]
    [[ "$output" == *"IMPORT ${SLUG}"* ]]
    [[ "$output" == *"IMPORT ${SLUG2}"* ]]
    [[ "$output" == *"store ignited and round-trip clean"* ]]
}

@test "chunked is resumable: a re-run skips every already-imported plan" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    "$BREW_BASH" "$CUTOVER" chunked >/dev/null
    # Second run: both plans already carry a kind:plan bug, so both are SKIPped and
    # nothing is re-imported (idempotent upsert; the store count is unchanged).
    run "$BREW_BASH" "$CUTOVER" chunked
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$after" -eq 2 ]
    [[ "$output" == *"SKIP ${SLUG} (already imported)"* ]]
    [[ "$output" == *"SKIP ${SLUG2} (already imported)"* ]]
    [[ "$output" == *"imported 0, skipped 2"* ]]
}

# FAIL-FAST is unit-tested by SOURCING the script and injecting a failing per-plan
# import — deterministic and git-bug-free. The loop must STOP on the first failure
# and NAME the wedged plan; the second plan must never be attempted.
@test "chunked stops on the first per-plan failure and names the wedged plan" {
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    # shellcheck source=/dev/null
    source "$CUTOVER"
    # Stub the store-touching primitives so no git-bug is needed: git-bug is
    # "available", every store read reports the plan NOT yet imported (so the loop
    # attempts an import), and the lock wrapper just runs its command.
    gitbug_available() { return 0; }
    with_store_lock() { "$@"; }
    _read_slug_imported() { echo no; }
    # Injected import: succeed on the FIRST plan, fail on the SECOND.
    ATTEMPTS_FILE="$TMP/attempts"
    : >"$ATTEMPTS_FILE"
    import_one_chunked() {
        printf '%s\n' "$1" >>"$ATTEMPTS_FILE"
        [[ "$1" == *"$SLUG.md" ]] && return 0
        return 1
    }
    run cmd_chunked
    attempts="$(wc -l <"$ATTEMPTS_FILE" | tr -d ' ')"
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"FAILED on '${SLUG2}'"* ]]
    # exactly two imports attempted: the good first plan, then the failing second —
    # the loop STOPPED and never reached a (nonexistent) third plan.
    [ "$attempts" -eq 2 ]
}

@test "chunked reports a per-plan TIMEOUT as a named wedge (aa5d54f)" {
    setup_repo
    write_fixture_plan
    # shellcheck source=/dev/null
    source "$CUTOVER"
    gitbug_available() { return 0; }
    with_store_lock() { "$@"; }
    _read_slug_imported() { echo no; }
    # timeout's convention: exit 124 on expiry. Simulate a wedge on the sole plan.
    import_one_chunked() { return 124; }
    run cmd_chunked
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"WEDGED on '${SLUG}'"* ]]
    [[ "$output" == *"timed out"* ]]
}

# =========================================================================
# migrate — the gated live-migration entry point (Phase 5, 591b43b)
# =========================================================================
# It runs the Phase 4 verified loop (plan-migrate.sh) then the round-trip gate.

@test "migrate --timeout must be a whole number of seconds" {
    run "$BREW_BASH" "$CUTOVER" migrate --timeout notanumber
    [ "$status" -ne 0 ]
    [[ "$output" == *"whole number of seconds"* ]]
}

@test "migrate imports + verifies a two-plan store and gates on round-trip" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    run "$BREW_BASH" "$CUTOVER" migrate
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$after" -eq 2 ]
    [[ "$output" == *"MIGRATE ${SLUG} (imported + verified SOURCE=gitbug)"* ]]
    [[ "$output" == *"MIGRATE ${SLUG2} (imported + verified SOURCE=gitbug)"* ]]
    [[ "$output" == *"store migrated and round-trip clean"* ]]
}

@test "is_schedulable_label rejects an un-labeled DRAFT (excluded from the work-list)" {
    # shellcheck source=/dev/null
    source "$CUTOVER"
    run is_schedulable_label "2026-07-28-a-fixture-plan"
    [ "$status" -eq 0 ]
    run is_schedulable_label "PlanBorrowedWitnessUpgrades-DRAFT"
    [ "$status" -ne 0 ]
    # Byte-identical to plan-labels.sh DATE_SLUG_RE: a loose tail the strict
    # downstream `emit slug` gate rejects must NOT be admitted here.
    run is_schedulable_label "2026-07-28-trailing-"
    [ "$status" -ne 0 ]
    run is_schedulable_label "2026-07-28--double"
    [ "$status" -ne 0 ]
}

@test "migrate is resumable: a re-run skips every already-verified plan" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    "$BREW_BASH" "$CUTOVER" migrate >/dev/null
    run "$BREW_BASH" "$CUTOVER" migrate
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$after" -eq 2 ]
    [[ "$output" == *"SKIP ${SLUG} (already verified SOURCE=gitbug)"* ]]
    [[ "$output" == *"store migrated and round-trip clean"* ]]
}
