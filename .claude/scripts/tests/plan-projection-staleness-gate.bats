#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-projection-staleness-gate.sh — the commit-time
# staleness gate for plans/*.md and plans/INDEX.md (bug cdc688b item 5).
#
# Verifies: a staged plans/*.md whose content byte-matches a fresh
# plan-project.sh render passes; a staged hand-edit that diverges from the
# live git-bug render is caught (exit 1, STALE message); a slug with no
# plan-bug yet (first-time authoring) is skipped, not failed; the no-args form
# auto-detects the staged plans/* set via git diff --cached.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    GATE="$ROOT/.claude/scripts/plan-projection-staleness-gate.sh"
    IMPORT="$ROOT/.claude/scripts/plan-import.sh"
    REIMPORT="$ROOT/.claude/scripts/plan-reimport.sh"
    PROJECT="$ROOT/.claude/scripts/plan-project.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a committed plans/ dir —
# the gate diffs against HEAD/index, so the fixture must be a real git repo
# with at least one commit.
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

write_fixture_plan() {
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

An overview section.

## Phase 1 — Grammar

### Checklist

- [ ] Task one
MD
}

# git_add_and_commit <path> — stage and commit a file so `git show ":$path"`
# (the gate's read path) resolves it, mirroring a real repo where plans/*.md
# is tracked.
commit_path() {
    git add "$1"
    git commit -q -m "fixture: $1"
}

@test "no plans/*.md staged -> exit 0, no output" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    run "$BREW_BASH" "$GATE"
    teardown_repo
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "staged content matching a fresh render passes" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    commit_path "plans/$SLUG.md"
    run "$BREW_BASH" "$GATE" "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "a staged hand-edit that diverges from git-bug is caught (STALE, exit 1)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    commit_path "plans/$SLUG.md"
    printf '\nHAND-EDITED LINE NEVER PUSHED TO GIT-BUG\n' >>"plans/$SLUG.md"
    git add "plans/$SLUG.md"
    run "$BREW_BASH" "$GATE" "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"STALE"* ]]
    [[ "$output" == *"plan-reimport.sh"* ]]
}

@test "a slug with no plan-bug yet is skipped, not failed (first-time authoring)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    git add "plans/$SLUG.md"
    run "$BREW_BASH" "$GATE" "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"SKIP"* ]]
}

@test "no-args form auto-detects the staged plans/* set via git diff --cached" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    commit_path "plans/$SLUG.md"
    printf '\nDRIFTED\n' >>"plans/$SLUG.md"
    git add "plans/$SLUG.md"
    run "$BREW_BASH" "$GATE"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"STALE"* ]]
    [[ "$output" == *"$SLUG"* ]]
}

@test "a staged plans/INDEX.md matching a fresh index render passes" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$PROJECT" index >/dev/null 2>&1
    commit_path "plans/INDEX.md"
    run "$BREW_BASH" "$GATE" "plans/INDEX.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "a staged plans/INDEX.md hand-edit that diverges from the live index render is caught" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$PROJECT" index >/dev/null 2>&1
    commit_path "plans/INDEX.md"
    printf '\n| bogus | row | added | by | hand |\n' >>"plans/INDEX.md"
    git add "plans/INDEX.md"
    run "$BREW_BASH" "$GATE" "plans/INDEX.md"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"STALE"* ]]
}

@test "a non-plans path passed as an argument is ignored" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    mkdir -p docs
    printf '# notes\n' >docs/notes.md
    git add docs/notes.md
    run "$BREW_BASH" "$GATE" "docs/notes.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# =========================================================================
# A plan-project.sh render failure is a tooling error, never mislabeled STALE
# (the message would send the caller chasing a reimport/regenerate that
# cannot fix a broken store). Reproduced by copying the whole scripts/ tree
# (so every sibling script — enumerate, labels, lib/*.sh — still resolves its
# own DIR-relative sources correctly) and overwriting the copy's
# plan-project.sh with a script that deterministically fails.
# =========================================================================

# fake_project_scripts_dir — a copy of $ROOT/.claude/scripts with
# plan-project.sh replaced by a script that always exits 3 with a
# recognizable stderr message. Echoes the copy's directory path.
fake_project_scripts_dir() {
    local fake_dir
    fake_dir="$(mktemp -d)/scripts"
    cp -r "$ROOT/.claude/scripts" "$fake_dir"
    cat >"$fake_dir/plan-project.sh" <<'FAKE'
#!/opt/homebrew/bin/bash
echo "SIMULATED-GIT-BUG-READ-FAILURE" >&2
exit 3
FAKE
    printf '%s\n' "$fake_dir"
}

@test "a plan-project.sh render failure is reported as an ERROR, not STALE" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    commit_path "plans/$SLUG.md"
    fake_dir="$(fake_project_scripts_dir)"
    run "$BREW_BASH" "$fake_dir/plan-projection-staleness-gate.sh" "plans/$SLUG.md"
    rm -rf "$(dirname "$fake_dir")"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"ERROR"* ]]
    [[ "$output" == *"SIMULATED-GIT-BUG-READ-FAILURE"* ]]
    [[ "$output" != *"STALE"* ]]
}
