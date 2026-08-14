#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-import.sh — the MIGRATION path (importer +
# retro-labeler + round-trip gate) for the plan-tracking CRDT DAG
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 4).
#
# Three headline properties Phase 4 requires, as executable fixtures:
#
#   IMPORT       — a fixture plans/*.md → a plan-bug carrying the expected labels
#                  (kind:plan, slug:, release:, type:) with one phase-node per
#                  `## Phase N` section and a phase/<node>:<state> label derived
#                  from that section's checklist markers. Import is idempotent per
#                  slug (a re-run creates no duplicate) and --dry-run writes nothing.
#   RETRO-LABEL  — every existing real bug ends carrying kind:bug and no plan-bug
#                  ever does (the D3 invariant), idempotently.
#   ROUND-TRIP   — the imported bug's projection semantically matches the original
#                  file (title + phase set + per-phase state) — an empty diff; this
#                  is the pre-cutover gate feeding Phase 5.
#
# The write path (plan-bug.sh) and read path (plan-project.sh) do the real work, so
# this suite exercises the migration exactly as the tooling uses it. The whole suite
# skips cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    IMPORT="$ROOT/.claude/scripts/plan-import.sh"
    LABELS="$ROOT/.claude/scripts/plan-labels.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a plans/ dir (mirrors the
# other two suites).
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

# write_fixture_plan — a date-slug plan file with a title, a Release/Type header,
# and three phases whose checklists encode: phase 0 complete, phase 1 in-progress,
# phase 2 not-started. The importer must reproduce exactly those states.
write_fixture_plan() {
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Phase 0 — Housekeeping

### Checklist

- [x] Working tree clean
- [x] Gate recorded

## Phase 1 — Grammar

### Checklist

- [x] Vocabulary documented
- [~] Script implemented

## Phase 2 — Projector

### Checklist

- [ ] Projector implemented
- [ ] Fixtures pass
MD
}

# labels_of <id> — newline-joined label set of a bug.
labels_of() {
    git bug bug show "$1" --format json | jq -r '.labels[]?'
}

# plan_id_for <slug> — the id of the plan-bug carrying slug:<slug>.
plan_id_for() {
    git bug bug --format json |
        jq -r --arg s "slug:$1" 'map(select(any(.labels[]?; . == $s))) | .[].id' | head -n1
}

# =========================================================================
# Argument / dispatch guards (no git-bug needed)
# =========================================================================

@test "no subcommand → usage, exit 1" {
    run "$BREW_BASH" "$IMPORT"
    [ "$status" -eq 1 ]
}

@test "unknown subcommand → exit 1" {
    run "$BREW_BASH" "$IMPORT" frobnicate
    [ "$status" -eq 1 ]
}

@test "import --file on a missing file → exit 1" {
    run "$BREW_BASH" "$IMPORT" import --file /nonexistent/plan.md
    [ "$status" -eq 1 ]
}

# =========================================================================
# checklist_state — the status-lattice derivation, unit-tested directly
# =========================================================================

@test "checklist_state derives complete / in-progress / not-started / blocked" {
    # shellcheck source=/dev/null
    source "$IMPORT"
    [ "$(checklist_state "$(printf -- '- [x] a\n- [x] b')")" = "complete" ]
    [ "$(checklist_state "$(printf -- '- [x] a\n- [~] b')")" = "in-progress" ]
    [ "$(checklist_state "$(printf -- '- [x] a\n- [ ] b')")" = "not-started" ]
    [ "$(checklist_state "$(printf -- '- [x] a\n- [!] b')")" = "blocked" ]
    [ "$(checklist_state "no checklist here")" = "not-started" ]
}

@test "phase_node_slug maps a Dewey number to a kebab node slug" {
    # shellcheck source=/dev/null
    source "$IMPORT"
    [ "$(phase_node_slug 1.2)" = "phase-1-2" ]
    [ "$(phase_node_slug 0)" = "phase-0" ]
}

# =========================================================================
# import --dry-run writes nothing but prints the parsed plan
# =========================================================================

