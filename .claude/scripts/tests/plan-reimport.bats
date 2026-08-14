#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-reimport.sh — the WRITE path that updates
# git-bug from an edited plans/*.md projection (inverse of plan-project.sh).
#
# Four headline properties expressed as executable fixtures:
#
#   IDEMPOTENCY  — reimport(md) → project() → md'; reimport(md') → md' (stable).
#                  The trailing-"---" accumulation bug is exercised explicitly:
#                  a preamble ending with "---" must not grow on repeated runs.
#   PREAMBLE     — editing the preamble section in .md propagates to the
#                  first (preamble) comment in the git-bug store.
#   PHASE SYNC   — editing a phase body in .md propagates to the matching
#                  phase comment in the git-bug store.
#   PHASE ADD    — a phase section absent from the original import is created
#                  as a new git-bug comment via plan-bug.sh phase-add.
#
# Plus: argument guards, --dry-run writes nothing, --no-project skips the
# projection write, and the canonical projection contains the expected headers.
#
# The whole suite skips cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    REIMPORT="$ROOT/.claude/scripts/plan-reimport.sh"
    IMPORT="$ROOT/.claude/scripts/plan-import.sh"
    LABELS="$ROOT/.claude/scripts/plan-labels.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user (mirrors the other plan suites).
setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PROJECT_ROOT="${PROJECT_ROOT-}"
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
    # plan-project.sh writes to $(subject_repo_root)/plans; under bats that
    # is PROJECT_ROOT, which must be the hermetic repo (not BATS_TEST_TMPDIR).
    export PROJECT_ROOT="$TMP"
    cd "$TMP" || return 1
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    rm -rf "$TMP"
    export PROJECT_ROOT="${OLD_PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
    unset TMP OLD_PWD OLD_PROJECT_ROOT REAL_GIT
}

# plan_id_for <slug> — the id of the plan-bug carrying slug:<slug>. Looked up by
# label rather than captured from plan-import.sh's stdout: import's combined
# stdout carries an unrelated pre-existing pollution (a progress line + the id
# + a "verified: ..." line from issue-create.sh's --kind plan verify step —
# noted out-of-scope in git-bug 0e2d247), so any test needing a clean id must
# resolve it this way instead.
plan_id_for() {
    git bug bug --format json |
        jq -r --arg s "slug:$1" 'map(select(any(.labels[]?; . == $s))) | .[].id' | head -n1
}

# write_fixture_plan — preamble + phase-1 (not-started) + phase-2 (not-started).
# No Phase 0 section: git-bug will have no phase-0 comment after import, letting
# the PHASE ADD test exercise plan-reimport.sh's new-comment path.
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

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
}

# write_plan_with_trailing_sep — preamble whose prose ends with a bare "---"
# separator immediately before what plan-project.sh would inject as "## Phases
# at a Glance". Exercises the pending-separator idempotency fix: without the
# fix, each reimport absorbs the trailing "---" into the stored preamble and
# plan-project.sh adds another one, causing the file to grow by 2 lines per run.
write_plan_with_trailing_sep() {
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

An overview section.

## Constraints

> Every phase must pass a gate.

---

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
}

# =========================================================================
# Argument / dispatch guards (no git-bug needed)
# =========================================================================

@test "missing --file → exit 1" {
    run "$BREW_BASH" "$REIMPORT"
    [ "$status" -eq 1 ]
}

@test "--file on a missing path → exit 1" {
    run "$BREW_BASH" "$REIMPORT" --file /nonexistent/plan.md
    [ "$status" -eq 1 ]
}

# =========================================================================
# Guard: no plan-bug for the slug → exit 1
# =========================================================================

@test "file whose slug has no matching plan-bug → exit 1" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    run "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"no plan-bug found"* ]]
}

# =========================================================================
# Regression: closed (landed) plan-bugs must still be findable by slug.
# plan-bug-enumerate.sh defaults --status to "open"; plan-reimport.sh's slug
# lookup must pass --status all explicitly, or a repair attempt on any landed
# plan (e.g. plan-phase-comment-integrity-sweep.sh --repair) fails with
# "no plan-bug found for slug" even though the plan-bug genuinely exists.
# =========================================================================

@test "reimport finds and updates a CLOSED (landed) plan-bug by slug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    git bug bug status close "$id" >/dev/null
    st="$(git bug bug show "$id" --format json | jq -r '.status')"
    [ "$st" = "closed" ]

    run "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" --no-project
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"no plan-bug found"* ]]
}

