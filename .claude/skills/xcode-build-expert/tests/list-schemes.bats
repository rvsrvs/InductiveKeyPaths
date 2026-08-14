#!/usr/bin/env bats
# Judge tests for list-schemes.sh (Plan 2026-08-13 Phase 5).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPT="$(cd "${BATS_TEST_DIRNAME}/../scripts" && pwd)/list-schemes.sh"

setup() { export PROJECT_ROOT="${BATS_TEST_TMPDIR}"; }

@test "listSchemesParsesStubbedList" {
    [ -f "$SCRIPT" ]
    cat >"$PROJECT_ROOT/fake-xcodebuild" <<'EOF'
#!/opt/homebrew/bin/bash
cat <<'OUT'
Information about project "Demo":
    Targets:
        Demo
    Schemes:
        Demo
        DemoTests
OUT
EOF
    chmod +x "$PROJECT_ROOT/fake-xcodebuild"
    run env XCODEBUILD="$PROJECT_ROOT/fake-xcodebuild" "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *$'\n'"Demo"$'\n'"DemoTests" ]] || {
        [[ "$output" == *"Demo"* ]]
        [[ "$output" == *"DemoTests"* ]]
        [[ "$output" != *"Targets"* ]]
    }
}

@test "listSchemesEmptyIsOne" {
    [ -f "$SCRIPT" ]
    cat >"$PROJECT_ROOT/fake-xcodebuild" <<'EOF'
#!/opt/homebrew/bin/bash
echo "Information about project \"Demo\":"
echo "    Targets:"
echo "        Demo"
EOF
    chmod +x "$PROJECT_ROOT/fake-xcodebuild"
    run env XCODEBUILD="$PROJECT_ROOT/fake-xcodebuild" "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
}
