#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for plan-create/scripts/parse-args.sh
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

# Plan 3.8: parse-args mints a date-slug from a title and checks the fixture's
# plans/ for same-day collisions, so a hermetic git fixture is used.
setup()    { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# Output format helpers
# ---------------------------------------------------------------------------
_field() { echo "$output" | grep "^${1}=" | cut -d= -f2-; }
_today()  { date -u +%F; }

# ---------------------------------------------------------------------------
# Integer plan IDs (Dewey — now gated behind --allow-dewey, Phase 6)
# ---------------------------------------------------------------------------

@test "integer: PLAN is set" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "3" ]
}

@test "integer: FILE has plans/ prefix" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --allow-dewey
    [ "$(_field FILE)" = "plans/Plan3.md" ]
}

@test "integer: PLAN_DIR is plans" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --allow-dewey
    [ "$(_field PLAN_DIR)" = "plans" ]
}

# ---------------------------------------------------------------------------
# Version is no longer derived — VERSION= must not be emitted
# ---------------------------------------------------------------------------

@test "no VERSION= line is emitted" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --allow-dewey
    [ "$status" -eq 0 ]
    ! echo "$output" | grep -q "^VERSION="
}

@test "no VERSION= line for decimal or letter-suffix IDs either" {
    run "$BREW_BASH" "$PARSE_ARGS" 2.3 --allow-dewey
    ! echo "$output" | grep -q "^VERSION="
    run "$BREW_BASH" "$PARSE_ARGS" 4a --allow-dewey
    ! echo "$output" | grep -q "^VERSION="
}

# ---------------------------------------------------------------------------
# Decimal sub-plan IDs (label preserved; no version)
# ---------------------------------------------------------------------------

@test "decimal: PLAN=2.3 FILE=plans/Plan2.3.md" {
    run "$BREW_BASH" "$PARSE_ARGS" 2.3 --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "2.3" ]
    [ "$(_field FILE)" = "plans/Plan2.3.md" ]
}

@test "decimal: double-digit sub-plan 2.10" {
    run "$BREW_BASH" "$PARSE_ARGS" 2.10 --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "2.10" ]
    [ "$(_field FILE)" = "plans/Plan2.10.md" ]
}

# ---------------------------------------------------------------------------
# Letter-suffix plan IDs (label preserved; no version)
# ---------------------------------------------------------------------------

@test "letter-a: PLAN and FILE preserve the label" {
    run "$BREW_BASH" "$PARSE_ARGS" 4a --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "4a" ]
    [ "$(_field FILE)" = "plans/Plan4a.md" ]
}

@test "letter-b: PLAN and FILE preserve the label" {
    run "$BREW_BASH" "$PARSE_ARGS" 4b --allow-dewey
    [ "$(_field PLAN)" = "4b" ]
    [ "$(_field FILE)" = "plans/Plan4b.md" ]
}

# ---------------------------------------------------------------------------
# Release kind
# ---------------------------------------------------------------------------

@test "release defaults to patch when omitted" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "patch" ]
}

@test "release: explicit major parses" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --release major --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "major" ]
}

@test "release: explicit minor parses" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --release minor --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "minor" ]
}

@test "release: explicit patch parses" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --release patch --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "patch" ]
}

@test "release: works with a description present" {
    run "$BREW_BASH" "$PARSE_ARGS" 2 "Add traversals" --release patch --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "2" ]
    [ "$(_field DESCRIPTION)" = "Add traversals" ]
    [ "$(_field RELEASE)" = "patch" ]
}

@test "release: invalid kind exits 1" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 --release huge --allow-dewey
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Optional description argument
# ---------------------------------------------------------------------------

@test "description is captured when provided" {
    run "$BREW_BASH" "$PARSE_ARGS" 2 "Add traversals" --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field DESCRIPTION)" = "Add traversals" ]
}

@test "description is empty when omitted" {
    run "$BREW_BASH" "$PARSE_ARGS" 2 --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field DESCRIPTION)" = "" ]
}

# ---------------------------------------------------------------------------
# Date-slug labels (Plan 3.8) — a title (non-Dewey) mints a date-slug
# ---------------------------------------------------------------------------

