#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for the Phase 5 CUTOVER routing of the plan-tracking CRDT DAG
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5).
#
# The single routing decision lives in .claude/scripts/plan-resolve.sh; every
# rewired consumer (detect-plan-state.sh, plan-index.sh, plan-log.sh,
# plan-final-tag.sh) branches on its SOURCE. This suite is the route-verify-style
# fixture the phase requires: it asserts the RESOLVER route AND the LAND route
# select the git-bug path once a plan-bug exists, and the reversible file /
# header-fallback path for an un-imported plan — the migration's additive,
# reversible contract (D9).
#
# It is route verification, not answer quality: each test asserts which BRANCH a
# given store state selects, never the content a branch produces (that is covered
# by plan-project.bats / plan-import.bats). The whole suite skips on a host
# without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo whose .claude tree is symlinked to the real one, so every
# rewired script (which resolves siblings via `git rev-parse --show-toplevel`)
# finds plan-resolve.sh / plan-project.sh / plan-bug.sh at $TMP/.claude/scripts/…
# while the git-bug store and plans/ dir are the fixture's own. A `git` PATH shim
# makes push/fetch local no-ops so the land route never touches a network.
setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    REAL_GIT="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        "$REAL_GIT" tag 0.3.8
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    )
    mkdir -p "$TMP/.claude" "$TMP/plans"
    ln -s "$ROOT/.claude/scripts" "$TMP/.claude/scripts"
    ln -s "$ROOT/.claude/skills" "$TMP/.claude/skills"
    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"
    PATH="$TMP/bin:$OLD_PATH"
    cd "$TMP" || return 1
    RESOLVE="$TMP/.claude/scripts/plan-resolve.sh"
    PLANBUG="$TMP/.claude/scripts/plan-bug.sh"
    STATE="$TMP/.claude/skills/plan-lifecycle/scripts/detect-plan-state.sh"
    FINALTAG="$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh"
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    rm -rf "$TMP"
    unset TMP OLD_PWD OLD_PATH REAL_GIT RESOLVE PLANBUG STATE FINALTAG
}

# make_plan_bug — a minimal imported-style plan-bug: kind:plan, slug:, release:,
# one root phase. Echoes the bug id.
make_plan_bug() {
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 --body "## Goal"$'\n'"Only."
    printf '%s' "$id"
}

# =========================================================================
# Resolver argument guards (no git-bug needed)
# =========================================================================

@test "resolve with no arg → usage, exit 1" {
    run "$BREW_BASH" "$ROOT/.claude/scripts/plan-resolve.sh"
    [ "$status" -eq 1 ]
}

@test "resolve a malformed id → exit 1 (propagated from parse-plan-id.sh)" {
    run "$BREW_BASH" "$ROOT/.claude/scripts/plan-resolve.sh" "Not A Plan Id"
    [ "$status" -eq 1 ]
}

@test "resolve a Dewey id always routes SOURCE=file (no slug: plan-bug form)" {
    run "$BREW_BASH" "$ROOT/.claude/scripts/plan-resolve.sh" 2.5
    [ "$status" -eq 0 ]
    [[ "$output" == *"SOURCE=file"* ]]
    [[ "$output" == *"PLAN_FILE=Plan2.5.md"* ]]
    [[ "$output" == *"PLAN_BUG_ID="* ]]
}

# =========================================================================
# Resolver route: file BEFORE import, git-bug AFTER import (the cutover flip)
# =========================================================================

@test "resolve routes SOURCE=file for a date-slug with no plan-bug (un-imported)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    run "$BREW_BASH" "$RESOLVE" "$SLUG"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"SOURCE=file"* ]]
    [[ "$output" == *"PLAN_BUG_ID="* ]]
    # the PLAN_BUG_ID line is empty
    [[ "$output" != *"PLAN_BUG_ID=$SLUG"* ]]
}

