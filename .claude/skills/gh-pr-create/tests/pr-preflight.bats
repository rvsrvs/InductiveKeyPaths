#!/usr/bin/env bats
# Tests for gh-pr-create/scripts/pr-preflight.sh — the extracted Steps 2–5 derivation
# (confirm-pushed / detect-base / rebase-freshness / existing-PR / commit material).
#
# Each test builds a throwaway repo with a bare `origin`, on a `wt/*` branch so BASE pins to
# master deterministically (the wt/* rule needs no gh). `gh pr view` in a repo with no GitHub
# remote fails, so EXISTING_PR is a stable `false` regardless of whether gh is installed.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ORIGIN="$(mktemp -d)"
    git init -q --bare "$ORIGIN"
    WORK="$(mktemp -d)"
    cd "$WORK"
    git init -q
    git config user.email t@example.com
    git config user.name tester
    git remote add origin "$ORIGIN"
    # Base branch: master, pushed to origin.
    git checkout -q -b master
    printf 'base\n' > f.txt
    git add -A
    git commit -qm "base commit"
    git push -q origin master
    # Feature branch on a wt/* name (→ BASE=master, no gh needed).
    git checkout -q -b wt/test
    printf 'feature\n' >> f.txt
    git commit -qam "feature: add a line"
}

teardown() {
    cd /
    rm -rf "$ORIGIN" "$WORK"
}

# ---------------------------------------------------------------------------
# All clear — pushed, rebased, no existing PR
# ---------------------------------------------------------------------------

@test "all clear: pushed, rebased, no PR" {
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" BRANCH)" = "wt/test" ]
    [ "$(emitted "$output" REMOTE_EXISTS)" = "true" ]
    [ "$(emitted "$output" UNPUSHED)" = "0" ]
    [ "$(emitted "$output" BASE)" = "master" ]
    [ "$(emitted "$output" BASE_REF)" = "origin/master" ]
    [ "$(emitted "$output" BEHIND_BASE)" = "0" ]
    [ "$(emitted "$output" EXISTING_PR)" = "false" ]
    [ "$(emitted "$output" COMMIT_COUNT)" = "1" ]
}

# ---------------------------------------------------------------------------
# Unpushed commits — remote exists but HEAD is ahead
# ---------------------------------------------------------------------------

@test "unpushed commits: UNPUSHED greater than 0" {
    git push -q origin wt/test
    printf 'more\n' >> f.txt
    git commit -qam "feature: another line"
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" REMOTE_EXISTS)" = "true" ]
    [ "$(emitted "$output" UNPUSHED)" = "1" ]
}

# ---------------------------------------------------------------------------
# Branch never pushed — no origin/<branch>
# ---------------------------------------------------------------------------

@test "no remote branch: REMOTE_EXISTS=false, UNPUSHED=0" {
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" REMOTE_EXISTS)" = "false" ]
    [ "$(emitted "$output" UNPUSHED)" = "0" ]
}

# ---------------------------------------------------------------------------
# Behind base — origin/master advanced after the branch was cut
# ---------------------------------------------------------------------------

@test "behind base: BEHIND_BASE greater than 0" {
    git push -q origin wt/test
    # Advance origin/master past wt/test.
    git checkout -q master
    printf 'master-advances\n' >> f.txt
    git commit -qam "master: later work"
    git push -q origin master
    git checkout -q wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" BEHIND_BASE)" = "1" ]
}

# ---------------------------------------------------------------------------
# Commit material sections are emitted for drafting
# ---------------------------------------------------------------------------

@test "commit material: COMMITS / MESSAGES / RECENT BASE sections present" {
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"===COMMITS (oneline, origin/master..HEAD)==="* ]]
    [[ "$output" == *"===MESSAGES (full, origin/master..HEAD)==="* ]]
    [[ "$output" == *"===RECENT BASE (style reference)==="* ]]
    [[ "$output" == *"feature: add a line"* ]]
}

# ---------------------------------------------------------------------------
# Bad input
# ---------------------------------------------------------------------------

@test "unexpected argument: exits 1" {
    run "$BREW_BASH" "$PR_PREFLIGHT" --bogus
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Plan-final land-prep gates
# ---------------------------------------------------------------------------

# Minimal date-slug plan: final phase complete, Landed placeholder → require land-prep.
write_final_unstamped_plan() {
    mkdir -p plans
    cat >plans/2026-08-02-example-tooling-plan.md <<'MD'
# Example tooling plan

> **Release:** patch
> **Landed:** _assigned at land_

## Overview

This is a tooling/meta plan for gate tests.

## Phase 1 — Work

### Checklist

- [x] done

## Phase 2 — Commit & Tag

### Checklist

- [x] committed
- [x] ready to land
MD
    git add plans/2026-08-02-example-tooling-plan.md
    git commit -qm "Add example tooling plan ready to land"
}

@test "land-prep required: final phase complete and Landed placeholder" {
    write_final_unstamped_plan
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" LAND_PREP_REQUIRED)" = "true" ]
    [ "$(emitted "$output" LAND_PREP_PLAN)" = "2026-08-02-example-tooling-plan" ]
    [ "$(emitted "$output" LAND_PREP_FINAL_PHASE)" = "2" ]
    [ "$(emitted "$output" PLAN_FINAL)" = "false" ]
    [[ "$output" == *"LAND_PREP_HINT="* ]]
}

@test "land-prep not required: final phase incomplete" {
    mkdir -p plans
    cat >plans/2026-08-02-wip-tooling-plan.md <<'MD'
# WIP tooling plan

> **Release:** patch
> **Landed:** _assigned at land_

## Phase 1 — Work

### Checklist

- [x] done

## Phase 2 — Commit & Tag

### Checklist

- [x] committed
- [ ] not ready
MD
    git add plans/2026-08-02-wip-tooling-plan.md
    git commit -qm "WIP plan mid-flight"
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" LAND_PREP_REQUIRED)" = "false" ]
    [ "$(emitted "$output" PLAN_FINAL)" = "false" ]
}

@test "plan-final ready: land-prep squash subject on HEAD" {
    git push -q origin wt/test
    # Empty commit with the canonical land-prep subject (em-dash).
    git commit -q --allow-empty -m "Plan 2026-08-02-example-tooling-plan · Phase 2 — land 0.3.25"
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" PLAN_LABEL)" = "2026-08-02-example-tooling-plan" ]
    [ "$(emitted "$output" FINAL_PHASE)" = "2" ]
    [ "$(emitted "$output" PROSPECTIVE_VERSION)" = "0.3.25" ]
    [ "$(emitted "$output" LAND_PREP_REQUIRED)" = "false" ]
}

@test "non-plan branch: land-prep gates false" {
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" LAND_PREP_REQUIRED)" = "false" ]
    [ "$(emitted "$output" PLAN_FINAL)" = "false" ]
}
