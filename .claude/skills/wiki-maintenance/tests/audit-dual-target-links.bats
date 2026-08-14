#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for audit-dual-target-links.sh

SCRIPT="${BATS_TEST_DIRNAME}/../scripts/audit-dual-target-links.sh"
BREW_BASH="/opt/homebrew/bin/bash"

# Each test builds its own temp vault and cleans it up.
setup() {
    VAULT="$(mktemp -d)"
}

teardown() {
    rm -rf "$VAULT"
}

# ── Helpers ──────────────────────────────────────────────────────────────────

make_nested() {
    local rel="$1" content="$2"
    mkdir -p "$VAULT/$(dirname "$rel")"
    printf '%s\n' "$content" > "$VAULT/$rel"
}

make_root() {
    local name="$1" content="$2"
    printf '%s\n' "$content" > "$VAULT/$name"
}

# ── Clean vault ───────────────────────────────────────────────────────────────

@test "clean vault exits 0 with OK message" {
    make_nested "Optics/Lens.md" "# Lens\n\n[[Optics/Prism]] is related."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"OK"* ]]
}

# ── nested_hyphen_wikilink ────────────────────────────────────────────────────

@test "nested page with [[NS-Page]] flagged as nested_hyphen_wikilink" {
    make_nested "Optics/Lens.md" "# Lens\n\nSee [[Optics-Prism]] for more."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"nested_hyphen_wikilink"* ]]
    [[ "$output" == *"Optics/Lens.md"* ]]
    [[ "$output" == *"[[Optics-Prism]]"* ]]
}

@test "nested page with [[NS-Page|label]] flagged" {
    make_nested "TypeTheory/Yoneda.md" "# Yoneda\n\nRelated: [[TypeTheory-Lens|Lens]]."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"nested_hyphen_wikilink"* ]]
    [[ "$output" == *"[[TypeTheory-Lens|Lens]]"* ]]
}

@test "nested page with [[NS/Page]] (slash) not flagged as hyphen" {
    make_nested "Optics/Lens.md" "# Lens\n\nSee [[Optics/Prism]] for more."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
}

@test "root-level file with [[NS-Page]] NOT flagged (not nested)" {
    make_root "Home.md" "# Home\n\n[[Optics-Lens|Lens]]"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
}

# ── generated_slash_wikilink ──────────────────────────────────────────────────

@test "generated root slug with [[NS/Page]] flagged as generated_slash_wikilink" {
    make_root "Optics-Lens.md" "---\ngithub-wiki-slug-of: Optics/Lens.md\n---\n\n[[Optics/Prism]] is wrong here."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"generated_slash_wikilink"* ]]
    [[ "$output" == *"Optics-Lens.md"* ]]
}

@test "non-generated root file with [[NS/Page]] not flagged as generated_slash" {
    make_root "Home.md" "# Home\n\n[[Optics/Lens]] exists."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
}

@test "generated file detected by github-wiki-mirror-of marker" {
    make_root "index.md" "---\ngithub-wiki-mirror-of: Home.md\n---\n\n[[Optics/Lens]] is wrong."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"generated_slash_wikilink"* ]]
}

# ── table_wikilink_with_pipe ──────────────────────────────────────────────────

@test "table row with [[target|label]] flagged as table_wikilink_with_pipe" {
    make_root "Home.md" "| [[Optics-Lens|Lens]] | description |"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"table_wikilink_with_pipe"* ]]
    [[ "$output" == *"Home.md"* ]]
}

@test "table row with escaped pipe [[target\\|label]] NOT flagged" {
    make_root "Home.md" "| [[Optics-Lens\|Lens]] | description |"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
}

@test "non-table line with [[target|label]] not flagged as table violation" {
    make_nested "Optics/Lens.md" "See [[Optics/Prism|Prism]] for more."
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
}

# ── Skip dirs ─────────────────────────────────────────────────────────────────

@test "files under .claude/ are skipped" {
    mkdir -p "$VAULT/.claude/skills/test"
    printf '[[Optics-Bad]]\n' > "$VAULT/.claude/skills/test/SKILL.md"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
}

@test "files under .git/ are skipped" {
    mkdir -p "$VAULT/.git"
    printf '[[Optics-Bad]]\n' > "$VAULT/.git/COMMIT_EDITMSG"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
}

# ── TOTAL count ───────────────────────────────────────────────────────────────

@test "TOTAL line appears when issues found" {
    make_nested "Optics/A.md" "[[Optics-Bad]]"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"TOTAL issues:"* ]]
}

@test "multiple issues across categories all reported" {
    make_nested "Optics/A.md" "[[Optics-Bad]]"
    make_root "Home.md" "| [[Optics-Lens|Label]] | x |"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"nested_hyphen_wikilink"* ]]
    [[ "$output" == *"table_wikilink_with_pipe"* ]]
}
