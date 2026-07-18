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

@test "integer: VERSION is 0.N.0" {
    run bash "$PARSE_ARGS" 3
    [ "$(_field VERSION)" = "0.3.0" ]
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
# Decimal sub-plan IDs
# ---------------------------------------------------------------------------

@test "decimal: PLAN=2.3 VERSION=0.2.3 FILE=plans/Plan2.3.md" {
    run bash "$PARSE_ARGS" 2.3
    [ "$status" -eq 0 ]
    [ "$(_field PLAN)"    = "2.3" ]
    [ "$(_field VERSION)" = "0.2.3" ]
    [ "$(_field FILE)"    = "plans/Plan2.3.md" ]
}

@test "decimal: double-digit sub-plan 2.10" {
    run bash "$PARSE_ARGS" 2.10
    [ "$status" -eq 0 ]
    [ "$(_field VERSION)" = "0.2.10" ]
    [ "$(_field FILE)"    = "plans/Plan2.10.md" ]
}

# ---------------------------------------------------------------------------
# Letter-suffix plan IDs
# ---------------------------------------------------------------------------

@test "letter-a: VERSION is 0.N.1" {
    run bash "$PARSE_ARGS" 4a
    [ "$status" -eq 0 ]
    [ "$(_field VERSION)" = "0.4.1" ]
    [ "$(_field FILE)"    = "plans/Plan4a.md" ]
}

@test "letter-b: VERSION is 0.N.2" {
    run bash "$PARSE_ARGS" 4b
    [ "$(_field VERSION)" = "0.4.2" ]
    [ "$(_field FILE)"    = "plans/Plan4b.md" ]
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
