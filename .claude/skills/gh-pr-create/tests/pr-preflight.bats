#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for gh-pr-create/scripts/pr-preflight.sh — the extracted Steps 2–5 derivation
# (confirm-pushed / detect-base / rebase-freshness / existing-PR / commit material).
#
# Each test builds a throwaway repo with a bare `origin`, on a `wt/*` branch so BASE pins to
# master deterministically (the wt/* rule needs no gh). By default PATH has no working GitHub
# remote for `gh pr view`, so EXISTING_PR stays false unless a test installs a `gh` stub.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ORIGIN="$(mktemp -d)"
    git init -q --bare "$ORIGIN"
    WORK="$(mktemp -d)"
    STUB_BIN="$WORK/.stub-bin"
    mkdir -p "$STUB_BIN"
    _OLD_PATH="$PATH"
    cd "$WORK"
    git init -q
    git config user.email t@example.com
    git config user.name tester
    git remote add origin "$ORIGIN"
    # Base branch: master, pushed to origin.
    git checkout -q -b master
    printf 'base\n' > f.txt
    git add -A
    git commit -qm "base commit"
    git push -q origin master
    # Feature branch on a wt/* name (→ BASE=master, no gh needed).
    git checkout -q -b wt/test
    printf 'feature\n' >> f.txt
    git commit -qam "feature: add a line"
}

teardown() {
    PATH="$_OLD_PATH"
    cd /
    rm -rf "$ORIGIN" "$WORK"
    unset ORIGIN WORK STUB_BIN _OLD_PATH
}

# stub_gh_pr_view <state> [url]
# Installs a PATH-first `gh` that answers `pr view --json url,state` for EXISTING_PR tests.
stub_gh_pr_view() {
    local state="$1" url="${2:-https://example.test/pr/1}"
    {
        printf '#!/opt/homebrew/bin/bash\n'
        printf 'if [[ "$1" == "pr" && "$2" == "view" ]]; then\n'
        printf '  printf '"'"'{"url":"%s","state":"%s"}\\n'"'"' "%s" "%s"\n' "$url" "$state"
        printf '  exit 0\n'
        printf 'fi\n'
        printf 'exit 1\n'
    } >"$STUB_BIN/gh"
    chmod +x "$STUB_BIN/gh"
    PATH="$STUB_BIN:$PATH"
}

# ---------------------------------------------------------------------------
# All clear — pushed, rebased, no existing PR
# ---------------------------------------------------------------------------

@test "all clear: pushed, rebased, no PR" {
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" BRANCH)" = "wt/test" ]
    [ "$(emitted "$output" REMOTE_EXISTS)" = "true" ]
    [ "$(emitted "$output" UNPUSHED)" = "0" ]
    [ "$(emitted "$output" BASE)" = "master" ]
    [ "$(emitted "$output" BASE_REF)" = "origin/master" ]
    [ "$(emitted "$output" BEHIND_BASE)" = "0" ]
    [ "$(emitted "$output" EXISTING_PR)" = "false" ]
    [ "$(emitted "$output" COMMIT_COUNT)" = "1" ]
}

# ---------------------------------------------------------------------------
# Unpushed commits — remote exists but HEAD is ahead
# ---------------------------------------------------------------------------

@test "unpushed commits: UNPUSHED greater than 0" {
    git push -q origin wt/test
    printf 'more\n' >> f.txt
    git commit -qam "feature: another line"
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" REMOTE_EXISTS)" = "true" ]
    [ "$(emitted "$output" UNPUSHED)" = "1" ]
}

# ---------------------------------------------------------------------------
# Branch never pushed — no origin/<branch>
# ---------------------------------------------------------------------------

@test "no remote branch: REMOTE_EXISTS=false, UNPUSHED=0" {
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" REMOTE_EXISTS)" = "false" ]
    [ "$(emitted "$output" UNPUSHED)" = "0" ]
}

# ---------------------------------------------------------------------------
# Behind base — origin/master advanced after the branch was cut
# ---------------------------------------------------------------------------

@test "behind base: BEHIND_BASE greater than 0" {
    git push -q origin wt/test
    # Advance origin/master past wt/test.
    git checkout -q master
    printf 'master-advances\n' >> f.txt
    git commit -qam "master: later work"
    git push -q origin master
    git checkout -q wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" BEHIND_BASE)" = "1" ]
}

# ---------------------------------------------------------------------------
# Commit material sections are emitted for drafting
# ---------------------------------------------------------------------------

@test "commit material: COMMITS / MESSAGES / RECENT BASE sections present" {
    git push -q origin wt/test
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"===COMMITS (oneline, origin/master..HEAD)==="* ]]
    [[ "$output" == *"===MESSAGES (full, origin/master..HEAD)==="* ]]
    [[ "$output" == *"===RECENT BASE (style reference)==="* ]]
    [[ "$output" == *"feature: add a line"* ]]
}

# ---------------------------------------------------------------------------
# Bad input
# ---------------------------------------------------------------------------

@test "unexpected argument: exits 1" {
    run "$BREW_BASH" "$PR_PREFLIGHT" --bogus
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# EXISTING_PR is OPEN-only (MERGED/CLOSED on long-lived wt/* must not block)
# ---------------------------------------------------------------------------

@test "OPEN PR: EXISTING_PR=true with URL and state" {
    git push -q origin wt/test
    stub_gh_pr_view "OPEN" "https://example.test/pr/99"
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" EXISTING_PR)" = "true" ]
    [ "$(emitted "$output" EXISTING_PR_STATE)" = "OPEN" ]
    [ "$(emitted "$output" EXISTING_PR_URL)" = "https://example.test/pr/99" ]
}

@test "MERGED PR: EXISTING_PR=false (not a create-blocker)" {
    git push -q origin wt/test
    stub_gh_pr_view "MERGED" "https://example.test/pr/104"
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" EXISTING_PR)" = "false" ]
    # URL/state only emitted when EXISTING_PR=true
    [[ "$output" != *"EXISTING_PR_URL="* ]]
}

@test "CLOSED PR: EXISTING_PR=false" {
    git push -q origin wt/test
    stub_gh_pr_view "CLOSED" "https://example.test/pr/50"
    run "$BREW_BASH" "$PR_PREFLIGHT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" EXISTING_PR)" = "false" ]
}
