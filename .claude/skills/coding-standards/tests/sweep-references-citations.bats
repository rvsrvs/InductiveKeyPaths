#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for coding-standards/scripts/sweep-references-citations.sh
#
# sweep-references-citations.sh rewrites old flat `references/NN-*.md` citation
# paths to their new per-format subtree paths within any tracked *.md, *.sh,
# *.bats, or *.js file. Accepts --dry-run to preview without modifying files.
# Exits 0 on success; 2 on a usage error.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/sweep-references-citations.sh"
    TMP_DIR="$(mktemp -d)"
    # Create a minimal git repo so git ls-files works
    git init -q "$TMP_DIR"
    git -C "$TMP_DIR" config user.email "test@test.local"
    git -C "$TMP_DIR" config user.name "Test Suite"
    _OLD_PWD="$PWD"
    cd "$TMP_DIR" || return 1
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$TMP_DIR"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: sweep-references-citations --dry-run exits 0 on empty repo" {
    run "$BREW_BASH" "$SCRIPT" --dry-run
    [ "$status" -eq 0 ]
}

@test "smoke: unrecognized argument exits 2" {
    run "$BREW_BASH" "$SCRIPT" --unknown-flag
    [ "$status" -eq 2 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: --dry-run reports old path as 'would change' without modifying file" {
    # Create a tracked markdown file with an old-style citation
    cat >"$TMP_DIR/doc.md" <<'EOF'
See references/05-ScriptDevelopment.md for details.
EOF
    git -C "$TMP_DIR" add doc.md
    git -C "$TMP_DIR" commit -q -m "add doc"

    run "$BREW_BASH" "$SCRIPT" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"would change"* ]]

    # File must be unchanged after dry-run
    grep -q 'references/05-ScriptDevelopment.md' "$TMP_DIR/doc.md"
}

@test "behavior: rewrites old citation to new path in a tracked file" {
    cat >"$TMP_DIR/guide.md" <<'EOF'
See references/05-ScriptDevelopment.md for the script guide.
EOF
    git -C "$TMP_DIR" add guide.md
    git -C "$TMP_DIR" commit -q -m "add guide"

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]

    # Old path should be gone; new path should be present
    grep -qF 'references/bash/01-ScriptDevelopment.md' "$TMP_DIR/guide.md"
    # Assert the old path is absent by counting occurrences (must be 0)
    old_count=$(grep -cF 'references/05-ScriptDevelopment.md' "$TMP_DIR/guide.md" || true)
    [ "$old_count" -eq 0 ]
}