@test "slug: a title mints PLAN=<today>-<kebab> and FILE=plans/<slug>.md" {
    run "$BREW_BASH" "$PARSE_ARGS" "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "$(_today)-affine-traversal" ]
    [ "$(_field FILE)" = "plans/$(_today)-affine-traversal.md" ]
}

@test "slug: punctuation and mixed case are kebabed" {
    run "$BREW_BASH" "$PARSE_ARGS" "Prism/Lens Algebra!"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "$(_today)-prism-lens-algebra" ]
}

@test "slug: description and release parse alongside a title" {
    run "$BREW_BASH" "$PARSE_ARGS" "Add traversals" "Fold and traverse" --release patch
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "$(_today)-add-traversals" ]
    [ "$(_field DESCRIPTION)" = "Fold and traverse" ]
    [ "$(_field RELEASE)" = "patch" ]
}

@test "slug: same-day + same-title clash appends -2 (D5)" {
    # Pre-create the base slug file in the fixture so the generator must bump.
    local base; base="$(_today)-affine-traversal"
    touch "$FIXTURE_ROOT/plans/${base}.md"
    run "$BREW_BASH" "$PARSE_ARGS" "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "${base}-2" ]
    [ "$(_field FILE)" = "plans/${base}-2.md" ]
}

@test "slug: a second clash appends -3" {
    local base; base="$(_today)-affine-traversal"
    touch "$FIXTURE_ROOT/plans/${base}.md" "$FIXTURE_ROOT/plans/${base}-2.md"
    run "$BREW_BASH" "$PARSE_ARGS" "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "${base}-3" ]
}

# ---------------------------------------------------------------------------
# Error cases
# ---------------------------------------------------------------------------

@test "no arguments: exits 1" {
    run "$BREW_BASH" "$PARSE_ARGS"
    [ "$status" -eq 1 ]
}

@test "empty-slug title (all punctuation): exits 1" {
    run "$BREW_BASH" "$PARSE_ARGS" "!!!"
    [ "$status" -eq 1 ]
}

@test "too many arguments: exits 1" {
    run "$BREW_BASH" "$PARSE_ARGS" 3 "title" "extra"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Dewey→date-slug boundary guard (Plan 2026-07-29-plan-dag-hardening, Phase 6,
# D4). Plan 3.8 D6 was the boundary: a Dewey label supplied for a NEW plan is
# blocked (exit 2) unless --allow-dewey is passed. The guard fires at AUTHORING
# only — the dual-form resolvers stay untouched (asserted below).
# ---------------------------------------------------------------------------

@test "guard: a date-slug title is accepted (exit 0)" {
    run "$BREW_BASH" "$PARSE_ARGS" "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "$(_today)-affine-traversal" ]
}

@test "guard: an integer Dewey id is rejected (exit 2)" {
    run "$BREW_BASH" "$PARSE_ARGS" 3
    [ "$status" -eq 2 ]
    [[ "$output" == *"Dewey"* ]]
}

@test "guard: a decimal Dewey id is rejected (exit 2)" {
    run "$BREW_BASH" "$PARSE_ARGS" 2.3
    [ "$status" -eq 2 ]
}

@test "guard: a letter-suffix Dewey id is rejected (exit 2)" {
    run "$BREW_BASH" "$PARSE_ARGS" 4a
    [ "$status" -eq 2 ]
}

@test "guard: --allow-dewey escape hatch re-enables Dewey authoring" {
    run "$BREW_BASH" "$PARSE_ARGS" 2.3 --allow-dewey
    [ "$status" -eq 0 ]
    [ "$(_field FILE)" = "plans/Plan2.3.md" ]
}

# ---------------------------------------------------------------------------
# Regression contract: the dual-form RESOLVER is untouched — historical Dewey
# labels still resolve. The guard is authoring-only; parse-plan-id.sh (the
# resolver every land-time/tag/review caller uses) must still map a Dewey label
# to its PlanN.md file.
# ---------------------------------------------------------------------------

@test "regression: historical Dewey still resolves via parse-plan-id.sh" {
    run "$BREW_BASH" "$PARSE_PLAN_ID" 3.8
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN_FILE=Plan3.8.md"* ]]
}
