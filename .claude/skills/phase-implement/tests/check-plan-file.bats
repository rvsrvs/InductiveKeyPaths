#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for check-plan-file.sh

SCRIPT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../scripts" && pwd)/check-plan-file.sh"

@test "exits 1 and prints MISSING for unresolvable plan label" {
    run /opt/homebrew/bin/bash "$SCRIPT" "not-a-real-plan-label-xyz"
    [ "$status" -eq 1 ]
    [[ "$output" == *"MISSING"* ]]
}

@test "exits 1 and prints MISSING for a slug whose plans/ file does not exist" {
    # tooling-patch-sweep-design is a spec doc (docs/specs/), not a plans/ entry,
    # so neither plans/Plan*.md nor plans/*.md exists for this label.
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-08-04-tooling-patch-sweep-design"
    [ "$status" -eq 1 ]
    [[ "$output" == *"MISSING"* ]]
}

@test "exits 0 and prints path for a plan whose file exists on current branch" {
    # 2026-07-09-prism-protocol-layer is committed to this branch (wt/slot3).
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-07-09-prism-protocol-layer"
    [ "$status" -eq 0 ]
    [[ "$output" == */plans/2026-07-09-prism-protocol-layer.md ]]
}
