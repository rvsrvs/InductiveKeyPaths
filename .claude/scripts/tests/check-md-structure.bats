#!/usr/bin/env bats
# Judge tests for check-md-structure.sh (Plan 2026-08-13 Phase 4).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
SCRIPT="${SCRIPTS_DIR}/check-md-structure.sh"

setup() {
    export PROJECT_ROOT="${BATS_TEST_TMPDIR}"
}

write_heading_body() {
    local file="$1" heading="$2" n="$3"
    local i
    printf '%s\n\n' "$heading" >"$file"
    i=0
    while [[ "$i" -lt "$n" ]]; do
        echo "line $i" >>"$file"
        i=$((i + 1))
    done
}

@test "mdStructureFlagsOversizedH2" {
    [ -f "$SCRIPT" ]
    write_heading_body "$PROJECT_ROOT/big.md" "## Big" 201
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/big.md"
    [ "$status" -eq 1 ]
    [[ "$output" == *"SECTION"* ]] || [[ "$output" == *"section"* ]]
}

@test "mdStructureAllows199LineSection" {
    [ -f "$SCRIPT" ]
    write_heading_body "$PROJECT_ROOT/ok.md" "## Ok" 199
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/ok.md"
    [ "$status" -eq 0 ]
}

@test "mdStructureFlagsOversizedFile" {
    [ -f "$SCRIPT" ]
    write_heading_body "$PROJECT_ROOT/huge.md" "## Tiny" 801
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/huge.md"
    [ "$status" -eq 1 ]
    [[ "$output" == *"FILE"* ]] || [[ "$output" == *"file"* ]]
}

@test "mdStructureAllows799LineFile" {
    [ -f "$SCRIPT" ]
    {
        printf '# Title\n\n'
        local s=1 i
        while [[ "$s" -le 4 ]]; do
            printf '## S%s\n\n' "$s"
            i=0
            while [[ "$i" -lt 190 ]]; do
                echo "s$s $i"
                i=$((i + 1))
            done
            s=$((s + 1))
        done
    } >"$PROJECT_ROOT/mid.md"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/mid.md"
    [ "$status" -eq 0 ]
}
