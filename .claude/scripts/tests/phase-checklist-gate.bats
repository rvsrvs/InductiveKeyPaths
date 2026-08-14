#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/phase-checklist-gate.sh
#
# Five principal cases:
#   1. All items [x] → exit 0, COMPLETE=yes
#   2. One bare [ ] item → exit 1, COMPLETE=no, item listed
#   3. [~] items only → exit 0, COMPLETE=yes
#   4. Plan file not found → exit 1, diagnostic message
#   5. Phase section not found → exit 1, diagnostic message

SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/phase-checklist-gate.sh"

# ---------------------------------------------------------------------------
# Fixture helper: write a plan markdown file with a known phase/checklist layout.
# ---------------------------------------------------------------------------

# make_plan_file <path> — writes a multi-phase plan fixture.
#   Phase 1:  all [x] items
#   Phase 2:  one bare [ ] item among [x] items
#   Phase 3:  [~]-only items
#   Phase 4:  [!] item mixed with [x]
make_plan_file() {
    local path="$1"
    cat >"$path" <<'PLAN'
## Phase 1 — All complete

### Checklist

- [x] Item A
- [x] Item B
- [x] Item C

## Phase 2 — One incomplete

### Checklist

- [x] Item D
- [ ] Item E — still to do
- [x] Item F

## Phase 3 — Tilde only

### Checklist

- [~] Item G
- [~] Item H

## Phase 4 — Mixed bang and done

### Checklist

- [x] Item I
- [!] Item J — blocked
- [x] Item K
PLAN
}

# ---------------------------------------------------------------------------
# Case 1: all items [x] → exit 0, COMPLETE=yes
# ---------------------------------------------------------------------------

@test "all [x] items → exit 0, COMPLETE=yes" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    make_plan_file "$TMPFILE"

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "1"
    rm -f "$TMPFILE"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMPLETE=yes"* ]]
}

# ---------------------------------------------------------------------------
# Case 2: one bare [ ] item → exit 1, COMPLETE=no, item listed
# ---------------------------------------------------------------------------

@test "one bare [ ] item → exit 1, COMPLETE=no, item listed" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    make_plan_file "$TMPFILE"

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "2"
    rm -f "$TMPFILE"

    [ "$status" -eq 1 ]
    [[ "$output" == *"COMPLETE=no"* ]]
    [[ "$output" == *"INCOMPLETE_ITEM="*"Item E"* ]]
}

# ---------------------------------------------------------------------------
# Case 3: [~] items only → exit 0, COMPLETE=yes
# ---------------------------------------------------------------------------

@test "[~] items only → exit 0, COMPLETE=yes" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    make_plan_file "$TMPFILE"

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "3"
    rm -f "$TMPFILE"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMPLETE=yes"* ]]
}

# ---------------------------------------------------------------------------
# Case 4: plan file not found → exit 1, diagnostic message
# ---------------------------------------------------------------------------

@test "plan file not found → exit 1, diagnostic message" {
    run "$BREW_BASH" "$SCRIPT" "/nonexistent/path/to/plan.md" "1"

    [ "$status" -eq 1 ]
    [[ "$output" == *"not found"* ]] || [[ "$stderr" == *"not found"* ]]
}

# ---------------------------------------------------------------------------
# Case 5: phase section not found → exit 1, diagnostic message
# ---------------------------------------------------------------------------

@test "phase section not found → exit 1, diagnostic message" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    make_plan_file "$TMPFILE"

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "99"
    rm -f "$TMPFILE"

    [ "$status" -eq 1 ]
    [[ "$output" == *"not found"* ]] || [[ "$stderr" == *"not found"* ]]
}

# ---------------------------------------------------------------------------
# Bonus: [!] items treated as complete → exit 0, COMPLETE=yes
# ---------------------------------------------------------------------------

@test "[!] items among [x] → exit 0, COMPLETE=yes" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    make_plan_file "$TMPFILE"

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "4"
    rm -f "$TMPFILE"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMPLETE=yes"* ]]
}