@test "resolve routes SOURCE=gitbug once a plan-bug for the slug exists" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(make_plan_bug)"
    out="$("$BREW_BASH" "$RESOLVE" "$SLUG")"
    teardown_repo
    [[ "$out" == *"SOURCE=gitbug"* ]]
    [[ "$out" == *"PLAN_BUG_ID=$id"* ]]
}

# An APPROVED-but-unlanded plan imported at review time (the Phase 3 review-approval
# hook, bug e636deb / D2) resolves SOURCE=gitbug — so phase-ledger's per-phase flip
# activates from the first plan-implement phase — while carrying NO landed: label
# (it is in-progress, not shipped). This is the live-DAG contract, distinct from the
# make_plan_bug case above (which uses plan-bug new directly).
@test "resolve routes SOURCE=gitbug for a plan imported at review-approval (empty landed:)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# An in-progress plan

> **Release:** patch

## Phase 0 — Only

### Checklist

- [ ] Not yet done
MD
    id="$("$BREW_BASH" "$TMP/.claude/scripts/plan-import.sh" import --file "plans/$SLUG.md")"
    out="$("$BREW_BASH" "$RESOLVE" "$SLUG")"
    labels="$(git bug bug show "$id" --format json | jq -r '.labels[]?')"
    teardown_repo
    [[ "$out" == *"SOURCE=gitbug"* ]]
    [[ "$out" == *"PLAN_BUG_ID=$id"* ]]
    [[ "$labels" != *"landed:"* ]]
}

# =========================================================================
# detect-plan-state route: file checklist BEFORE, git-bug labels AFTER
# =========================================================================

@test "detect-plan-state uses the file checklist when no plan-bug exists (fallback)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

## Phase 0 — Only

### Checklist

- [x] done
MD
    run "$BREW_BASH" "$STATE" "$SLUG"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$output" = "COMPLETE" ]
}

@test "detect-plan-state derives from git-bug status labels once a plan-bug exists" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(make_plan_bug)"
    # A single not-started phase → UNREVIEWED (no phase complete). Flip it → COMPLETE.
    unrev="$("$BREW_BASH" "$STATE" "$SLUG")"
    "$BREW_BASH" "$PLANBUG" phase-status --plan "$id" --node phase-0 --state complete
    comp="$("$BREW_BASH" "$STATE" "$SLUG")"
    teardown_repo
    [ "$unrev" = "UNREVIEWED" ]
    [ "$comp" = "COMPLETE" ]
}

# =========================================================================
# LAND route: release: LABEL when a plan-bug exists, header fallback otherwise
# =========================================================================

@test "plan-final-tag reads the release: LABEL when a plan-bug exists (release=patch)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    make_plan_bug >/dev/null
    # A plan file with a DIFFERENT release header proves the label wins over it.
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** major

## Phase 0 — Only
MD
    run "$BREW_BASH" "$FINALTAG" --plan "$SLUG" --phase 0
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"RELEASE=patch"* ]]   # the label (patch), not the header (major)
    [[ "$output" != *"RELEASE=major"* ]]
}

@test "plan-final-tag falls back to the > **Release:** header for an un-imported plan" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** minor

## Phase 0 — Only
MD
    run "$BREW_BASH" "$FINALTAG" --plan "$SLUG" --phase 0
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"RELEASE=minor"* ]]   # header wins when no plan-bug exists
}

@test "plan-final-tag --stamp-landed stamps the landed: label on the plan-bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(make_plan_bug)"
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch

## Phase 0 — Only
MD
    "$BREW_BASH" "$FINALTAG" --stamp-landed --plan "$SLUG" --version 0.3.9 >/dev/null
    labels="$(git bug bug show "$id" --format json | jq -r '.labels[]?')"
    header_line="$(grep -c '^> \*\*Landed:\*\* 0.3.9' "$TMP/plans/$SLUG.md")"
    teardown_repo
    [[ "$labels" == *"landed:0.3.9"* ]]   # git-bug half of the D7 binding
    [ "$header_line" -eq 1 ]              # file half stays current (reversible)
}
