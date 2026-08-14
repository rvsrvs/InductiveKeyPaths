#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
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
# Store-based tests share one hermetic fixture per file (setup_file) instead of one
# per test. Because git-bug never deletes a bug (append-only CRDT), every count-based
# assertion is a DELTA relative to a `before` snapshot taken at the top of the test,
# not an absolute count — and every test that leaves one of ITS OWN bugs open (the
# dry-run tests, and the mixed-plan test's other-plan bug, by design) explicitly
# closes it before finishing, via close_bug_if_open (direct git-bug call, not the
# script under test), so no test's residue leaks into a later test's assertions.
# Bug IDs are captured from each creator's own FILED=<id> / new-bug stdout, never by
# re-querying the store's bug list and indexing (that index is only stable in an
# empty store, which is no longer guaranteed once fixture creation is shared).
#
# Store-based tests skip cleanly on a host without git-bug. All other tests always run.

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# setup_file runs ONCE for the whole file (bats-core), in a separate process from
# every setup()/@test/teardown() — builds the hermetic repo once into
# $BATS_FILE_TMPDIR instead of every store-based test separately paying git-init +
# a cold `git bug user new`. Must never fail the whole file on a host without
# git-bug: individual tests still gate on gitbug_available || skip.
setup_file() {
    gitbug_available || return 0
    REAL_GIT="$(command -v git)"
    (
        cd "$BATS_FILE_TMPDIR" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    ) || true
    mkdir -p "$BATS_FILE_TMPDIR/bin"
    cat >"$BATS_FILE_TMPDIR/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$BATS_FILE_TMPDIR/bin/git"
    return 0
}

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPT="$ROOT/.claude/scripts/plan-close-stop-bugs.sh"
    TRIAGE="$ROOT/.claude/scripts/plan-stop-triage.sh"
    LAND_PREP="$ROOT/.claude/scripts/plan-land-prep.sh"
    PLAN_A="2026-08-10-plan-alpha"
    PLAN_B="2026-08-10-plan-beta"
}

# enter_fixture / leave_fixture — cd + PATH into the already-initialized file-level
# fixture (built once by setup_file). No init work happens here.
enter_fixture() {
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    PATH="$BATS_FILE_TMPDIR/bin:$OLD_PATH"
    cd "$BATS_FILE_TMPDIR" || return 1
}

leave_fixture() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    unset OLD_PWD OLD_PATH
}

# file_stop_bug <plan> <phase> <class> — file one plan-stop-triage bug via the real
# triage script. Prints the script's own `FILED=<id>` line on stdout; callers extract
# the id with `${filed#FILED=}` rather than re-querying the store.
file_stop_bug() {
    "$BREW_BASH" "$TRIAGE" --plan "$1" --phase "$2" --class "$3" \
        --handoff "test handoff for plan=$1 phase=$2 class=$3"
}

# resolve_full_id <short-id> — plan-stop-triage.sh's FILED= line returns git-bug's
# short (prefix) id, but plan-close-stop-bugs.sh reports CLOSED=/WOULD-CLOSE= with
# the FULL id — needed wherever a test does an exact (not substring) match against
# that output. Resolves via a prefix lookup, safe on a shared/growing store (unlike
# indexing the bug list, which is only safe when the store is known-empty).
resolve_full_id() {
    local short="$1"
    git bug bug --format json 2>/dev/null | jq -r --arg p "$short" '.[] | select(.id | startswith($p)) | .id'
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

# close_bug_if_open <id> — idempotent direct git-bug close, used ONLY for test
# self-cleanup (never as part of the behavior under test) so a test that
# deliberately leaves its own bug open (dry-run; the other-plan bug in the
# mixed-plan test) does not leak an open bug into a later test's assertions.
close_bug_if_open() {
    git bug bug status close "$1" >/dev/null 2>&1 || true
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
    enter_fixture

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
}

@test "stop-bug for a different plan slug → NONE (not selected)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    before="$(open_kind_bug_count)"
    filed="$(file_stop_bug "$PLAN_B" 1 completeness)"
    b_id="${filed#FILED=}"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    after="$(open_kind_bug_count)"
    close_bug_if_open "$b_id"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
    [ "$((after - before))" -eq 1 ] # plan-B bug added, untouched by the plan-A run
}

@test "bug with non-stop-triage title → NONE (not selected)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    before="$(open_kind_bug_count)"
    # File a plain bug that is NOT a stop-triage bug.
    id="$(git bug bug new --non-interactive \
        -t "some unrelated bug for ${PLAN_A}" \
        -m "not a stop-triage entry" | head -n1 | awk '{print $1}')"
    git bug bug label new "$id" "kind:bug" >/dev/null 2>&1

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    after="$(open_kind_bug_count)"
    close_bug_if_open "$id"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
    [ "$((after - before))" -eq 1 ] # unrelated bug added, untouched
}

# ===========================================================================
# 3. Mutation — CLOSED, dry-run, multiple bugs, mixed-plan sets
# ===========================================================================

