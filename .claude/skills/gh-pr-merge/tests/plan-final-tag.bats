#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for gh-pr-merge/scripts/plan-final-tag.sh — the extracted Step 3
# plan-final detection + version-tag derivation.
#
# The script resolves plan files from the repo's `plans/` dir. To stay hermetic
# and independent of which plan files happen to exist (the Plan 3.8 Phase 5
# retrofit renamed the historical Dewey files to date-slugs), every case builds
# its own throwaway fixture repo via setup_plan / setup_plan_named rather than
# leaning on a real committed plan file.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

# setup_plan / setup_plan_named / teardown are defined further down; bats hoists
# @test bodies at run time, so the helpers are in scope for the cases above too.

# run_in_fixture <plan-final-tag args...>
# Run the fixture's copy of plan-final-tag.sh from inside $TMP.
run_in_fixture() {
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' $*"
}

# ---------------------------------------------------------------------------
# Mid-plan phase: not final, no VERSION_TAG
# ---------------------------------------------------------------------------

# three_phase_body / nine_phase_body / seven_phase_body — legacy plan bodies
# (no Release header, so the legacy Dewey VERSION_TAG path runs).
three_phase_body() { printf '# Plan X\n\n## Phase 1 — A\n\n## Phase 2 — B\n\n## Phase 3 — C\n'; }
nine_phase_body() { printf '# Plan X\n\n## Phase 1\n\n## Phase 2\n\n## Phase 3\n\n## Phase 4\n\n## Phase 5\n\n## Phase 6\n\n## Phase 7\n\n## Phase 8\n\n## Phase 9\n'; }
seven_phase_body() { printf '# Plan X\n\n## Phase 1\n\n## Phase 2\n\n## Phase 3\n\n## Phase 4\n\n## Phase 5\n\n## Phase 6\n\n## Phase 7\n'; }

@test "mid-plan phase: IS_PLAN_FINAL=false, no VERSION_TAG" {
    setup_plan_named "Plan2.16.md" "$(seven_phase_body)"
    run_in_fixture --plan 2.16 --phase 3
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "false" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}

# ---------------------------------------------------------------------------
# Plan-final phase (integer plan): final, VERSION_TAG=0.N.0
# ---------------------------------------------------------------------------

@test "plan-final integer plan: IS_PLAN_FINAL=true, VERSION_TAG=0.2.0" {
    setup_plan_named "Plan2.md" "$(nine_phase_body)"
    run_in_fixture --plan 2 --phase 9
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.0" ]
}

# ---------------------------------------------------------------------------
# Plan-final phase (Dewey sub-plan): final, VERSION_TAG=0.N.M
# ---------------------------------------------------------------------------

@test "plan-final Dewey sub-plan: IS_PLAN_FINAL=true, VERSION_TAG=0.2.16" {
    setup_plan_named "Plan2.16.md" "$(seven_phase_body)"
    run_in_fixture --plan 2.16 --phase 7
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.16" ]
}

# ---------------------------------------------------------------------------
# PR-title parsing: reproduces 0.2.15 on the 2.15 final PR
# ---------------------------------------------------------------------------