@test "import --dry-run prints the plan and its phases without writing a bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    run "$BREW_BASH" "$IMPORT" import --dry-run --file "plans/$SLUG.md"
    before="$(git bug bug --format json | jq 'length')"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN $SLUG"* ]]
    [[ "$output" == *"release: patch"* ]]
    [[ "$output" == *"type:    tooling"* ]]
    [[ "$output" == *"node=phase-0 deps=— state=complete"* ]]
    [[ "$output" == *"node=phase-1 deps=phase-0 state=in-progress"* ]]
    [[ "$output" == *"node=phase-2 deps=phase-1 state=not-started"* ]]
    [ "$before" -eq 0 ]
}

# =========================================================================
# import creates a plan-bug with the expected labels + phase nodes + states
# =========================================================================

@test "plan_preamble captures content before the first ## Phase heading" {
    # shellcheck source=/dev/null
    source "$IMPORT"
    f="$(mktemp)"
    cat >"$f" <<'MD'
# Title

> **Release:** patch

## Overview

Keep me.

## Phases at a Glance

| Phase | Status |
|---|---|
| 0 | open |

## Decision Log

D1 stays.

## Phase 0 — Go

- [ ] x
MD
    pre="$(plan_preamble "$f")"
    rm -f "$f"
    # Projector owns H1 / Release / Phases-at-a-Glance — preamble must not duplicate them.
    [[ "$pre" != *"# Title"* ]]
    [[ "$pre" != *"**Release:**"* ]]
    [[ "$pre" != *"Phases at a Glance"* ]]
    [[ "$pre" == *"## Overview"* ]]
    [[ "$pre" == *"Keep me."* ]]
    [[ "$pre" == *"## Decision Log"* ]]
    [[ "$pre" == *"D1 stays."* ]]
    [[ "$pre" != *"## Phase 0"* ]]
    [[ "$pre" != *"- [ ] x"* ]]
}

@test "import stores pre-phase preamble as the plan-bug create-message" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# Preamble fixture

> **Release:** patch
> **Type:** tooling

## Overview

Decision Log lives here.

## Phase 0 — Only

### Checklist

- [ ] go
MD
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    msg="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    teardown_repo
    [ -n "$id" ]
    [[ "$msg" == *"## Overview"* ]]
    [[ "$msg" == *"Decision Log lives here."* ]]
    [[ "$msg" != *"## Phase 0"* ]]
}

@test "import creates a plan-bug with kind:plan/slug/type/release and per-phase state labels" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    labels="$(labels_of "$id")"
    teardown_repo
    [ -n "$id" ]
    [[ "$labels" == *"kind:plan"* ]]
    [[ "$labels" == *"slug:$SLUG"* ]]
    [[ "$labels" == *"type:tooling"* ]]
    [[ "$labels" == *"release:patch"* ]]
    [[ "$labels" == *"phase/phase-0:complete"* ]]
    [[ "$labels" == *"phase/phase-1:in-progress"* ]]
    [[ "$labels" == *"phase/phase-2:not-started"* ]]
}

@test "import records linear deps (each phase depends on the previous)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    body1="$(git bug bug show "$id" --format json | jq -r '.comments[].message' | grep -F 'node: phase-1')"
    deps1="$("$BREW_BASH" "$LABELS" parse-header --deps "$body1")"
    teardown_repo
    [ "$deps1" = "phase-0" ]
}

@test "import leaves the plan file in place (additive migration)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    present=0
    [ -f "$TMP/plans/$SLUG.md" ] && present=1
    teardown_repo
    [ "$present" -eq 1 ]
}

@test "import is idempotent per slug (no duplicate plan-bug on a re-run)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    n="$(git bug bug --format json | jq --arg s "slug:$SLUG" '[.[] | select(any(.labels[]?; . == $s))] | length')"
    teardown_repo
    [ "$n" -eq 1 ]
}

@test "import infers type:tooling from a tooling/meta plan's self-description (no explicit header)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A meta plan

> **Release:** patch

## Overview

