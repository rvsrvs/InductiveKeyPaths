#!/usr/bin/env bats
# Tests for plan-create/scripts/parse-args.sh
load 'lib/test-utils.bash'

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
# Integer plan IDs
# ---------------------------------------------------------------------------

@test "integer: PLAN is set" {
    run bash "$PARSE_ARGS" 3
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "3" ]
}

@test "integer: FILE has plans/ prefix" {
    run bash "$PARSE_ARGS" 3
    [ "$(_field FILE)" = "plans/Plan3.md" ]
}

@test "integer: PLAN_DIR is plans" {
    run bash "$PARSE_ARGS" 3
    [ "$(_field PLAN_DIR)" = "plans" ]
}

# ---------------------------------------------------------------------------
# Version is no longer derived — VERSION= must not be emitted
# ---------------------------------------------------------------------------

@test "no VERSION= line is emitted" {
    run bash "$PARSE_ARGS" 3
    [ "$status" -eq 0 ]
    ! echo "$output" | grep -q "^VERSION="
}

@test "no VERSION= line for decimal or letter-suffix IDs either" {
    run bash "$PARSE_ARGS" 2.3
    ! echo "$output" | grep -q "^VERSION="
    run bash "$PARSE_ARGS" 4a
    ! echo "$output" | grep -q "^VERSION="
}

# ---------------------------------------------------------------------------
# Decimal sub-plan IDs (label preserved; no version)
# ---------------------------------------------------------------------------

@test "decimal: PLAN=2.3 FILE=plans/Plan2.3.md" {
    run bash "$PARSE_ARGS" 2.3
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "2.3" ]
    [ "$(_field FILE)" = "plans/Plan2.3.md" ]
}

@test "decimal: double-digit sub-plan 2.10" {
    run bash "$PARSE_ARGS" 2.10
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "2.10" ]
    [ "$(_field FILE)" = "plans/Plan2.10.md" ]
}

# ---------------------------------------------------------------------------
# Letter-suffix plan IDs (label preserved; no version)
# ---------------------------------------------------------------------------

@test "letter-a: PLAN and FILE preserve the label" {
    run bash "$PARSE_ARGS" 4a
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "4a" ]
    [ "$(_field FILE)" = "plans/Plan4a.md" ]
}

@test "letter-b: PLAN and FILE preserve the label" {
    run bash "$PARSE_ARGS" 4b
    [ "$(_field PLAN)" = "4b" ]
    [ "$(_field FILE)" = "plans/Plan4b.md" ]
}

# ---------------------------------------------------------------------------
# Release kind
# ---------------------------------------------------------------------------

@test "release defaults to minor when omitted" {
    run bash "$PARSE_ARGS" 3
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "minor" ]
}

@test "release: explicit major parses" {
    run bash "$PARSE_ARGS" 3 --release major
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "major" ]
}

@test "release: explicit minor parses" {
    run bash "$PARSE_ARGS" 3 --release minor
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "minor" ]
}

@test "release: explicit patch parses" {
    run bash "$PARSE_ARGS" 3 --release patch
    [ "$status" -eq 0 ]
    [ "$(_field RELEASE)" = "patch" ]
}

@test "release: works with a description present" {
    run bash "$PARSE_ARGS" 2 "Add traversals" --release patch
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "2" ]
    [ "$(_field DESCRIPTION)" = "Add traversals" ]
    [ "$(_field RELEASE)" = "patch" ]
}

@test "release: invalid kind exits 1" {
    run bash "$PARSE_ARGS" 3 --release huge
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Optional description argument
# ---------------------------------------------------------------------------

@test "description is captured when provided" {
    run bash "$PARSE_ARGS" 2 "Add traversals"
    [ "$status" -eq 0 ]
    [ "$(_field DESCRIPTION)" = "Add traversals" ]
}

@test "description is empty when omitted" {
    run bash "$PARSE_ARGS" 2
    [ "$status" -eq 0 ]
    [ "$(_field DESCRIPTION)" = "" ]
}

# ---------------------------------------------------------------------------
# Date-slug labels (Plan 3.8) — a title (non-Dewey) mints a date-slug
# ---------------------------------------------------------------------------

@test "slug: a title mints PLAN=<today>-<kebab> and FILE=plans/<slug>.md" {
    run bash "$PARSE_ARGS" "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "$(_today)-affine-traversal" ]
    [ "$(_field FILE)" = "plans/$(_today)-affine-traversal.md" ]
}

@test "slug: punctuation and mixed case are kebabed" {
    run bash "$PARSE_ARGS" "Prism/Lens Algebra!"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "$(_today)-prism-lens-algebra" ]
}

@test "slug: description and release parse alongside a title" {
    run bash "$PARSE_ARGS" "Add traversals" "Fold and traverse" --release patch
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "$(_today)-add-traversals" ]
    [ "$(_field DESCRIPTION)" = "Fold and traverse" ]
    [ "$(_field RELEASE)" = "patch" ]
}

@test "slug: same-day + same-title clash appends -2 (D5)" {
    # Pre-create the base slug file in the fixture so the generator must bump.
    local base; base="$(_today)-affine-traversal"
    touch "$FIXTURE_ROOT/plans/${base}.md"
    run bash "$PARSE_ARGS" "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "${base}-2" ]
    [ "$(_field FILE)" = "plans/${base}-2.md" ]
}

@test "slug: a second clash appends -3" {
    local base; base="$(_today)-affine-traversal"
    touch "$FIXTURE_ROOT/plans/${base}.md" "$FIXTURE_ROOT/plans/${base}-2.md"
    run bash "$PARSE_ARGS" "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)" = "${base}-3" ]
}

# ---------------------------------------------------------------------------
# Error cases
# ---------------------------------------------------------------------------

@test "no arguments: exits 1" {
    run bash "$PARSE_ARGS"
    [ "$status" -eq 1 ]
}

@test "empty-slug title (all punctuation): exits 1" {
    run bash "$PARSE_ARGS" "!!!"
    [ "$status" -eq 1 ]
}

@test "too many arguments: exits 1" {
    run bash "$PARSE_ARGS" 3 "title" "extra"
    [ "$status" -eq 1 ]
}
