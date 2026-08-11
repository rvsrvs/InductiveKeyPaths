#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-close-stop-bugs.sh — automatic closure of stale
# plan-stop-triage kind:bug entries when a plan lands.
#
# Three concern groups are exercised:
#   1. ARGUMENT VALIDATION — pure; no store access.
#   2. MATCHING LOGIC — store-based: confirms which bugs are selected (title prefix
#      match on "plan-implement STOP: <slug> Phase "), which are skipped (different
#      plan slug, non-stop-triage title format, already-closed), and that the work-list
#      is built correctly (empty → NONE).
#   3. MUTATION — store-based: CLOSED=<id> output, bug status after close, comment
#      added, dry-run leaves bugs open, multiple bugs all closed, mixed-plan set only
#      closes the target plan.
#   4. INTEGRATION — plan-land-prep.sh sources this script at Step 5b (grep-based;
#      no git-bug store access required).
#
# Store-based tests skip cleanly on a host without git-bug. All other tests always run.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPT="$ROOT/.claude/scripts/plan-close-stop-bugs.sh"
    TRIAGE="$ROOT/.claude/scripts/plan-stop-triage.sh"
    LAND_PREP="$ROOT/.claude/scripts/plan-land-prep.sh"
    PLAN_A="2026-08-10-plan-alpha"
    PLAN_B="2026-08-10-plan-beta"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# setup_repo — hermetic git-bug repo; git push/fetch shimmed to local no-ops.
# Mirrors the pattern in plan-stop-triage.bats.
setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    REAL_GIT="$(command -v git)"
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
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    rm -rf "$TMP"
    unset TMP OLD_PWD OLD_PATH REAL_GIT
}

# file_stop_bug <plan> <phase> <class> — file one plan-stop-triage bug via the real
# triage script. Returns the FILED=<id> line on stdout.
file_stop_bug() {
    "$BREW_BASH" "$TRIAGE" --plan "$1" --phase "$2" --class "$3" \
        --handoff "test handoff for plan=$1 phase=$2 class=$3"
}

# open_kind_bug_count — number of open kind:bug entries in the current store.
open_kind_bug_count() {
    git bug bug --format json 2>/dev/null |
        jq '[.[] | select(.status == "open") | select(any(.labels[]?; . == "kind:bug"))] | length'
}

# bug_status <id> — "open" or "closed" for a given bug id.
bug_status() {
    git bug bug show "$1" --format json 2>/dev/null | jq -r '.status'
}

# bug_comments <id> — all comment bodies joined with newlines.
bug_comments() {
    git bug bug show "$1" --format json 2>/dev/null |
        jq -r '.comments[]?.message // empty'
}

# ===========================================================================
# 1. Argument validation (pure; no store)
# ===========================================================================

@test "missing --plan → exit 1" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"--plan"* ]]
}

@test "unknown argument → exit 1" {
    run "$BREW_BASH" "$SCRIPT" --plan my-plan --bogus
    [ "$status" -eq 1 ]
}

@test "--timeout must be numeric → exit 1" {
    run "$BREW_BASH" "$SCRIPT" --plan my-plan --timeout notanumber
    [ "$status" -eq 1 ]
}

# ===========================================================================
# 2. Matching logic — no matching bugs
# ===========================================================================

@test "no bugs in store → NONE, exit 0" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
}

@test "stop-bug for a different plan slug → NONE (not selected)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_B" 1 completeness >/dev/null
    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    count="$(open_kind_bug_count)"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
    [ "$count" -eq 1 ]   # plan-B bug untouched
}

@test "bug with non-stop-triage title → NONE (not selected)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    # File a plain bug that is NOT a stop-triage bug.
    git bug bug new --non-interactive \
        -t "some unrelated bug for ${PLAN_A}" \
        -m "not a stop-triage entry" >/dev/null
    local id
    id="$(git bug bug --format json | jq -r '.[0].id')"
    git bug bug label new "$id" "kind:bug" >/dev/null 2>&1

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    count="$(open_kind_bug_count)"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
    [ "$count" -eq 1 ]   # unrelated bug untouched
}

# ===========================================================================
# 3. Mutation — CLOSED, dry-run, multiple bugs, mixed-plan sets
# ===========================================================================

