#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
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
# All git-bug-fixture tests share one hermetic store per file (setup_file) instead
# of one per test. Two properties in this file are NOT delta-expressible — "the
# store has NEVER been ignited" (KIND_PLAN_COUNT=0) and "this is the first plan
# this store has ever seen" (before-count is 0) — so those two tests ("verify on an
# un-ignited store", "cutover ignites a pristine store") are ordered FIRST among
# the fixture tests, before any other test creates a plan-bug, and keep their
# original absolute assertions. Every other test uses a unique per-test slug (a
# plan-bug's identity is its slug; reusing one literal slug across tests, as the
# original per-test-fixture file did, would make a later test's cutover see the
# earlier test's plan-bug as "already imported" instead of exercising a fresh
# ignition) and scopes its count checks either to that slug specifically
# (slug_plan_count) or to a before/after delta of the global kind_plan_count —
# never to an absolute global count, which only a pristine store can guarantee.
#
# The whole suite skips cleanly on a host without git-bug.

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# setup_file runs ONCE for the whole file (bats-core), in a separate process from
# every setup()/@test/teardown() — builds the hermetic repo + plans/ dir once into
# $BATS_FILE_TMPDIR instead of every fixture test separately paying git-init + a
# cold `git bug user new`. Must never fail the whole file on a host without
# git-bug: individual tests still gate on gitbug_available || skip.
setup_file() {
    gitbug_available || return 0
    REAL_GIT="$(command -v git)"
    (
        cd "$BATS_FILE_TMPDIR" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    ) || true
    mkdir -p "$BATS_FILE_TMPDIR/plans"
    return 0
}

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    CUTOVER="$ROOT/.claude/scripts/plan-cutover.sh"
}