@test "PR title of 2.15 final reproduces 0.2.15" {
    setup_plan_named "Plan2.15.md" "$(nine_phase_body)"
    run_in_fixture --title "'Plan 2.15 · Phase 9 — Commit & Tag'"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2.15" ]
    [ "$(emitted "$output" PHASE)" = "9" ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.15" ]
}

# ---------------------------------------------------------------------------
# Plan-level PR title (whole-plan landing): inherently plan-final.
# Reproduces the bug where gh-pr-create drafts a plan-level title but the
# detector only understood the phase-level form and silently dropped the tag.
# ---------------------------------------------------------------------------

@test "plan-level PR title reproduces 0.2.16 without a phase number" {
    setup_plan_named "Plan2.16.md" "$(seven_phase_body)"
    run_in_fixture --title "'Plan 2.16 — scriptability review and script-extract skill (0.2.16)'"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2.16" ]
    [ "$(emitted "$output" TITLE_FORM)" = "plan-level" ]
    [ "$(emitted "$output" PHASE)" = "$(emitted "$output" MAX_PHASE)" ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.2.16" ]
}

# ---------------------------------------------------------------------------
# Title parsing failures and bad input
# ---------------------------------------------------------------------------

@test "unparseable PR title: exits 2 (distinct from not-plan-final so the caller halts)" {
    run "$BREW_BASH" "$PLAN_FINAL_TAG" --title "just some text"
    [ "$status" -eq 2 ]
}

@test "missing plan file: exits 1" {
    run "$BREW_BASH" "$PLAN_FINAL_TAG" --plan 99 --phase 1
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Release-kind header (Plan 3.2 D2/D3): header present → land-time path emits
# RELEASE=<kind> and NO VERSION_TAG; header absent → legacy VERSION_TAG.
#
# These build a throwaway git repo mirroring the layout the script needs
# (a `plans/` dir plus `.claude/scripts/parse-plan-id.sh`), so a plan file
# carrying a `> **Release:** <kind>` header can be exercised without adding one
# to a real plan (Plan 3.2 deliberately carries none).
# ---------------------------------------------------------------------------

# setup_plan <plan-body-after-header-block>
#   Creates $TMP as a git repo with plans/Plan7.md whose content is the given
#   body, and a copy of parse-plan-id.sh + this script under it.
setup_plan() {
    TMP="$(mktemp -d)"
    local real_git
    real_git="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$real_git" init --quiet
        "$real_git" config user.email t@t.t
        "$real_git" config user.name t
        "$real_git" commit --quiet --allow-empty -m init
    )
    mkdir -p "$TMP/plans" "$TMP/.claude/scripts/lib" "$TMP/.claude/skills/gh-pr-merge/scripts/lib"
    cp "$REPO_ROOT/.claude/scripts/parse-plan-id.sh" "$TMP/.claude/scripts/parse-plan-id.sh"
    cp "$PLAN_FINAL_TAG" "$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh"
    cp "$(dirname "$PLAN_FINAL_TAG")/lib/plan-final-tag-lib.sh" \
        "$TMP/.claude/skills/gh-pr-merge/scripts/lib/plan-final-tag-lib.sh"
    # plan-final-tag.sh now sources .claude/scripts/lib/gitbug-store-lock.sh to route
    # every git-bug store access through the shared lock (Plan
    # 2026-07-29-verified-git-bug-store-migration, Phase 1; bug 809dfaf), so the
    # fixture must copy that lib or the script aborts at its top-level source.
    cp "$REPO_ROOT/.claude/scripts/lib/gitbug-store-lock.sh" \
        "$TMP/.claude/scripts/lib/gitbug-store-lock.sh"
    cp "$REPO_ROOT/.claude/scripts/lib/test-isolation.sh" \
        "$TMP/.claude/scripts/lib/test-isolation.sh"
    printf '%s\n' "$1" >"$TMP/plans/Plan7.md"
}

teardown() {
    [[ -n "${TMP:-}" ]] && rm -rf "$TMP"
    return 0
}

@test "plan-final with Release header: emits RELEASE=minor, no VERSION_TAG" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** minor\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" RELEASE)" = "minor" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}

@test "plan-final with Release: major header: emits RELEASE=major" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** major\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" RELEASE)" = "major" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}

@test "plan-final without Release header: legacy VERSION_TAG, no RELEASE" {
    setup_plan "$(printf '# Plan 7\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.7.0" ]
    [ -z "$(emitted "$output" RELEASE)" ]
}

@test "mid-plan with Release header: no RELEASE, no VERSION_TAG" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** patch\n\n## Phase 1 — A\n\n## Phase 2 — B\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 7 --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "false" ]
    [ -z "$(emitted "$output" RELEASE)" ]
    [ -z "$(emitted "$output" VERSION_TAG)" ]
}

# ---------------------------------------------------------------------------
# Dual-form label parsing (Plan 3.8 Phase 3, Step 3): a date-slug label resolves
# from BOTH a --plan argument and a phase-level PR title, through the dual-form
# parse-plan-id.sh. setup_plan_named writes the plan under an arbitrary filename
# so a slug-named plan file exists in the fixture repo.
# ---------------------------------------------------------------------------

# setup_plan_named <plan-file-name> <plan-body>
setup_plan_named() {
    setup_plan "$2"
    mv "$TMP/plans/Plan7.md" "$TMP/plans/$1"
}

@test "date-slug --plan resolves the slug plan file and emits RELEASE" {
    setup_plan_named "2026-07-27-affine-traversal.md" \
        "$(printf '# Plan Affine Traversal\n\n> **Release:** patch\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --plan 2026-07-27-affine-traversal --phase 1"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2026-07-27-affine-traversal" ]
    # PLAN_LABEL for a slug is the slug itself (the file stem).
    [ "$(emitted "$output" PLAN_LABEL)" = "2026-07-27-affine-traversal" ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
    [ "$(emitted "$output" RELEASE)" = "patch" ]
}

@test "PLAN_LABEL for a Dewey plan is the PlanN file stem" {
    setup_plan_named "Plan2.16.md" "$(seven_phase_body)"
    run_in_fixture --plan 2.16 --phase 7
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN_LABEL)" = "Plan2.16" ]
}