# =========================================================================
# Idempotency — byte-stable output across repeated runs (D6)
# =========================================================================

@test "reimport is byte-idempotent across two consecutive runs" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    v1="$(cat "plans/$SLUG.md")"
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    v2="$(cat "plans/$SLUG.md")"
    teardown_repo
    [ -n "$v1" ]
    [ "$v1" = "$v2" ]
}

@test "preamble ending with '---' does not accumulate separators across three reimports" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_plan_with_trailing_sep
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    v1="$(cat "plans/$SLUG.md")"
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    v2="$(cat "plans/$SLUG.md")"
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    v3="$(cat "plans/$SLUG.md")"
    teardown_repo
    [ -n "$v1" ]
    [ "$v1" = "$v2" ]
    [ "$v2" = "$v3" ]
}

# =========================================================================
# Preamble sync — edits to the preamble section propagate to git-bug
# =========================================================================

@test "reimport updates the preamble comment in git-bug with new prose" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" | head -n1)"
    cat >"$TMP/plans/$SLUG.md" <<MD
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

UPDATED PREAMBLE CONTENT

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    preamble="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    teardown_repo
    [[ "$preamble" == *"UPDATED PREAMBLE CONTENT"* ]]
}

@test "original preamble content is removed when the .md section changes" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" | head -n1)"
    cat >"$TMP/plans/$SLUG.md" <<MD
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

UPDATED PREAMBLE CONTENT

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    preamble="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    teardown_repo
    # Old phrase replaced — should not appear in the updated comment.
    [[ "$preamble" != *"An overview section"* ]]
}

# =========================================================================
# Phase body sync — edits to a phase section propagate to git-bug
# =========================================================================

@test "reimport updates the phase-1 comment body in git-bug with new content" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" | head -n1)"
    cat >"$TMP/plans/$SLUG.md" <<MD
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

An overview section.

## Phase 1 — Grammar

### Checklist

- [ ] Task one
- [ ] UPDATED PHASE BODY TASK

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    phase_body="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- node: phase-1 -->")) | .message')"
    teardown_repo
    [[ "$phase_body" == *"UPDATED PHASE BODY TASK"* ]]
}

# =========================================================================
# Phase add — new phase section in .md → new comment created in git-bug
# =========================================================================

@test "reimport creates a git-bug comment for a phase-0 absent from the original import" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    # Initial plan: no Phase 0 section → git-bug has no phase-0 comment after import.
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" | head -n1)"
    # Prepend a Phase 0 section to the .md.
    cat >"$TMP/plans/$SLUG.md" <<MD
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

An overview section.

## Phase 0 — Housekeeping

Housekeeping step.

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    phase0="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- node: phase-0 -->")) | .message')"
    teardown_repo
    [ -n "$phase0" ]
    [[ "$phase0" == *"<!-- node: phase-0 -->"* ]]
    [[ "$phase0" == *"Housekeeping step"* ]]
}

# Regression: a new trailing phase must inherit the previous node as --deps
# (linear chain, matching plan-import.sh). Without --deps, phase-add writes
# an empty deps header and the new node becomes a second DAG root.
@test "reimport new trailing phase records --deps on the previous node" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" | head -n1)"
    cat >"$TMP/plans/$SLUG.md" <<MD
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

An overview section.

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two

## Phase 3 — Follow-on

### Checklist

- [ ] Task three
MD
    # --no-project: this assertion is on the store header; skip the
    # post-reimport projection (writes $PROJECT_ROOT/plans under bats).
    "$BREW_BASH" "$REIMPORT" --no-project --file "plans/$SLUG.md" >/dev/null 2>&1
    phase3="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- node: phase-3 -->")) | .message')"
    deps="$("$BREW_BASH" "$LABELS" parse-header --deps "$phase3")"
    teardown_repo
    [ -n "$phase3" ]
    [[ "$phase3" == *"Task three"* ]]
    [ "$deps" = "phase-2" ]
}

# =========================================================================
# --dry-run — reports planned changes but writes nothing to git-bug
# =========================================================================

@test "--dry-run exits 0 and prints planned-changes lines" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    run "$BREW_BASH" "$REIMPORT" --dry-run --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry-run"* ]]
}