# ---------------------------------------------------------------------------
# Regression: double-digit phase numbers — phase "1" must not match "## Phase 10"
# ---------------------------------------------------------------------------

@test "phase 1 complete does not false-positive on phase 10 incomplete" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    cat >"$TMPFILE" <<'PLAN'
## Phase 1 — Complete

- [x] Item A
- [x] Item B

## Phase 10 — Incomplete

- [x] Item C
- [ ] Item D — still pending
PLAN

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "1"
    rm -f "$TMPFILE"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMPLETE=yes"* ]]
}

@test "phase 10 incomplete is detected independently of phase 1" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    cat >"$TMPFILE" <<'PLAN'
## Phase 1 — Complete

- [x] Item A

## Phase 10 — Incomplete

- [ ] Item B — pending
PLAN

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "10"
    rm -f "$TMPFILE"

    [ "$status" -eq 1 ]
    [[ "$output" == *"COMPLETE=no"* ]]
}

# ---------------------------------------------------------------------------
# Bonus: backtick-quoted phase IDs (actual plan file format)
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Bug 0743784: usage comment showed relative path; absolute path is required.
# A relative path silently exits 1 (file-not-found) when cwd differs from the
# directory containing the plan file. The comment now says "absolute path required".
# This test would have caught the misleading comment by verifying the behavior:
# passing a bare filename with no directory component fails when cwd != that dir.
# ---------------------------------------------------------------------------

@test "relative path fails when cwd does not contain the plan file" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    cat >"$TMPFILE" <<'PLAN'
## Phase 1 — Complete

- [x] Item A
PLAN
    BASENAME="$(basename "$TMPFILE")"

    # Run from a directory that does NOT contain the file — relative path must fail.
    run "$BREW_BASH" "$SCRIPT" "$BASENAME" "1"
    rm -f "$TMPFILE"

    [ "$status" -eq 1 ]
}

@test "absolute path succeeds regardless of cwd" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    cat >"$TMPFILE" <<'PLAN'
## Phase 1 — Complete

- [x] Item A
PLAN

    # Absolute path must always work.
    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "1"
    rm -f "$TMPFILE"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMPLETE=yes"* ]]
}

@test "backtick-quoted phase-id match → exit 0, COMPLETE=yes" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    cat >"$TMPFILE" <<'PLAN'
## Phase `phase-1` — Something

- [x] Item A
- [~] Item B

## Phase `phase-2` — Another

- [ ] Item C
PLAN

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "phase-1"
    rm -f "$TMPFILE"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMPLETE=yes"* ]]
}

# Regression: bare ordinal "1" must match ## Phase `phase-1` (plan-project.sh format).
# plan-implement.js normalizes "phase-1" → "1" before passing to the gate.
@test "bare ordinal '1' matches backtick-slug '## Phase \`phase-1\`' — COMPLETE=yes" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    cat >"$TMPFILE" <<'PLAN'
## Phase `phase-1` — All complete

- [x] Item A
- [x] Item B

## Phase `phase-2` — Incomplete

- [ ] Item C
PLAN

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "1"
    rm -f "$TMPFILE"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMPLETE=yes"* ]]
}

@test "bare ordinal '2' detects incomplete items in '## Phase \`phase-2\`'" {
    TMPFILE="$(mktemp /tmp/test-plan-XXXX.md)"
    cat >"$TMPFILE" <<'PLAN'
## Phase `phase-1` — Complete

- [x] Item A

## Phase `phase-2` — Incomplete

- [x] Item B
- [ ] Item C — still pending
PLAN

    run "$BREW_BASH" "$SCRIPT" "$TMPFILE" "2"
    rm -f "$TMPFILE"

    [ "$status" -eq 1 ]
    [[ "$output" == *"COMPLETE=no"* ]]
    [[ "$output" == *"Item C"* ]]
}