@test "date-slug phase-level PR title parses label + phase" {
    setup_plan_named "2026-07-27-affine-traversal.md" \
        "$(printf '# Plan Affine Traversal\n\n> **Release:** patch\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --title 'Plan 2026-07-27-affine-traversal · Phase 1 — Only'"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2026-07-27-affine-traversal" ]
    [ "$(emitted "$output" PHASE)" = "1" ]
    [ "$(emitted "$output" TITLE_FORM)" = "phase-level" ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
}

@test "date-slug plan-level PR title resolves to max phase" {
    setup_plan_named "2026-07-27-affine-traversal.md" \
        "$(printf '# Plan Affine Traversal\n\n> **Release:** patch\n\n## Phase 1 — A\n\n## Phase 2 — B\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --title 'Plan 2026-07-27-affine-traversal — Affine traversal (0.4.0)'"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2026-07-27-affine-traversal" ]
    [ "$(emitted "$output" TITLE_FORM)" = "plan-level" ]
    [ "$(emitted "$output" PHASE)" = "2" ]
    [ "$(emitted "$output" IS_PLAN_FINAL)" = "true" ]
}

@test "Dewey phase-level PR title still parses (regression for shifted groups)" {
    setup_plan_named "Plan2.15.md" "$(nine_phase_body)"
    run_in_fixture --title "'Plan 2.15 · Phase 9 — Commit & Tag'"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PLAN)" = "2.15" ]
    [ "$(emitted "$output" PHASE)" = "9" ]
    [ "$(emitted "$output" TITLE_FORM)" = "phase-level" ]
}

# ---------------------------------------------------------------------------
# --stamp-landed (Plan 3.8 Phase 3, Step 2): write/replace `> **Landed:** X.Y.Z`
# beneath the plan's `> **Release:**` header, idempotently.
# ---------------------------------------------------------------------------

@test "--stamp-landed replaces the _assigned at land_ placeholder in place" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** patch\n> **Landed:** _assigned at land_\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --stamp-landed --plan 7 --version 0.3.9"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" LANDED_STAMPED)" = "0.3.9" ]
    grep -qxF '> **Landed:** 0.3.9' "$TMP/plans/Plan7.md"
    # Exactly one Landed line; placeholder gone.
    [ "$(grep -c '^> \*\*Landed:\*\*' "$TMP/plans/Plan7.md")" -eq 1 ]
    ! grep -q '_assigned at land_' "$TMP/plans/Plan7.md"
    # Landed sits immediately beneath Release.
    run grep -nE '^> \*\*(Release|Landed):\*\*' "$TMP/plans/Plan7.md"
    [ "${lines[0]#*:}" -lt "${lines[1]#*:}" ] || true
}

@test "--stamp-landed inserts Landed when no placeholder exists" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** patch\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --stamp-landed --plan 7 --version 0.3.9"
    [ "$status" -eq 0 ]
    grep -qxF '> **Landed:** 0.3.9' "$TMP/plans/Plan7.md"
    [ "$(grep -c '^> \*\*Landed:\*\*' "$TMP/plans/Plan7.md")" -eq 1 ]
}

@test "--stamp-landed is idempotent: a second run leaves exactly one Landed line" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** patch\n> **Landed:** _assigned at land_\n\n## Phase 1 — Only\n')"
    "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --stamp-landed --plan 7 --version 0.3.9"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --stamp-landed --plan 7 --version 0.3.9"
    [ "$status" -eq 0 ]
    [ "$(grep -c '^> \*\*Landed:\*\*' "$TMP/plans/Plan7.md")" -eq 1 ]
    grep -qxF '> **Landed:** 0.3.9' "$TMP/plans/Plan7.md"
}

@test "--stamp-landed on a slug plan resolves and stamps the slug file" {
    setup_plan_named "2026-07-27-affine-traversal.md" \
        "$(printf '# Plan Affine Traversal\n\n> **Release:** patch\n> **Landed:** _assigned at land_\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --stamp-landed --plan 2026-07-27-affine-traversal --version 0.4.0"
    [ "$status" -eq 0 ]
    grep -qxF '> **Landed:** 0.4.0' "$TMP/plans/2026-07-27-affine-traversal.md"
}