# enter_fixture / leave_fixture — cd into the already-initialized file-level
# fixture (built once by setup_file). No git-bug init work happens here, but the
# plans/ DIRECTORY is cleared on every entry: plan-cutover.sh's plain / chunked /
# migrate invocations scan the whole plans/*.md listing, not a single targeted
# file, so a leftover file from an earlier test (e.g. the dry-run test's, which
# is deliberately never imported) would otherwise get swept up and imported by
# ANY later test's plain cutover call. The git-bug STORE stays shared/accumulated
# across tests (that's the actual performance win); only the cheap filesystem
# side needs a fresh directory per test, since resetting it costs nothing in
# git-bug subprocess overhead. TMP is kept as the name the stubbed (no-real-
# git-bug) tests use for their own scratch files.
enter_fixture() {
    OLD_PWD="$PWD"
    TMP="$BATS_FILE_TMPDIR"
    cd "$TMP" || return 1
    rm -f plans/*.md
}

leave_fixture() {
    cd "$OLD_PWD" || return 1
    unset OLD_PWD
}

# write_fixture_plan <slug> [<title>] — a single-phase date-slug plan file the
# importer accepts, written under the shared fixture's plans/ dir.
write_fixture_plan() {
    local slug="$1" title="${2:-A fixture plan}"
    cat >"plans/${slug}.md" <<MD
# ${title}

> **Release:** patch
> **Type:** tooling

## Phase 0 — Only

### Checklist

- [x] Done
MD
}

# kind_plan_count — GLOBAL count of kind:plan bugs in the store. Only safe to
# assert an absolute value against when the store is known-pristine (the two
# ordering-dependent tests, below); every other test uses this only as a
# before/after delta, or uses slug_plan_count for a slug-scoped count instead.
kind_plan_count() {
    git bug bug --format json | jq '[.[] | select(any(.labels[]?; . == "kind:plan"))] | length'
}

# slug_plan_count <slug> — count of kind:plan bugs carrying slug:<slug>, scoped
# to one test's own plan regardless of how many other slugs exist in the shared
# store.
slug_plan_count() {
    git bug bug --format json | jq --arg s "slug:$1" '[.[] | select(any(.labels[]?; . == $s))] | length'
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

@test "chunked --status is documented on the usage line" {
    run "$BREW_BASH" "$CUTOVER" --help
    [ "$status" -eq 1 ]
    [[ "$output" == *"--status"* ]]
    [[ "$output" == *"chunked"* ]]
}

# =========================================================================
# Ordering-dependent: these two assert an ABSOLUTE global count and so MUST
# run first among the fixture tests, before any other test creates a plan-bug.
# =========================================================================

@test "verify on an un-ignited store exits non-zero" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    run "$BREW_BASH" "$CUTOVER" verify
    status_r="$status"
    output_r="$output"
    leave_fixture

    [ "$status_r" -ne 0 ]
    [[ "$output_r" == *"KIND_PLAN_COUNT=0"* ]]
}

@test "cutover ignites a pristine store: a kind:plan bug appears and round-trip passes" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    slug="2026-07-28-fixture-ignites"
    write_fixture_plan "$slug"
    before="$(kind_plan_count)"
    run "$BREW_BASH" "$CUTOVER"
    status_r="$status"
    output_r="$output"
    after="$(kind_plan_count)"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$before" -eq 0 ]
    [ "$after" -eq 1 ]
    [[ "$output_r" == *"store ignited and round-trip clean"* ]]
}

# =========================================================================
# Everything below: unique per-test slug, scoped/delta counts (safe in any order)
# =========================================================================

@test "cutover is idempotent (a second run creates no duplicate plan-bug)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    slug="2026-07-28-fixture-idempotent"
    write_fixture_plan "$slug"
    "$BREW_BASH" "$CUTOVER" >/dev/null
    "$BREW_BASH" "$CUTOVER" >/dev/null
    n="$(slug_plan_count "$slug")"
    leave_fixture

    [ "$n" -eq 1 ]
}

# =========================================================================
# --dry-run writes nothing
# =========================================================================

@test "cutover --dry-run writes no plan-bug but reports the planned import" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    slug="2026-07-28-fixture-dryrun"
    write_fixture_plan "$slug"
    run "$BREW_BASH" "$CUTOVER" --dry-run
    status_r="$status"
    output_r="$output"
    after="$(slug_plan_count "$slug")"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$after" -eq 0 ]
    [[ "$output_r" == *"dry-run only — store unchanged"* ]]
}

# =========================================================================
# verify reports state; SOURCE=gitbug for an imported date-slug
# =========================================================================

@test "verify --plan reports SOURCE=gitbug for an imported date-slug after cutover" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    slug="2026-07-28-fixture-verify"
    write_fixture_plan "$slug"
    before="$(kind_plan_count)"
    "$BREW_BASH" "$CUTOVER" >/dev/null
    run "$BREW_BASH" "$CUTOVER" verify --plan "$slug"
    status_r="$status"
    output_r="$output"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [[ "$output_r" == *"SOURCE=gitbug"* ]]
    # cutover imported exactly this test's own new plan, so the global count the
    # script reports is this test's own before-snapshot plus one.
    [[ "$output_r" == *"KIND_PLAN_COUNT=$((before + 1))"* ]]
}

# =========================================================================
# chunked — one plan per fresh process; resumable skip-done; fail-fast wedge
# =========================================================================

@test "chunked ignites a two-plan store one plan per process; round-trip clean" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    slug1="2026-07-28-fixture-chunked-a"
    slug2="2026-07-28-fixture-chunked-b"
    write_fixture_plan "$slug1"
    write_fixture_plan "$slug2"
    before="$(kind_plan_count)"
    run "$BREW_BASH" "$CUTOVER" chunked
    status_r="$status"
    output_r="$output"
    after="$(kind_plan_count)"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$((after - before))" -eq 2 ]
    [[ "$output_r" == *"IMPORT ${slug1}"* ]]
    [[ "$output_r" == *"IMPORT ${slug2}"* ]]
    [[ "$output_r" == *"store ignited and round-trip clean"* ]]
}

@test "chunked is resumable: a re-run skips every already-imported plan" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    slug1="2026-07-28-fixture-resume-a"
    slug2="2026-07-28-fixture-resume-b"
    write_fixture_plan "$slug1"
    write_fixture_plan "$slug2"
    before="$(kind_plan_count)"
    "$BREW_BASH" "$CUTOVER" chunked >/dev/null
    # Second run: both plans already carry a kind:plan bug, so both are SKIPped and
    # nothing is re-imported (idempotent upsert; the count added by this test stays
    # at 2 — no further growth on the second run).
    run "$BREW_BASH" "$CUTOVER" chunked
    status_r="$status"
    output_r="$output"
    after="$(kind_plan_count)"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$((after - before))" -eq 2 ]
    [[ "$output_r" == *"SKIP ${slug1} (already imported)"* ]]
    [[ "$output_r" == *"SKIP ${slug2} (already imported)"* ]]
    [[ "$output_r" == *"imported 0, skipped 2"* ]]
}

# FAIL-FAST is unit-tested by SOURCING the script and injecting a failing per-plan
# import — deterministic and git-bug-free (every store-touching function below is
# stubbed, so this never touches the shared fixture's real git-bug store; it only
# needs the shared plans/ directory to exist).
@test "chunked stops on the first per-plan failure and names the wedged plan" {
    enter_fixture

    slug1="2026-07-28-fixture-failfast-a"
    slug2="2026-07-28-fixture-failfast-b"
    write_fixture_plan "$slug1"
    write_fixture_plan "$slug2"
    # shellcheck source=/dev/null
    source "$CUTOVER"
    # Stub the store-touching primitives so no git-bug is needed: git-bug is
    # "available", every store read reports the plan NOT yet imported (so the loop
    # attempts an import), and the lock wrapper just runs its command.
    gitbug_available() { return 0; }
    with_store_lock() { "$@"; }
    _read_slug_imported() { echo no; }
    # Injected import: succeed on the FIRST plan, fail on the SECOND.
    ATTEMPTS_FILE="$(mktemp)"
    : >"$ATTEMPTS_FILE"
    import_one_chunked() {
        printf '%s\n' "$1" >>"$ATTEMPTS_FILE"
        [[ "$1" == *"$slug1.md" ]] && return 0
        return 1
    }
    run cmd_chunked
    status_r="$status"
    output_r="$output"
    attempts="$(wc -l <"$ATTEMPTS_FILE" | tr -d ' ')"
    rm -f "$ATTEMPTS_FILE"
    leave_fixture

    [ "$status_r" -ne 0 ]
    [[ "$output_r" == *"FAILED on '${slug2}'"* ]]
    # exactly two imports attempted: the good first plan, then the failing second —
    # the loop STOPPED and never reached a (nonexistent) third plan.
    [ "$attempts" -eq 2 ]
}

@test "chunked reports a per-plan TIMEOUT as a named wedge (aa5d54f)" {
    enter_fixture

    slug="2026-07-28-fixture-timeout"
    write_fixture_plan "$slug"
    # shellcheck source=/dev/null
    source "$CUTOVER"
    gitbug_available() { return 0; }
    with_store_lock() { "$@"; }
    _read_slug_imported() { echo no; }
    # timeout's convention: exit 124 on expiry. Simulate a wedge on the sole plan.
    import_one_chunked() { return 124; }
    run cmd_chunked
    status_r="$status"
    output_r="$output"
    leave_fixture

    [ "$status_r" -ne 0 ]
    [[ "$output_r" == *"WEDGED on '${slug}'"* ]]
    [[ "$output_r" == *"timed out"* ]]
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
    enter_fixture

    slug1="2026-07-28-fixture-migrate-a"
    slug2="2026-07-28-fixture-migrate-b"
    write_fixture_plan "$slug1"
    write_fixture_plan "$slug2"
    before="$(kind_plan_count)"
    run "$BREW_BASH" "$CUTOVER" migrate
    status_r="$status"
    output_r="$output"
    after="$(kind_plan_count)"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$((after - before))" -eq 2 ]
    [[ "$output_r" == *"MIGRATE ${slug1} (imported + verified SOURCE=gitbug)"* ]]
    [[ "$output_r" == *"MIGRATE ${slug2} (imported + verified SOURCE=gitbug)"* ]]
    [[ "$output_r" == *"store migrated and round-trip clean"* ]]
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
    enter_fixture

    slug1="2026-07-28-fixture-migrate-resume-a"
    slug2="2026-07-28-fixture-migrate-resume-b"
    write_fixture_plan "$slug1"
    write_fixture_plan "$slug2"
    before="$(kind_plan_count)"
    "$BREW_BASH" "$CUTOVER" migrate >/dev/null
    run "$BREW_BASH" "$CUTOVER" migrate
    status_r="$status"
    output_r="$output"
    after="$(kind_plan_count)"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$((after - before))" -eq 2 ]
    [[ "$output_r" == *"SKIP ${slug1} (already verified SOURCE=gitbug)"* ]]
    [[ "$output_r" == *"store migrated and round-trip clean"* ]]
}
