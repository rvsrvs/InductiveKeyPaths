#!/usr/bin/env bats
# Tests for plan-create/scripts/parse-args.sh
load 'lib/test-utils.bash'

# parse-args has no git dependency — no fixture needed.

# ---------------------------------------------------------------------------
# Output format helpers
# ---------------------------------------------------------------------------
_field() { echo "$output" | grep "^${1}=" | cut -d= -f2-; }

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
# Error cases
# ---------------------------------------------------------------------------

@test "no arguments: exits 1" {
    run bash "$PARSE_ARGS"
    [ "$status" -eq 1 ]
}

@test "invalid format: exits 1" {
    run bash "$PARSE_ARGS" "foo"
    [ "$status" -eq 1 ]
}

@test "too many arguments: exits 1" {
    run bash "$PARSE_ARGS" 3 "title" "extra"
    [ "$status" -eq 1 ]
}