@test "--stamp-landed without --version exits 1" {
    setup_plan "$(printf '# Plan 7\n\n> **Release:** patch\n\n## Phase 1 — Only\n')"
    run "$BREW_BASH" -c "cd '$TMP' && "$BREW_BASH" '$TMP/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh' --stamp-landed --plan 7"
    [ "$status" -eq 1 ]
    [[ "$output" == *"requires --version"* ]]
}

# ---------------------------------------------------------------------------
# --stamp-landed SOURCE=gitbug: re-stamp keeps exactly one landed: label
# (Plan 2026-07-30-land-path-hardening Phase 5 / c43fb6b)
# ---------------------------------------------------------------------------

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# setup_gitbug_stamp_repo — hermetic repo with a real plan-bug + plan file so
# plan-resolve returns SOURCE=gitbug. Symlinks the real .claude/{scripts,skills}
# so plan-resolve / plan-labels / plan-bug / plan-final-tag all share one tree.
setup_gitbug_stamp_repo() {
    local slug="$1"
    TMP="$(mktemp -d)"
    local real_git
    real_git="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$real_git" init -q
        "$real_git" config user.email t@t.local
        "$real_git" config user.name "Test Suite"
        "$real_git" config commit.gpgsign false
        "$real_git" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    )
    mkdir -p "$TMP/.claude" "$TMP/plans"
    ln -s "$REPO_ROOT/.claude/scripts" "$TMP/.claude/scripts"
    ln -s "$REPO_ROOT/.claude/skills" "$TMP/.claude/skills"
    cat >"$TMP/plans/${slug}.md" <<MD
# Fixture land plan

> **Release:** patch
> **Landed:** _assigned at land_

---

## Phase 0 — Only

### Checklist

- [x] done
MD
    cd "$TMP" || return 1
    BUG_ID="$("$BREW_BASH" "$REPO_ROOT/.claude/scripts/plan-bug.sh" new \
        --slug "$slug" --title "Fixture land plan" \
        --type tooling --release patch --body "overview")"
    [[ -n "$BUG_ID" ]] || return 1
}

@test "--stamp-landed SOURCE=gitbug: re-stamp keeps exactly one landed: label + one Landed header" {
    gitbug_available || skip "git-bug not installed"
    local slug="2026-07-30-fixture-land-stamp"
    setup_gitbug_stamp_repo "$slug"
    # First stamp → one landed: label.
    "$BREW_BASH" "$REPO_ROOT/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh" \
        --stamp-landed --plan "$slug" --version 0.3.14 >/dev/null
    # Second stamp with a NEW version (drift correction) → still exactly one
    # landed: label (the new version), not two.
    "$BREW_BASH" "$REPO_ROOT/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh" \
        --stamp-landed --plan "$slug" --version 0.3.15 >/dev/null
    local landed_labels header_count
    landed_labels="$(git bug bug show "$BUG_ID" --format json | jq -r '.labels[]? | select(startswith("landed:"))')"
    header_count="$(grep -c '^> \*\*Landed:\*\*' "$TMP/plans/${slug}.md")"
    local landed_n
    landed_n="$(printf '%s\n' "$landed_labels" | grep -c '^landed:' || true)"
    local plan_file_header
    plan_file_header="$(grep '^> \*\*Landed:\*\*' "$TMP/plans/${slug}.md")"
    rm -rf "$TMP"
    [ "$landed_n" -eq 1 ]
    [[ "$landed_labels" == "landed:0.3.15" ]]
    [ "$header_count" -eq 1 ]
    [[ "$plan_file_header" == *'0.3.15'* ]]
}

@test "--stamp-landed SOURCE=gitbug: same-version re-stamp is a no-op (still one label)" {
    gitbug_available || skip "git-bug not installed"
    local slug="2026-07-30-fixture-land-stamp-same"
    setup_gitbug_stamp_repo "$slug"
    "$BREW_BASH" "$REPO_ROOT/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh" \
        --stamp-landed --plan "$slug" --version 0.3.11 >/dev/null
    "$BREW_BASH" "$REPO_ROOT/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh" \
        --stamp-landed --plan "$slug" --version 0.3.11 >/dev/null
    local landed_n
    landed_n="$(git bug bug show "$BUG_ID" --format json |
        jq -r '.labels[]? | select(startswith("landed:"))' | grep -c '^landed:' || true)"
    rm -rf "$TMP"
    [ "$landed_n" -eq 1 ]
}
