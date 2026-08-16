#!/usr/bin/env bats
# Judge tests for wiki-audit-discover.sh (HarnessRefactoring B9 — the knowledge pack's A5 eviction).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
SCRIPT="${SCRIPTS_DIR}/wiki-audit-discover.sh"

setup() {
    VAULT="${BATS_TEST_TMPDIR}/vault"
    mkdir -p "$VAULT"
}

page() {
    local path="$1"
    mkdir -p "$(dirname "$VAULT/$path")"
    printf '# %s\n\nbody\n' "$(basename "$path" .md)" >"$VAULT/$path"
}

alias_page() {
    local path="$1"
    mkdir -p "$(dirname "$VAULT/$path")"
    printf '<!-- github-wiki-slug-of: Tech/Thing.md -->\n\ncontent\n' >"$VAULT/$path"
}

@test "discoverListsSourcePagesSorted" {
    [ -f "$SCRIPT" ]
    page "Tech/Thing.md"
    page "Business/Plan.md"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *'"pages":["Business/Plan.md","Tech/Thing.md"]'* ]]
    [[ "$output" == *'"pageCount":2'* ]]
}

@test "discoverExcludesGeneratedAliases" {
    [ -f "$SCRIPT" ]
    page "Tech/Thing.md"
    alias_page "Tech-Thing.md"
    alias_page "Business-Plan.md"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *'"pages":["Tech/Thing.md"]'* ]]
    [[ "$output" == *'"excludedAliases":2'* ]]
}

@test "discoverEmptyVaultIsNotAnError" {
    [ -f "$SCRIPT" ]
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *'"pages":[]'* ]]
    [[ "$output" == *'"pageCount":0'* ]]
    [[ "$output" == *'"excludedAliases":0'* ]]
}

@test "discoverIgnoresGitDirectoryAndNonMarkdown" {
    [ -f "$SCRIPT" ]
    page "Tech/Thing.md"
    mkdir -p "$VAULT/.git"
    printf '# Hidden\n' >"$VAULT/.git/Hidden.md"
    printf 'not markdown\n' >"$VAULT/Tech/notes.txt"
    run "$BREW_BASH" "$SCRIPT" "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *'"pageCount":1'* ]]
    [[ "$output" != *"Hidden.md"* ]]
    [[ "$output" != *"notes.txt"* ]]
}

@test "discoverMissingVaultExitsTwo" {
    [ -f "$SCRIPT" ]
    run "$BREW_BASH" "$SCRIPT" "${BATS_TEST_TMPDIR}/nope"
    [ "$status" -eq 2 ]
}
