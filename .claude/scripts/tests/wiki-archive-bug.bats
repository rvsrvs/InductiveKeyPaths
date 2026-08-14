#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for wiki-archive-bug.sh — atomic bug archival to wiki Reference/Bugs/
# (Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline, Phase 5)

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    SCRIPT="$SCRIPTS/wiki-archive-bug.sh"

    # Isolated temp dir for wiki fixture
    WIKI_TMP="$(mktemp -d)"
    git init -q "$WIKI_TMP"
    git -C "$WIKI_TMP" config user.email "test@test.local"
    git -C "$WIKI_TMP" config user.name "Test Suite"
    git -C "$WIKI_TMP" commit -q --allow-empty -m "initial"

    # Override WIKI_ROOT so the script uses our fixture instead of the real worktree
    # Override GITBUG_STORE_LOCK to an isolated lock so tests don't contend with the real store
    LOCK_TMP="$(mktemp)"
    export WIKI_ROOT="$WIKI_TMP"
    export GITBUG_STORE_LOCK="$LOCK_TMP"
}

teardown() {
    rm -rf "$WIKI_TMP"
    rm -f "$LOCK_TMP"
    unset WIKI_ROOT GITBUG_STORE_LOCK
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

@test "script exists with brew-bash shebang and three-field header" {
    [ -f "$SCRIPT" ]
    head -1 "$SCRIPT" | grep -q '#!/opt/homebrew/bin/bash'
    grep -q '^# when:' "$SCRIPT"
    grep -q '^# usage:' "$SCRIPT"
    grep -q '^# approved: yes' "$SCRIPT"
}

@test "script sources wiki-root.sh" {
    grep -q 'wiki-root.sh' "$SCRIPT"
}

@test "script sources gitbug-store-lock.sh" {
    grep -q 'gitbug-store-lock.sh' "$SCRIPT"
}

@test "script uses with_store_lock for all git-bug calls" {
    # Every `git bug bug show` call must be wrapped in with_store_lock
    # (no bare `git bug bug show` outside of with_store_lock)
    while IFS= read -r line; do
        if echo "$line" | grep -qE 'git bug bug show' &&
            ! echo "$line" | grep -qE 'with_store_lock.*git bug'; then
            echo "Bare git-bug call found: $line" >&2
            return 1
        fi
    done <"$SCRIPT"
}

@test "fails with usage message when no bug-id given" {
    # WIKI_ROOT_LIB_SOURCED=1 prevents wiki-root.sh from failing on missing worktree
    # so the :? expansion for BUG_ID is what triggers failure (not wiki-root.sh)
    run env WIKI_ROOT_LIB_SOURCED=1 WIKI_ROOT="$WIKI_TMP" \
        "$BREW_BASH" "$SCRIPT"
    [ "$status" -ne 0 ]
    # bash :? expansion prints to stderr; bats captures both streams in $output
    [[ "${output}" == *"wiki-archive-bug.sh"* ]] ||
        [[ "${output}" == *"usage:"* ]] ||
        [[ "${lines[*]}" == *"wiki-archive-bug"* ]]
}

@test "archives a closed bug to Reference/Bugs/<slug>.md" {
    gitbug_available || skip "git-bug not installed"
    jq --version >/dev/null 2>&1 || skip "jq not installed"

    # Pick any closed kind:bug from the store
    BUG_ID="$("$BREW_BASH" "$SCRIPTS/plan-bug-enumerate.sh" --kind bug 2>/dev/null |
        grep $'\tclosed\t' | head -1 | cut -f1 || true)"
    [[ -n "$BUG_ID" ]] || skip "no closed kind:bug entries in store"

    SLUG="$(git bug bug show "$BUG_ID" --field shortId 2>/dev/null || true)"
    [[ -n "$SLUG" ]] || skip "could not get shortId for $BUG_ID"

    # WIKI_ROOT_LIB_SOURCED=1 prevents wiki-root.sh from recomputing WIKI_ROOT
    # from the repo structure (which would fail: .worktrees/wiki does not exist yet)
    run env WIKI_ROOT_LIB_SOURCED=1 WIKI_ROOT="$WIKI_TMP" GITBUG_STORE_LOCK="$LOCK_TMP" \
        "$BREW_BASH" "$SCRIPT" "$BUG_ID"
    # Allow exit 1 only if push fails (expected: wiki-github remote absent in fixture)
    # The commit step must still have run — check Reference/Bugs/ was populated
    [ -f "$WIKI_TMP/Reference/Bugs/${SLUG}.md" ]
    grep -qF "**ID:** ${SLUG}" "$WIKI_TMP/Reference/Bugs/${SLUG}.md"
    # Committed to wiki git history
    git -C "$WIKI_TMP" log --oneline | grep -qF "Archive bug ${SLUG}"
}

@test "idempotent: second run skips commit, retries push" {
    gitbug_available || skip "git-bug not installed"
    jq --version >/dev/null 2>&1 || skip "jq not installed"

    BUG_ID="$("$BREW_BASH" "$SCRIPTS/plan-bug-enumerate.sh" --kind bug 2>/dev/null |
        grep $'\tclosed\t' | head -1 | cut -f1 || true)"
    [[ -n "$BUG_ID" ]] || skip "no closed kind:bug entries in store"

    SLUG="$(git bug bug show "$BUG_ID" --field shortId 2>/dev/null || true)"
    [[ -n "$SLUG" ]] || skip "could not get shortId for $BUG_ID"

    # Pre-seed: create and commit the file manually to simulate prior archival
    mkdir -p "$WIKI_TMP/Reference/Bugs"
    printf '# Already archived\n' >"$WIKI_TMP/Reference/Bugs/${SLUG}.md"
    git -C "$WIKI_TMP" add "Reference/Bugs/${SLUG}.md"
    git -C "$WIKI_TMP" commit -q -m "Archive bug ${SLUG}: pre-existing"

    COMMIT_BEFORE="$(git -C "$WIKI_TMP" rev-parse HEAD)"

    # Second run: script must detect already-committed and skip commit
    # WIKI_ROOT_LIB_SOURCED=1 prevents wiki-root.sh from recomputing WIKI_ROOT
    run env WIKI_ROOT_LIB_SOURCED=1 WIKI_ROOT="$WIKI_TMP" GITBUG_STORE_LOCK="$LOCK_TMP" \
        "$BREW_BASH" "$SCRIPT" "$BUG_ID"
    # Allow push failure (no wiki-github remote in fixture), but commit must not change
    COMMIT_AFTER="$(git -C "$WIKI_TMP" rev-parse HEAD)"
    [ "$COMMIT_BEFORE" = "$COMMIT_AFTER" ]
    [[ "$output" == *"Already archived"* ]] || [[ "${lines[*]}" == *"skipping commit"* ]]
}