@test "--dry-run does not modify the git-bug preamble comment" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" | head -n1)"
    original="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    # Modify the plan with a sentinel, then dry-run.
    cat >"$TMP/plans/$SLUG.md" <<MD
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

DRY RUN SENTINEL

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --dry-run --file "plans/$SLUG.md" >/dev/null 2>&1
    after="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    teardown_repo
    [ "$original" = "$after" ]
}

# =========================================================================
# --no-project — git-bug updated but projection file not rewritten
# =========================================================================

@test "--no-project updates git-bug but leaves plans/<slug>.md in its current state" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    id="$("$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" | head -n1)"
    cat >"$TMP/plans/$SLUG.md" <<MD
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

NO PROJECT SENTINEL

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --no-project --file "plans/$SLUG.md" >/dev/null 2>&1
    preamble="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    # The file on disk was NOT overwritten by plan-project.sh: it still carries the
    # old-format Phase headers, not the canonical backtick-header format.
    md_on_disk="$(cat "plans/$SLUG.md")"
    teardown_repo
    # git-bug WAS updated.
    [[ "$preamble" == *"NO PROJECT SENTINEL"* ]]
    # Projection was NOT written: file retains the old-format header.
    [[ "$md_on_disk" == *"## Phase 1 — Grammar"* ]]
}

# =========================================================================
# Projection — canonical plan file written to plans/<slug>.md
# =========================================================================

@test "reimport writes a projection containing canonical backtick phase headers" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    md="$(cat "plans/$SLUG.md")"
    teardown_repo
    # plan-project.sh projection format uses backtick phase headers.
    # shellcheck disable=SC2016
    [[ "$md" == *'## Phase `phase-1`'* ]]
    # shellcheck disable=SC2016
    [[ "$md" == *'## Phase `phase-2`'* ]]
    [[ "$md" == *"## Phases at a Glance"* ]]
}

# =========================================================================
# Regression: git bug bug comment edit -F <file> silently strips any line
# starting with '#' (git's comment-char convention) — a distinct, severe
# defect discovered while repairing bug 7b49bcc. Both the preamble and
# per-phase comment updates must pass content via -m, not -F, or
# subheadings ('## Overview', '### Checklist') are silently destroyed on
# every reimport.
# =========================================================================

@test "reimport preserves markdown subheadings in the preamble (not stripped by -F)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

Overview text.

### Delivered vs. deferred

Delivered content.

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" --no-project >/dev/null 2>&1
    preamble="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    teardown_repo
    [[ "$preamble" == *"## Overview"* ]]
    [[ "$preamble" == *"### Delivered vs. deferred"* ]]
}

@test "reimport preserves markdown subheadings in an updated phase body (not stripped by -F)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling

---

## Overview

An overview section.

## Phase 1 — Grammar

### Checklist

- [ ] UPDATED task

### Notes

Some notes here.

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" --no-project >/dev/null 2>&1
    phase_body="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- node: phase-1 -->")) | .message')"
    teardown_repo
    [[ "$phase_body" == *"### Checklist"* ]]
    [[ "$phase_body" == *"### Notes"* ]]
}

# =========================================================================
# Postamble round-trip (bug 94c176b part a): trailing content after the last
# phase's closing content (e.g. "## Open Questions", "## Implementation
# History"), appended with no separating "---" — the plan-create authoring
# shape, not plan-project.sh's own projection shape.
# =========================================================================

write_fixture_plan_with_postamble() {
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

## Phase 2 — Projector

### Checklist

- [ ] Task two

## Open Questions

Should we handle case X?

## Implementation History

- 2026-07-28: started
MD
}

@test "reimport captures trailing postamble content into its own comment, not the last phase" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan_with_postamble
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" --no-project >/dev/null 2>&1
    phase2_body="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- node: phase-2 -->")) | .message')"
    postamble="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- postamble -->")) | .message')"
    teardown_repo
    # Not leaked into phase-2's own comment.
    [[ "$phase2_body" != *"Open Questions"* ]]
    [[ "$phase2_body" != *"Implementation History"* ]]
    # Captured in its own postamble comment instead.
    [[ "$postamble" == *"## Open Questions"* ]]
    [[ "$postamble" == *"Should we handle case X?"* ]]
    [[ "$postamble" == *"## Implementation History"* ]]
}