@test "one matching stop-bug → CLOSED=<id>, bug is now closed" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_A" 2 scope >/dev/null
    # Get the full ID (triage returns a short prefix; enumerate returns the full SHA).
    full_id="$(git bug bug --format json | jq -r '.[0].id')"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    st="$(bug_status "$full_id")"
    count="$(open_kind_bug_count)"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [[ "$output_r" == "CLOSED=${full_id}" ]]
    [ "$st" = "closed" ]
    [ "$count" -eq 0 ]
}

@test "closed bug has an explanatory comment" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_A" 3 test-failure >/dev/null
    full_id="$(git bug bug --format json | jq -r '.[0].id')"

    "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" >/dev/null
    comments="$(bug_comments "$full_id")"
    teardown_repo

    [[ "$comments" == *"landed successfully"* ]] || [[ "$comments" == *"${PLAN_A}"* ]]
}

@test "multiple matching stop-bugs → all CLOSED=<id>" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_A" 1 completeness >/dev/null
    file_stop_bug "$PLAN_A" 2 scope >/dev/null

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    count="$(open_kind_bug_count)"
    # Count CLOSED= lines in the output.
    closed_lines="$(printf '%s\n' "$output_r" | grep -c '^CLOSED=' || true)"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [ "$closed_lines" -eq 2 ]
    [ "$count" -eq 0 ]
}

@test "mixed-plan set: only target plan's bugs are closed" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_A" 1 completeness >/dev/null
    file_stop_bug "$PLAN_B" 1 completeness >/dev/null
    # Identify which full ID belongs to which plan via title.
    id_a="$(git bug bug --format json | jq -r '.[] | select(.title | startswith("plan-implement STOP: '"$PLAN_A"'")) | .id')"
    id_b="$(git bug bug --format json | jq -r '.[] | select(.title | startswith("plan-implement STOP: '"$PLAN_B"'")) | .id')"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    st_a="$(bug_status "$id_a")"
    st_b="$(bug_status "$id_b")"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [[ "$output_r" == *"CLOSED=${id_a}"* ]]
    [[ "$output_r" != *"CLOSED=${id_b}"* ]]
    [ "$st_a" = "closed" ]
    [ "$st_b" = "open" ]   # plan-B bug untouched
}

@test "dry-run: WOULD-CLOSE=<id> printed, bug stays open" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_A" 4 test-validity >/dev/null
    full_id="$(git bug bug --format json | jq -r '.[0].id')"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" --dry-run
    status_r="$status"
    output_r="$output"
    st="$(bug_status "$full_id")"
    count="$(open_kind_bug_count)"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [[ "$output_r" == "WOULD-CLOSE=${full_id}" ]]
    [ "$st" = "open" ]
    [ "$count" -eq 1 ]
}

@test "dry-run: multiple bugs → all WOULD-CLOSE, none closed" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_A" 1 completeness >/dev/null
    file_stop_bug "$PLAN_A" 2 scope >/dev/null

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" --dry-run
    status_r="$status"
    output_r="$output"
    count="$(open_kind_bug_count)"
    would_close_lines="$(printf '%s\n' "$output_r" | grep -c '^WOULD-CLOSE=' || true)"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [ "$would_close_lines" -eq 2 ]
    [[ "$output_r" != *"CLOSED="* ]]
    [ "$count" -eq 2 ]
}

@test "idempotent: re-run on already-closed plan finds NONE" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    file_stop_bug "$PLAN_A" 1 completeness >/dev/null
    "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" >/dev/null   # first run closes it

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"           # second run sees no open bugs
    status_r="$status"
    output_r="$output"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
}

@test "stop-bug for plan-A Phase 1 is selected; plan-B Phase 1 is not" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    # Verify the prefix match is slug-exact (plan-A slug is not a prefix of plan-B slug).
    file_stop_bug "$PLAN_A" 1 scope >/dev/null
    file_stop_bug "$PLAN_B" 1 scope >/dev/null

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    # Only one CLOSED line (plan-B untouched), and it is a CLOSED= line.
    closed_lines="$(printf '%s\n' "$output_r" | grep -c '^CLOSED=' || true)"
    teardown_repo

    [ "$status_r" -eq 0 ]
    [ "$closed_lines" -eq 1 ]
    [[ "$output_r" != *"NONE"* ]]
}

# ===========================================================================
# 4. Integration — plan-land-prep.sh references plan-close-stop-bugs.sh
# ===========================================================================

@test "plan-land-prep.sh calls plan-close-stop-bugs.sh" {
    grep -q "plan-close-stop-bugs" "$LAND_PREP"
}
