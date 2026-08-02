#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-migrate.sh — the PER-PLAN VERIFIED migration loop
# (Plan 2026-07-29-verified-git-bug-store-migration-and-mechanical-land, Phase 4,
# Decision D1).
#
# The properties Phase 4 requires, as executable fixtures:
#
#   MIGRATE      — a pristine two-plan store, run through the verified loop, ends
#                  with both plans imported AND each three-way-verified; the loop
#                  advances only on a full verify (integration, needs git-bug).
#   RESUME       — a re-run SKIPs every already-verified plan (idempotent, resumable
#                  from a wedge; the store count is unchanged) — integration.
#   FAIL-FAST    — a per-plan verify (or import) failure STOPS the run and NAMES the
#                  wedged plan; the next plan is never attempted. Unit-tested by
#                  SOURCING the script and injecting a failing verify — no git-bug.
#   ROUTE        — route_after_verify's advance/stop/skip contract holds against the
#                  checked-in route fixture (via the route-verify harness).
#   STATUS       — --status reports MIGRATED/TOTAL and exits non-zero while any plan
#                  is still SOURCE=file.
#
# The integration cases skip cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    MIGRATE="$ROOT/.claude/scripts/plan-migrate.sh"
    ASSERT_ROUTE="$ROOT/.claude/skills/route-verify/scripts/assert-route.sh"
    ROUTE_FIXTURE="$ROOT/.claude/scripts/tests/fixtures/plan-migrate-route.contract"
    SLUG="2026-07-28-a-fixture-plan"
    SLUG2="2026-07-29-a-second-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a plans/ dir (mirrors
# plan-cutover.bats). Each loop call inside runs against THIS empty store, so a
# migration here never touches the developer's real store.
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

# A single-phase date-slug plan file the importer accepts and the projector can
# round-trip byte-stably.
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

kind_plan_count() {
    git bug bug --format json | jq '[.[] | select(any(.labels[]?; . == "kind:plan"))] | length'
}

# =========================================================================
# Argument / dispatch guards (no git-bug needed)
# =========================================================================

@test "unknown subcommand → exit 1" {
    run "$BREW_BASH" "$MIGRATE" frobnicate
    [ "$status" -eq 1 ]
}

@test "--help → usage, exit 1" {
    run "$BREW_BASH" "$MIGRATE" --help
    [ "$status" -eq 1 ]
}

@test "--timeout must be a whole number of seconds" {
    run "$BREW_BASH" "$MIGRATE" --timeout notanumber
    [ "$status" -ne 0 ]
    [[ "$output" == *"whole number of seconds"* ]]
}

# =========================================================================
# ROUTE — advance/stop/skip contract via the route-verify harness
# =========================================================================

@test "route_after_verify contract holds (advance/stop/skip)" {
    run "$BREW_BASH" "$ASSERT_ROUTE" "$MIGRATE" "$ROUTE_FIXTURE"
    [ "$status" -eq 0 ]
    [[ "$output" == *"ROUTE CONTRACTS:"* ]]
    [[ "$output" == *"passed"* ]]
}

# =========================================================================
# MIGRATE — the verified loop imports + three-way-verifies each plan
# =========================================================================

@test "migrate imports + verifies a two-plan store; advances on each" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    before="$(kind_plan_count)"
    run "$BREW_BASH" "$MIGRATE"
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$before" -eq 0 ]
    [ "$after" -eq 2 ]
    [[ "$output" == *"MIGRATE ${SLUG} (imported + verified SOURCE=gitbug)"* ]]
    [[ "$output" == *"MIGRATE ${SLUG2} (imported + verified SOURCE=gitbug)"* ]]
    [[ "$output" == *"all plans verify SOURCE=gitbug"* ]]
}

# =========================================================================
# RESUME — a re-run skips every already-verified plan (idempotent)
# =========================================================================

@test "migrate is idempotent + resumable: a re-run skips every verified plan" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    "$BREW_BASH" "$MIGRATE" >/dev/null
    run "$BREW_BASH" "$MIGRATE"
    after="$(kind_plan_count)"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$after" -eq 2 ]
    [[ "$output" == *"SKIP ${SLUG} (already verified SOURCE=gitbug)"* ]]
    [[ "$output" == *"SKIP ${SLUG2} (already verified SOURCE=gitbug)"* ]]
    [[ "$output" == *"migrated 0, skipped 2"* ]]
}

# =========================================================================
# STATUS — reports progress; exits non-zero while any plan is SOURCE=file
# =========================================================================

