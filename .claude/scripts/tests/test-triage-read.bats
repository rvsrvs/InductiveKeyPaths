#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/triage-cache-read.sh — hybrid JSONL-cache-first,
# git-bug-label-fallback read path for persisted triage decisions.
# (Plan 2026-08-09-issue-triage-persistence-design, Phase 3).
#
# Three concerns are exercised:
#   1. JSONL FAST PATH — a pre-populated cache line is returned directly without
#      touching git-bug; the priority string printed is identical to the written value.
#   2. GIT-BUG FALLBACK — when the cache is absent or has no entry for the bug,
#      the script falls back to reading git-bug priority:P* labels.
#   3. COLD START — no cache, no git-bug label → exit 1 with no stdout output.
#
# The git-bug tests use a hermetic repo (setup_repo/teardown_repo pattern) and
# skip cleanly when git-bug is not installed.

REPO="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO/.claude/scripts/triage-cache-read.sh"
REAL_GIT="$(command -v git)"
REAL_CACHE="$REPO/.claude/triage-cache.jsonl"

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# write_jsonl_line <file> <bug-id> <priority> — append one JSONL record to <file>.
write_jsonl_line() {
    local file="$1" id="$2" prio="$3"
    printf '{"id":"%s","priority":"%s","title":"test","decided_at":"2026-08-09T00:00:00Z"}\n' \
        "$id" "$prio" >>"$file"
}

# ── Hermetic git-bug repo helpers ──────────────────────────────────────────

setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    (
        cd "$TMP" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    )
    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"
    PATH="$TMP/bin:$OLD_PATH"
    cd "$TMP" || return 1
    mkdir -p "$TMP/.claude"
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    rm -rf "$TMP"
    unset TMP OLD_PWD OLD_PATH
}

# file_bug_with_priority <priority> — create one kind:bug in the hermetic store
# and apply a priority:P* label; returns the bug ID via stdout.
file_bug_with_priority() {
    local prio="$1"
    local id
    id="$(git bug bug new --non-interactive -t "test bug $prio" -m "body" 2>/dev/null |
        head -n1 | awk '{print $1}')"
    git bug bug label new "$id" "kind:bug" >/dev/null 2>&1
    git bug bug label new "$id" "priority:$prio" >/dev/null 2>&1
    echo "$id"
}

# ===========================================================================
# JSONL fast path (no git-bug access needed)
# ===========================================================================

@test "JSONL fast path: returns priority from cache line" {
    # Write one JSONL record to the real-repo cache, run the script, then clean up.
    write_jsonl_line "$REAL_CACHE" "abc1234abcd" "P1"

    run "$BREW_BASH" "$SCRIPT" "abc1234abcd"
    rm -f "$REAL_CACHE"

    [ "$status" -eq 0 ]
    [ "$output" = "P1" ]
}

@test "JSONL fast path: returns correct priority when multiple entries exist" {
    TMP_CACHE="$(mktemp)"
    {
        printf '{"id":"aaabbbccc11","priority":"P0","title":"t","decided_at":"2026-08-09T00:00:00Z"}\n'
        printf '{"id":"aaabbbccc22","priority":"P2","title":"t","decided_at":"2026-08-09T00:00:00Z"}\n'
        printf '{"id":"aaabbbccc33","priority":"P3","title":"t","decided_at":"2026-08-09T00:00:00Z"}\n'
    } >"$TMP_CACHE"
    cp "$TMP_CACHE" "$REAL_CACHE"
    rm -f "$TMP_CACHE"

    run "$BREW_BASH" "$SCRIPT" "aaabbbccc22"
    rm -f "$REAL_CACHE"

    [ "$status" -eq 0 ]
    [ "$output" = "P2" ]
}

# ===========================================================================
# git-bug fallback (hermetic repo)
# ===========================================================================

@test "git-bug fallback: returns priority from priority:P* label on cache miss" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    bug_id="$(file_bug_with_priority P2)"

    run "$BREW_BASH" "$SCRIPT" "$bug_id"
    teardown_repo

    [ "$status" -eq 0 ]
    [ "$output" = "P2" ]
}

@test "git-bug fallback: after cache delete, re-reads from git-bug and returns same priority" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    bug_id="$(file_bug_with_priority P1)"
    # Write a cache line then delete it to simulate a cache miss.
    local_cache="$TMP/.claude/triage-cache.jsonl"
    write_jsonl_line "$local_cache" "$bug_id" "P1"
    rm -f "$local_cache"

    run "$BREW_BASH" "$SCRIPT" "$bug_id"
    teardown_repo

    [ "$status" -eq 0 ]
    [ "$output" = "P1" ]
}

# ===========================================================================
# Cold start: no cache, no labels → exit 1
# ===========================================================================

@test "cold start: no cache, no label → exit 1 with no output" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    bug_id="$(git bug bug new --non-interactive -t "unlabeled" -m "body" 2>/dev/null |
        head -n1 | awk '{print $1}')"
    git bug bug label new "$bug_id" "kind:bug" >/dev/null 2>&1

    run "$BREW_BASH" "$SCRIPT" "$bug_id"
    teardown_repo

    [ "$status" -eq 1 ]
    [ -z "$output" ]
}

@test "missing argument → exit 1" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
}