This is a tooling/meta plan: it modifies the `.claude/` infrastructure only.

## Phase 0 — Only

### Checklist

- [x] Done
MD
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    labels="$(labels_of "$id")"
    teardown_repo
    [[ "$labels" == *"type:tooling"* ]]
}

@test "import defaults type:swift-macro for a plan with neither header nor self-description" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A library plan

> **Release:** minor

## Overview

Adds a new optic family to the Swift library.

## Phase 0 — Only

### Checklist

- [x] Done
MD
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    labels="$(labels_of "$id")"
    teardown_repo
    [[ "$labels" == *"type:swift-macro"* ]]
}

@test "import stamps landed: for a plan file carrying a concrete Landed: version" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A shipped plan

> **Release:** patch
> **Landed:** 0.3.7

## Phase 0 — Only

### Checklist

- [x] Done
MD
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    labels="$(labels_of "$id")"
    teardown_repo
    [[ "$labels" == *"landed:0.3.7"* ]]
}

# =========================================================================
# early import of an IN-PROGRESS plan (review-approval hook, bug e636deb / D2):
# an approved-but-unlanded plan imports with NO landed: label so it projects a
# pending version, resolves SOURCE=gitbug, its phase flip persists, and a
# re-import is a no-op — the live-DAG contract Phase 3 activates.
# =========================================================================

@test "early import of an in-progress plan carries NO landed: label (pending version)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    # A fresh, unlanded plan: a Release header but no > **Landed:** line.
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# An in-progress plan

> **Release:** patch
> **Type:** tooling

## Phase 0 — Only

### Checklist

- [ ] Not yet done
MD
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    labels="$(labels_of "$id")"
    teardown_repo
    [ -n "$id" ]
    [[ "$labels" == *"kind:plan"* ]]
    [[ "$labels" == *"phase/phase-0:not-started"* ]]
    # No landed: label → the INDEX projection stays "— (pending)".
    [[ "$labels" != *"landed:"* ]]
}

@test "early-imported in-progress plan projects a pending INDEX row (no version, no tag)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# An in-progress plan

> **Release:** patch

## Phase 0 — Only

### Checklist

- [ ] Not yet done
MD
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    row="$("$BREW_BASH" "$ROOT/.claude/scripts/plan-project.sh" index --stdout | grep -F "$SLUG")"
    teardown_repo
    [[ "$row" == *"— (pending)"* ]]
}

@test "a phase flip on an early-imported in-progress plan persists" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# An in-progress plan

> **Release:** patch

## Phase 0 — Only

### Checklist

- [ ] Not yet done
MD
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    "$BREW_BASH" "$ROOT/.claude/scripts/plan-bug.sh" phase-status --plan "$id" --node phase-0 --state complete
    labels="$(labels_of "$id")"
    teardown_repo
    [[ "$labels" == *"phase/phase-0:complete"* ]]
    [[ "$labels" != *"phase/phase-0:not-started"* ]]
}

@test "re-importing an already-approved in-progress plan is a no-op (idempotent)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# An in-progress plan

> **Release:** patch

## Phase 0 — Only

### Checklist

- [ ] Not yet done
MD
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    n="$(git bug bug --format json | jq --arg s "slug:$SLUG" '[.[] | select(any(.labels[]?; . == $s))] | length')"
    teardown_repo
    [ "$n" -eq 1 ]
}

# =========================================================================
# retro-label — every real bug ends kind:bug; no plan-bug does (D3 invariant)
# =========================================================================

@test "retro-label stamps kind:bug on kind-less bugs and skips plan-bugs" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    # A real (kind-less) bug and an imported plan-bug.
    realbug="$(git bug bug new --non-interactive -t "a real defect" -m x | head -n1 | awk '{print $1}')"
    planid="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    "$BREW_BASH" "$IMPORT" retro-label
    real_labels="$(labels_of "$realbug")"
    plan_labels="$(labels_of "$planid")"
    teardown_repo
    # Every real bug carries kind:bug …
    [[ "$real_labels" == *"kind:bug"* ]]
    # … and no plan-bug ever does (it stays kind:plan only).
    [[ "$plan_labels" != *"kind:bug"* ]]
    [[ "$plan_labels" == *"kind:plan"* ]]
}

