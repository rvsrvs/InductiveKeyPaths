#!/usr/bin/env bats
# Tests for learning-capture/scripts/capture.sh
load 'lib/test-utils.bash'

setup()    { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# argument handling
# ---------------------------------------------------------------------------

@test "usage: empty lesson exits 1" {
    run bash "$CAPTURE" ""
    [ "$status" -eq 1 ]
}

@test "usage: no arguments exits 1" {
    run bash "$CAPTURE"
    [ "$status" -eq 1 ]
}

@test "usage: error message goes to stderr" {
    run bash "$CAPTURE" ""
    [[ "$output" == *"usage:"* ]]
}

@test "usage: nothing is appended on argument error" {
    run bash "$CAPTURE" ""
    [ ! -f "$LEARNINGS" ]
}

# ---------------------------------------------------------------------------
# header seeding
# ---------------------------------------------------------------------------

@test "seed: first run creates learnings.md" {
    run bash "$CAPTURE" "Prefer Xcode MCP tools over Bash"
    [ "$status" -eq 0 ]
    [ -f "$LEARNINGS" ]
}

@test "seed: created file has the Lessons header" {
    bash "$CAPTURE" "Prefer Xcode MCP tools over Bash"
    grep -q "## Lessons" "$LEARNINGS"
}

@test "seed: header is written only once" {
    bash "$CAPTURE" "First lesson"
    bash "$CAPTURE" "Second lesson"
    local count; count=$(grep -c "## Lessons" "$LEARNINGS")
    [ "$count" -eq 1 ]
}

@test "seed: a blank line separates the header from the first entry (MD022/MD032)" {
    bash "$CAPTURE" "First lesson"
    # The line immediately after '## Lessons' must be blank, or markdownlint
    # flags MD022 (heading) and MD032 (list) on the first captured entry.
    run awk '/^## Lessons$/ { getline nl; print (nl == "" ? "BLANK" : "NOTBLANK"); exit }' "$LEARNINGS"
    [ "$output" = "BLANK" ]
}

# ---------------------------------------------------------------------------
# capture — appending
# ---------------------------------------------------------------------------

@test "capture: new lesson exits 0" {
    run bash "$CAPTURE" "Zero warnings is mandatory"
    [ "$status" -eq 0 ]
}

@test "capture: entry is appended to the file" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    grep -q "Zero warnings is mandatory" "$LEARNINGS"
}

@test "capture: default tag is 'general'" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    grep -q "\[general\] Zero warnings is mandatory" "$LEARNINGS"
}

@test "capture: explicit tag is used" {
    bash "$CAPTURE" "Fix all warnings before marking a phase complete" build
    grep -q "\[build\] Fix all warnings" "$LEARNINGS"
}

@test "capture: entry begins with an ISO date" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    grep -qE '^- [0-9]{4}-[0-9]{2}-[0-9]{2} \[general\] ' "$LEARNINGS"
}

@test "capture: CAPTURED: line is reported on stdout" {
    run bash "$CAPTURE" "Zero warnings is mandatory"
    [[ "$output" == *"CAPTURED:"* ]]
}

@test "capture: two distinct lessons both appear" {
    bash "$CAPTURE" "First distinct lesson"
    bash "$CAPTURE" "Second distinct lesson"
    grep -q "First distinct lesson"  "$LEARNINGS"
    grep -q "Second distinct lesson" "$LEARNINGS"
}

# ---------------------------------------------------------------------------
# recurrence — escalate signal (exit 2)
# ---------------------------------------------------------------------------

@test "recurrence: exact duplicate exits 2" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    run bash "$CAPTURE" "Zero warnings is mandatory"
    [ "$status" -eq 2 ]
}

@test "recurrence: duplicate is not appended a second time" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    run bash "$CAPTURE" "Zero warnings is mandatory"
    local count; count=$(grep -c "Zero warnings is mandatory" "$LEARNINGS")
    [ "$count" -eq 1 ]
}

@test "recurrence: RECURRENCE: signal is reported" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    run bash "$CAPTURE" "Zero warnings is mandatory"
    [[ "$output" == *"RECURRENCE:"* ]]
}

@test "recurrence: case-only variant is detected (normalization)" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    run bash "$CAPTURE" "ZERO WARNINGS IS MANDATORY"
    [ "$status" -eq 2 ]
}

@test "recurrence: punctuation-only variant is detected (normalization)" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    run bash "$CAPTURE" "Zero warnings is mandatory!!!"
    [ "$status" -eq 2 ]
}

@test "recurrence: different tag still counts as the same lesson" {
    bash "$CAPTURE" "Zero warnings is mandatory" process
    run bash "$CAPTURE" "Zero warnings is mandatory" build
    [ "$status" -eq 2 ]
}

@test "recurrence: a genuinely different lesson is not a recurrence" {
    bash "$CAPTURE" "Zero warnings is mandatory"
    run bash "$CAPTURE" "Prefer skills over MCP tools"
    [ "$status" -eq 0 ]
}