@test "projected plan re-emits the postamble after the last phase, separated by '---'" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan_with_postamble
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    md="$(cat "plans/$SLUG.md")"
    teardown_repo
    [[ "$md" == *"## Open Questions"* ]]
    [[ "$md" == *"Should we handle case X?"* ]]
    [[ "$md" == *"## Implementation History"* ]]
    # The postamble is its own section, separated by "---" from the last phase.
    # shellcheck disable=SC2016  # backtick is a literal markdown code span, not shell
    last_phase_line="$(grep -n '^## Phase `phase-2`' <<<"$md" | head -1 | cut -d: -f1)"
    oq_line="$(grep -n '^## Open Questions$' <<<"$md" | head -1 | cut -d: -f1)"
    sep_line="$(awk -v from="$last_phase_line" -v to="$oq_line" 'NR>from && NR<to && $0=="---"{print NR; exit}' <<<"$md")"
    [ -n "$sep_line" ]
}

@test "reimport is idempotent across two runs when a postamble is present" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan_with_postamble
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    v1="$(cat "plans/$SLUG.md")"
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    v2="$(cat "plans/$SLUG.md")"
    teardown_repo
    [ -n "$v1" ]
    [ "$v1" = "$v2" ]
}

@test "reimport creates no postamble comment for a plan with no trailing content" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" --no-project >/dev/null 2>&1
    count="$(git bug bug show "$id" --format json | jq '.comments | length')"
    has_postamble="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- postamble -->")) | .id')"
    teardown_repo
    # preamble + phase-1 + phase-2 only — no spurious empty postamble comment
    # (the normalize step must not turn an empty section into a lone-newline
    # "\n" file, which would flip every later -s non-empty check to true).
    [ "$count" -eq 3 ]
    [ -z "$has_postamble" ]
}

@test "reimport drops content interleaved BETWEEN two phase headings with a logged WARN, not silently" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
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

## [0.2.6] — some changelog blurb

Stuff happened.

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    id="$(plan_id_for "$SLUG")"
    [ -n "$id" ]
    run "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" --no-project
    phase1_body="$(git bug bug show "$id" --format json |
        jq -r '.comments[] | select(.message | startswith("<!-- node: phase-1 -->")) | .message')"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"WARN"* ]]
    [[ "$output" == *"changelog blurb"* ]]
    [[ "$phase1_body" != *"changelog blurb"* ]]
}

# =========================================================================
# Plan-level frontmatter beyond Release/Landed/Type (bug 94c176b part b) is
# FILE-ONLY by design — the drop must be logged, never silent.
# =========================================================================

@test "reimport logs a WARN when dropping a plan-level Spec: frontmatter line" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    cat >"$TMP/plans/$SLUG.md" <<'MD'
# A fixture plan

> **Release:** patch
> **Type:** tooling
> **Spec:** docs/specs/fixture.md
> **Depends on:** _none_

---

## Overview

An overview section.

## Phase 1 — Grammar

### Checklist

- [ ] Task one

## Phase 2 — Projector

### Checklist

- [ ] Task two
MD
    run "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" --no-project
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"WARN"* ]]
    [[ "$output" == *"Spec:"* ]]
    [[ "$output" == *"Depends on:"* ]]
    [[ "$output" == *"file-only, never round-tripped"* ]]
}

# =========================================================================
# Regression: reimport's own final reproject must not be refused by
# plan-project.sh's staleness guard. A plan reimported MORE than once already
# has a guard sentinel from its first reproject; a hand-edit made before the
# second reimport run legitimately differs from that sentinel (that
# difference is exactly what this reimport is pushing into git-bug), so the
# reproject step must pass --force. Found via /verify on PR #233's own diff —
# reproduced end-to-end against the real repo before the fix landed.
# =========================================================================

@test "a second reimport of an already-projected, hand-edited plan succeeds (guard --force)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    write_fixture_plan
    "$BREW_BASH" "$IMPORT" import --file "plans/$SLUG.md" >/dev/null
    # First reimport establishes the plan-project.sh guard sentinel for this file.
    "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md" >/dev/null 2>&1
    # Hand-edit the now-sentineled file, then reimport again.
    printf '\nHAND-EDITED AFTER FIRST REIMPORT\n' >>"plans/$SLUG.md"
    run "$BREW_BASH" "$REIMPORT" --file "plans/$SLUG.md"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"refusing to overwrite"* ]]
}