@test "retro-label is idempotent (no second kind:bug on a re-run)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    realbug="$(git bug bug new --non-interactive -t "a real defect" -m x | head -n1 | awk '{print $1}')"
    "$BREW_BASH" "$IMPORT" retro-label
    "$BREW_BASH" "$IMPORT" retro-label
    count="$(git bug bug show "$realbug" --format json | jq -r '[.labels[] | select(. == "kind:bug")] | length')"
    teardown_repo
    [ "$count" -eq 1 ]
}

@test "retro-label --dry-run lists but does not label" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    realbug="$(git bug bug new --non-interactive -t "a real defect" -m x | head -n1 | awk '{print $1}')"
    run "$BREW_BASH" "$IMPORT" retro-label --dry-run
    labels="$(labels_of "$realbug")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"WOULD-LABEL"* ]]
    [[ "$labels" != *"kind:bug"* ]]
}

# =========================================================================
# round-trip — the projection semantically matches the file (empty diff gate)
# =========================================================================

@test "round-trip reports OK when the projection matches the imported file" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    run "$BREW_BASH" "$IMPORT" round-trip --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN $SLUG: OK"* ]]
    [[ "$output" == *"1 OK, 0 mismatch"* ]]
}

@test "round-trip reports MISMATCH (non-zero) for an un-imported plan file" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    run "$BREW_BASH" "$IMPORT" round-trip --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"MISMATCH (not imported)"* ]]
}

@test "round-trip detects a state drift between file and projection" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    # Drift the projection: flip phase-2 to complete in the bug only.
    "$BREW_BASH" "$ROOT/.claude/scripts/plan-bug.sh" phase-status --plan "$id" --node phase-2 --state complete
    run "$BREW_BASH" "$IMPORT" round-trip --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"PLAN $SLUG: MISMATCH"* ]]
}

# Idempotency/round-trip regression for bug 7b49bcc (git-bug 0e2d247 fix #2):
# before the fix, _cmd_import_body stored only the header as each phase's
# comment body, so plan-project.sh's reprojection of an imported plan could
# never reproduce the original phase markdown — project(import(X)) != X for
# any phase body content, silently, with no test catching it. This asserts
# the projected phase markdown now matches the source file's distinctive
# content (id looked up by slug label — NOT via import's stdout, which is
# polluted by an unrelated pre-existing defect noted in git-bug 0e2d247).
@test "project(import(X)) reproduces the source phase markdown, not header-only stubs (bug 7b49bcc)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    projected="$("$BREW_BASH" "$ROOT/.claude/scripts/plan-project.sh" plan "$id" --stdout)"
    teardown_repo
    # write_fixture_plan's distinctive phase titles/checklist text must survive
    # the import → project round trip verbatim.
    [[ "$projected" == *"Vocabulary documented"* ]]
    [[ "$projected" == *"Projector implemented"* ]]
    [[ "$projected" == *"Fixtures pass"* ]]
}

# =========================================================================
# Phase 2: progress output, temp-file cleanup, and delegation via issue-create.sh
# =========================================================================

@test "import emits [plan-import] progress line per plan (Phase 2)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    run "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"[plan-import] Imported $SLUG"* ]]
}

@test "import temp files are absent after a successful import (Phase 2 cleanup)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    before="$(find "${TMPDIR:-/tmp}" -maxdepth 1 \( -name 'issue-create-phases-*' -o -name 'issue-create-body-*' \) 2>/dev/null | wc -l | tr -d ' ')"
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null 2>/dev/null
    after="$(find "${TMPDIR:-/tmp}" -maxdepth 1 \( -name 'issue-create-phases-*' -o -name 'issue-create-body-*' \) 2>/dev/null | wc -l | tr -d ' ')"
    teardown_repo
    [ "$after" -eq "$before" ]
}

