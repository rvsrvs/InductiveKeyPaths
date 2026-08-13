#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/check-agents-claude-sync.sh — the AGENTS.md ↔ CLAUDE.md
# drift guard. Each test writes a throwaway canonical/reproduction pair and passes
# them to the guard as its two positional arguments, then asserts it passes when the
# worktree table and the constraint markers agree and fails on any divergence.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-agents-claude-sync.sh"
    FIXTURE="$(mktemp -d)"
    CANON="$FIXTURE/CLAUDE.md"
    REPRO="$FIXTURE/AGENTS.md"
}

teardown() {
    rm -rf "$FIXTURE"
}

# A minimal in-sync pair: identical worktree table plus every canonical marker in both.
write_in_sync() {
    cat >"$CANON" <<'EOF'
# CLAUDE.md

> **ZERO WARNINGS IS MANDATORY** — fix all before marking a phase complete.
> **Package.swift dependency changes require explicit user approval** before any edit.
> **Scripting-language policy (deterministically enforced).** bash-5 only; JS harness-only.

Resolve the root with `git rev-parse --show-toplevel`.

| Worktree directory | Branch |
|---|---|
| `.worktrees/claude` | `wt/claude` |
| `.worktrees/vision` | `wt/vision` |
EOF
    # AGENTS.md phrases the same law differently (backticks around Package.swift) but
    # carries the same table rows and the same decoration-free markers.
    cat >"$REPRO" <<'EOF'
# AGENTS.md

- **ZERO WARNINGS IS MANDATORY** — Package.swift treats warnings as errors.
- **`Package.swift` dependency changes require explicit user approval** first.
- **Scripting-language policy (deterministically enforced):** bash-5 only; JS harness-only.

Resolve the working-tree root with `git rev-parse --show-toplevel`.

| Worktree directory | Branch |
|---|---|
| `.worktrees/claude` | `wt/claude` |
| `.worktrees/vision` | `wt/vision` |
EOF
}

@test "identical blocks (differing prose) → exit 0" {
    write_in_sync
    run "$BREW_BASH" "$SCRIPT" "$CANON" "$REPRO"
    [ "$status" -eq 0 ]
    [[ "$output" == *"in sync"* ]]
}

@test "worktree table row differs → exit 1" {
    write_in_sync
    # AGENTS.md renames a branch: the tables now diverge.
    sed -i '' 's#`wt/vision`#`wt/WRONG`#' "$REPRO"
    run "$BREW_BASH" "$SCRIPT" "$CANON" "$REPRO"
    [ "$status" -eq 1 ]
    [[ "$output" == *"worktree->branch table differs"* ]]
}

@test "worktree table row missing from one file → exit 1" {
    write_in_sync
    # Drop the vision row from AGENTS.md only.
    sed -i '' '/wt\/vision/d' "$REPRO"
    run "$BREW_BASH" "$SCRIPT" "$CANON" "$REPRO"
    [ "$status" -eq 1 ]
    [[ "$output" == *"worktree->branch table differs"* ]]
}

@test "constraint marker present in only one file → exit 1" {
    write_in_sync
    # Remove the zero-warnings constraint from AGENTS.md only.
    sed -i '' '/ZERO WARNINGS IS MANDATORY/d' "$REPRO"
    run "$BREW_BASH" "$SCRIPT" "$CANON" "$REPRO"
    [ "$status" -eq 1 ]
    [[ "$output" == *"present in only one file"* ]]
}

@test "the real repo CLAUDE.md and AGENTS.md are in sync → exit 0" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"in sync"* ]]
}

@test "a missing file → exit 1" {
    write_in_sync
    run "$BREW_BASH" "$SCRIPT" "$CANON" "$FIXTURE/nope.md"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not a file"* ]]
}

# ---------------------------------------------------------------------------
# Marker-list drift guard: every string in constraint_markers() must actually
# appear in the real CLAUDE.md.  If a marker was renamed or deleted in CLAUDE.md
# without updating constraint_markers(), this test fails at commit time.
# ---------------------------------------------------------------------------

@test "every constraint_markers() entry is present in the real CLAUDE.md" {
    local repo_root
    repo_root="$(git rev-parse --show-toplevel)"
    local real_claude="$repo_root/CLAUDE.md"
    # Extract the markers the same way the script does: source the function via
    # a subshell that loads only constraint_markers from the script, then read them.
    local marker missing=0
    while IFS= read -r marker; do
        [ -n "$marker" ] || continue
        if ! grep -qE "$marker" "$real_claude"; then
            echo "# constraint_markers() entry not found in real CLAUDE.md: /$marker/" >&3
            missing=1
        fi
    done < <("$BREW_BASH" -c '. "$1" 2>/dev/null; constraint_markers' _ "$SCRIPT")
    [ "$missing" -eq 0 ]
}

@test "marker absent from one real file → script exits non-zero (negative/regression)" {
    # Build a CLAUDE.md that is a copy of the real one but with one marker stripped,
    # then run the guard against the real AGENTS.md — it must detect the divergence.
    local repo_root real_agents stripped_canon fixture
    repo_root="$(git rev-parse --show-toplevel)"
    real_agents="$repo_root/AGENTS.md"
    fixture="$(mktemp -d)"
    stripped_canon="$fixture/CLAUDE.md"
    # Strip the first canonical marker (ZERO WARNINGS) from the copy.
    sed '/ZERO WARNINGS IS MANDATORY/d' "$repo_root/CLAUDE.md" >"$stripped_canon"
    run "$BREW_BASH" "$SCRIPT" "$stripped_canon" "$real_agents"
    rm -rf "$fixture"
    [ "$status" -eq 1 ]
    [[ "$output" == *"present in only one file"* || "$output" == *"missing from BOTH"* || "$output" == *"drifted"* ]]
}