@test "--status exits non-zero on an un-migrated store and lists pending plans" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    run "$BREW_BASH" "$MIGRATE" --status
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"MIGRATED=0"* ]]
    [[ "$output" == *"TOTAL=1"* ]]
    [[ "$output" == *"${SLUG}"* ]]
}

@test "--status exits 0 once every plan verifies SOURCE=gitbug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$MIGRATE" >/dev/null
    run "$BREW_BASH" "$MIGRATE" --status
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"MIGRATED=1"* ]]
    [[ "$output" == *"all 1 plan(s) verify SOURCE=gitbug"* ]]
}

# =========================================================================
# FAIL-FAST — a per-plan VERIFY failure stops the run and names the plan
# =========================================================================
# Unit-tested by SOURCING the script and injecting a failing verify on the SECOND
# plan — deterministic and git-bug-free. The loop must STOP on the first failure
# and NAME the wedged plan; the second import must never lead to a third plan.

@test "migrate stops on the first per-plan VERIFY failure and names the plan" {
    setup_repo
    write_fixture_plan
    write_fixture_plan2
    # shellcheck source=/dev/null
    source "$MIGRATE"
    # Stub the store-touching primitives so no git-bug is needed. git-bug is
    # "available"; every import succeeds; verify_one succeeds for the FIRST plan and
    # fails for the SECOND — so the loop advances the first, then STOPS on the second.
    gitbug_available() { return 0; }
    import_one() { return 0; }
    VERIFY_CALLS="$TMP/verify-calls"
    : >"$VERIFY_CALLS"
    verify_one() {
        printf '%s\n' "$1" >>"$VERIFY_CALLS"
        [[ "$1" == "$SLUG" ]] && return 0
        return 1
    }
    run cmd_migrate
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"FAILED on '${SLUG2}'"* ]]
    [[ "$output" == *"verify did not hold"* ]]
}

# =========================================================================
# WORK-LIST — an un-labeled DRAFT is excluded (it stays SOURCE=file by design)
# =========================================================================
# A queued/unnumbered DRAFT (basename is not a date-slug) claims no label the
# importer can key on, so the migration work-list must skip it — otherwise the
# loop fail-fasts on a non-plan. Unit-tested by SOURCING the script (no git-bug):
# plan_files must emit the date-slug fixture and NOT the DRAFT.

@test "plan_files excludes an un-schedulable DRAFT (not a date-slug)" {
    setup_repo
    write_fixture_plan
    cat >"$TMP/plans/PlanBorrowedWitnessUpgrades-DRAFT.md" <<'MD'
# A queued draft — claims no label and no version
MD
    # shellcheck source=/dev/null
    source "$MIGRATE"
    run plan_files
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$SLUG.md"* ]]
    [[ "$output" != *"PlanBorrowedWitnessUpgrades-DRAFT"* ]]
}

@test "is_schedulable_label accepts a date-slug and rejects a DRAFT" {
    # shellcheck source=/dev/null
    source "$MIGRATE"
    run is_schedulable_label "2026-07-28-a-fixture-plan"
    [ "$status" -eq 0 ]
    run is_schedulable_label "PlanBorrowedWitnessUpgrades-DRAFT"
    [ "$status" -ne 0 ]
    # Byte-identical to plan-labels.sh DATE_SLUG_RE: a loose tail the strict
    # downstream `emit slug` gate rejects must NOT be admitted here (else the loop
    # fail-fast-wedges on a name import silently SKIPs).
    run is_schedulable_label "2026-07-28-trailing-"
    [ "$status" -ne 0 ]
    run is_schedulable_label "2026-07-28--double"
    [ "$status" -ne 0 ]
}

@test "migrate stops on the first per-plan IMPORT timeout and names it a wedge" {
    setup_repo
    write_fixture_plan
    # shellcheck source=/dev/null
    source "$MIGRATE"
    gitbug_available() { return 0; }
    verify_one() { return 1; } # never yet verified → the loop attempts an import
    import_one() { return 124; } # timeout convention → a named wedge
    run cmd_migrate
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"WEDGED on '${SLUG}'"* ]]
    [[ "$output" == *"timed out"* ]]
}

@test "resume_log_append writes timestamped KIND slug lines" {
    # shellcheck source=/dev/null
    source "$ROOT/.claude/scripts/plan-migrate.sh"
    tmp="$(mktemp)"
    resume_log_append "$tmp" SKIP "2026-01-01-example"
    resume_log_append "$tmp" MIGRATE "2026-01-02-example"
    grep -E '^[0-9T:Z-]+ SKIP 2026-01-01-example$' "$tmp"
    grep -E '^[0-9T:Z-]+ MIGRATE 2026-01-02-example$' "$tmp"
    rm -f "$tmp"
}