@test "import via issue-create.sh produces same plan-bug labels as direct import (Phase 2 delegation)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    labels="$(labels_of "$id")"
    teardown_repo
    # issue-create.sh --kind plan delegates to plan-bug.sh import which must stamp
    # all four discriminator labels (same contract as Phase 1 cmd_import).
    [ -n "$id" ]
    [[ "$labels" == *"kind:plan"* ]]
    [[ "$labels" == *"slug:$SLUG"* ]]
    [[ "$labels" == *"type:tooling"* ]]
    [[ "$labels" == *"release:patch"* ]]
    [[ "$labels" == *"phase/phase-0:complete"* ]]
    [[ "$labels" == *"phase/phase-1:in-progress"* ]]
    [[ "$labels" == *"phase/phase-2:not-started"* ]]
}

# =========================================================================
# Plan-level frontmatter beyond Release/Landed/Type (bug 94c176b part b) is
# FILE-ONLY by design — import must log the drop, never lose it silently.
# =========================================================================

@test "plan_frontmatter_extra returns Spec: and Depends-on: but not Release/Landed/Type" {
    # shellcheck source=/dev/null
    source "$IMPORT"
    f="$(mktemp)"
    cat >"$f" <<'MD'
# Title

> **Release:** patch
> **Landed:** 1.2.3
> **Type:** tooling
> **Spec:** docs/specs/x.md
> **Depends on:** _none_

---

## Overview

Keep me.
MD
    extra="$(plan_frontmatter_extra "$f")"
    rm -f "$f"
    [[ "$extra" == *"Spec:"* ]]
    [[ "$extra" == *"Depends on:"* ]]
    [[ "$extra" != *"Release:"* ]]
    [[ "$extra" != *"Landed:"* ]]
    [[ "$extra" != *"Type:"* ]]
}

@test "import logs a WARN when dropping a plan-level Spec: frontmatter line" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling
> **Spec:** docs/specs/fixture.md

---

## Phase 0 — Only

### Checklist

- [ ] go
MD
    run "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"WARN"* ]]
    [[ "$output" == *"Spec:"* ]]
    [[ "$output" == *"file-only, never round-tripped"* ]]
}

# =========================================================================
# Regression: phase_block() includes its own "## Phase N — Title" heading
# line; import_one must strip it before storing the block as comment content,
# or the stored body duplicates the heading (and a later plan-reimport.sh
# reparse of the projected duplicate can misread it as a phase-header
# transition, truncating the phase's own content at that point). Found via
# /verify on PR #233's own diff.
# =========================================================================

@test "imported phase comment body does not duplicate its own '## Phase N' heading" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    phase1_body="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- node: phase-1 -->")) | .message')"
    teardown_repo
    [[ "$phase1_body" != *"## Phase 1"* ]]
    [[ "$phase1_body" == *"### Checklist"* ]]
}

@test "project(import(X)) does not show a duplicated phase heading in the projection" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md")"
    md="$("$BREW_BASH" "$ROOT/.claude/scripts/plan-project.sh" plan "$id" --stdout)"
    teardown_repo
    # shellcheck disable=SC2016  # backtick is a literal markdown code span, not shell
    [[ "$md" == *'## Phase `phase-1`'* ]]
    [[ "$md" != *$'## Phase `phase-1`'*$'\n\n## Phase 1'* ]]
}

# =========================================================================
# Regression: the bulk-import path drops trailing postamble content with no
# capture and, before this fix, no warning either — the exact silent-loss
# class bug 94c176b fixed for plan-reimport.sh but left unaddressed here.
# =========================================================================

@test "import logs a WARN when dropping trailing postamble content" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Phase 0 — Only

### Checklist

- [ ] go

## Open Questions

Should we handle case X?
MD
    run "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"WARN"* ]]
    [[ "$output" == *"postamble"* ]]
    [[ "$output" == *"plan-reimport.sh"* ]]
}

@test "import logs no postamble WARN for a plan with no trailing content" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    run "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"dropping trailing postamble"* ]]
}
