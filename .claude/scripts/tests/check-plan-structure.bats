#!/usr/bin/env bats
# Judge tests for check-plan-structure.sh (Plan 2026-08-13 Phase 6).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
SCRIPT="${SCRIPTS_DIR}/check-plan-structure.sh"

setup() { export PROJECT_ROOT="${BATS_TEST_TMPDIR}"; }

@test "planStructureFlagsMissingJudge" {
    [ -f "$SCRIPT" ]
    cat >"$PROJECT_ROOT/plan.md" <<'EOF'
# Plan

> **Release:** patch

## Phase `phase-1` — [ ]

**Name:** Do work

### Goal

X

### Checklist

- [ ] item
EOF
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/plan.md"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Judge"* ]]
}

@test "planStructureFlagsMissingRelease" {
    [ -f "$SCRIPT" ]
    cat >"$PROJECT_ROOT/plan.md" <<'EOF'
# Plan

## Phase `phase-1` — [ ]

### Judge

- foo

### Checklist

- [ ] item
EOF
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/plan.md"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Release"* ]]
}

@test "planStructureAllowsCompletePhase" {
    [ -f "$SCRIPT" ]
    cat >"$PROJECT_ROOT/plan.md" <<'EOF'
# Plan

> **Release:** patch

## Phase `phase-1` — [ ]

### Judge

- isolationRefusesUnsetProjectRoot

### Checklist

- [x] done
EOF
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/plan.md"
    [ "$status" -eq 0 ]
}
