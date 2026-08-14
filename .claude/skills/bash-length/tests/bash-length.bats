#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/bash-length.sh"
}

@test "smoke: bash-length matches the no-args checker" {
    [ -x "$SCRIPT" ] || [ -f "$SCRIPT" ]
    run "$BREW_BASH" "$SCRIPT"
    if [[ "$status" -eq 0 ]]; then
        [[ "$output" == *"no file- or function-length hits"* ]]
    else
        [[ "$output" == *"File Length Violation"* || "$output" == *"Function Length Violation"* ]]
        [[ "$output" == *"lib/"* ]]
    fi
}

@test "behavior: bash-length sketch does not write production files" {
    [ -f "$SCRIPT" ]
    REPO="$(git rev-parse --show-toplevel)"
    before="$(git -C "$REPO" status --porcelain)"
    run "$BREW_BASH" "$SCRIPT"
    after="$(git -C "$REPO" status --porcelain)"
    [ "$before" = "$after" ]
}
