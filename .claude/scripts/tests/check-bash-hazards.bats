#!/usr/bin/env bats
# Judge tests for check-bash-hazards.sh (Plan 2026-08-13 Phase 3).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
SCRIPT="${SCRIPTS_DIR}/check-bash-hazards.sh"

setup() {
    export PROJECT_ROOT="${BATS_TEST_TMPDIR}"
}

@test "hazardsFlagsPipeWhile" {
    [ -f "$SCRIPT" ]
    printf '#!/opt/homebrew/bin/bash\nls | while read -r x; do echo "$x"; done\n' >"$PROJECT_ROOT/pipe.sh"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/pipe.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"while-read"* ]] || [[ "$output" == *"while read"* ]]
}

@test "hazardsAllowsProcessSubstRead" {
    [ -f "$SCRIPT" ]
    printf '#!/opt/homebrew/bin/bash\nwhile IFS= read -r x; do echo "$x"; done < <(ls)\n' >"$PROJECT_ROOT/ok.sh"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/ok.sh"
    [ "$status" -eq 0 ]
}

@test "hazardsWarnsCircularSource" {
    [ -f "$SCRIPT" ]
    printf '#!/opt/homebrew/bin/bash\nsource "%s/b.sh"\n' "$PROJECT_ROOT" >"$PROJECT_ROOT/a.sh"
    printf '#!/opt/homebrew/bin/bash\nsource "%s/a.sh"\n' "$PROJECT_ROOT" >"$PROJECT_ROOT/b.sh"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/a.sh" "$PROJECT_ROOT/b.sh"
    [ "$status" -eq 0 ]
    [[ "$output" == *"circular"* ]] || [[ "$output" == *"CIRCULAR"* ]]
}