@test "one matching stop-bug → CLOSED=<id>, bug is now closed" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    before="$(open_kind_bug_count)"
    filed="$(file_stop_bug "$PLAN_A" 2 scope)"
    full_id="$(resolve_full_id "${filed#FILED=}")"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    st="$(bug_status "$full_id")"
    after="$(open_kind_bug_count)"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [[ "$output_r" == "CLOSED=${full_id}" ]]
    [ "$st" = "closed" ]
    [ "$after" -eq "$before" ] # net zero: the one new bug it created is now closed
}

@test "closed bug has an explanatory comment" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    filed="$(file_stop_bug "$PLAN_A" 3 test-failure)"
    full_id="${filed#FILED=}"

    "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" >/dev/null
    comments="$(bug_comments "$full_id")"
    leave_fixture

    [[ "$comments" == *"landed successfully"* ]] || [[ "$comments" == *"${PLAN_A}"* ]]
}

@test "multiple matching stop-bugs → all CLOSED=<id>" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    before="$(open_kind_bug_count)"
    file_stop_bug "$PLAN_A" 1 completeness >/dev/null
    file_stop_bug "$PLAN_A" 2 scope >/dev/null

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    after="$(open_kind_bug_count)"
    # Count CLOSED= lines in the output.
    closed_lines="$(printf '%s\n' "$output_r" | grep -c '^CLOSED=' || true)"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$closed_lines" -eq 2 ]
    [ "$after" -eq "$before" ] # net zero: both new bugs it created are now closed
}

@test "mixed-plan set: only target plan's bugs are closed" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    filed_a="$(file_stop_bug "$PLAN_A" 1 completeness)"
    id_a="${filed_a#FILED=}"
    filed_b="$(file_stop_bug "$PLAN_B" 1 completeness)"
    id_b="${filed_b#FILED=}"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    st_a="$(bug_status "$id_a")"
    st_b="$(bug_status "$id_b")"
    # plan-B bug is intentionally left open by the script under test — close it now
    # (after capturing st_b) so it doesn't leak into a later test's plan-A-scoped run.
    close_bug_if_open "$id_b"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [[ "$output_r" == *"CLOSED=${id_a}"* ]]
    [[ "$output_r" != *"CLOSED=${id_b}"* ]]
    [ "$st_a" = "closed" ]
    [ "$st_b" = "open" ] # plan-B bug untouched (captured before cleanup, above)
}

@test "dry-run: WOULD-CLOSE=<id> printed, bug stays open" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    before="$(open_kind_bug_count)"
    filed="$(file_stop_bug "$PLAN_A" 4 test-validity)"
    full_id="$(resolve_full_id "${filed#FILED=}")"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" --dry-run
    status_r="$status"
    output_r="$output"
    st="$(bug_status "$full_id")"
    after="$(open_kind_bug_count)"
    # dry-run intentionally leaves this bug open — close it now (after capturing
    # st, above) so it doesn't leak into a later test's real (non-dry-run) run.
    close_bug_if_open "$full_id"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [[ "$output_r" == "WOULD-CLOSE=${full_id}" ]]
    [ "$st" = "open" ]
    [ "$((after - before))" -eq 1 ]
}

@test "dry-run: multiple bugs → all WOULD-CLOSE, none closed" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    before="$(open_kind_bug_count)"
    filed1="$(file_stop_bug "$PLAN_A" 1 completeness)"
    id1="${filed1#FILED=}"
    filed2="$(file_stop_bug "$PLAN_A" 2 scope)"
    id2="${filed2#FILED=}"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" --dry-run
    status_r="$status"
    output_r="$output"
    after="$(open_kind_bug_count)"
    would_close_lines="$(printf '%s\n' "$output_r" | grep -c '^WOULD-CLOSE=' || true)"
    # dry-run leaves both open by design — close them now so they don't leak.
    close_bug_if_open "$id1"
    close_bug_if_open "$id2"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$would_close_lines" -eq 2 ]
    [[ "$output_r" != *"CLOSED="* ]]
    [ "$((after - before))" -eq 2 ]
}

@test "idempotent: re-run on already-closed plan finds NONE" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    file_stop_bug "$PLAN_A" 1 completeness >/dev/null
    "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" >/dev/null # first run closes it

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A" # second run sees no open bugs
    status_r="$status"
    output_r="$output"
    leave_fixture

    [ "$status_r" -eq 0 ]
    [ "$output_r" = "NONE" ]
}

@test "stop-bug for plan-A Phase 1 is selected; plan-B Phase 1 is not" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture

    # Verify the prefix match is slug-exact (plan-A slug is not a prefix of plan-B slug).
    filed_a="$(file_stop_bug "$PLAN_A" 1 scope)"
    id_a="${filed_a#FILED=}"
    filed_b="$(file_stop_bug "$PLAN_B" 1 scope)"
    id_b="${filed_b#FILED=}"

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_A"
    status_r="$status"
    output_r="$output"
    # Only one CLOSED line (plan-B untouched), and it is a CLOSED= line.
    closed_lines="$(printf '%s\n' "$output_r" | grep -c '^CLOSED=' || true)"
    close_bug_if_open "$id_b" # cleanup: plan-B bug is intentionally left open
    leave_fixture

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
