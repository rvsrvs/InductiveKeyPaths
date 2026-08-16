#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-stop-triage.sh — plan-implement STOP self-triage
# (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 4, Decision D3).
#
# Three concerns are exercised:
#   1. PRIORITY MAPPING — the pure stop-cause CLASS → priority function (no store):
#      a blocking gate class is high, a scope drift is med, anything else low.
#   2. SIGNATURE — the de-dup signature is a stable function of plan+phase+class.
#   3. FILING / DE-DUP — against a hermetic git-bug repo: a first STOP FILES exactly
#      one kind:bug carrying the mapped priority label; a re-run with the SAME
#      signature files NONE (DEDUP); a DIFFERENT class files a second, distinct bug.
#      "Clean completion files none" is a structural property of the workflow (it
#      never CALLS this script on the COMPLETE path) and is pinned by the workflow
#      STOP-path contract in .claude/workflows/tests/run-tests.sh, not here — this
#      script cannot file a bug unless invoked.
#
# The filing tests skip cleanly on a host without git-bug; the pure mapping and
# signature tests always run.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPT="$ROOT/.claude/scripts/plan-stop-triage.sh"
    PLAN="2026-07-29-a-triage-fixture"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a `git` shim whose push/fetch
# are local no-ops (mirrors plan-store-lock.bats). Forwards every other subcommand
# — including all `git bug` calls — to the real git.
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

# open_bug_count — number of open kind:bug bugs in the current store.
open_bug_count() {
    git bug bug --format json 2>/dev/null |
        jq '[.[] | select(.status == "open") | select(any(.labels[]?; . == "kind:bug"))] | length'
}

# ===========================================================================
# Priority mapping (pure; no store access)
# ===========================================================================

@test "priority: blocking gate classes map to high" {
    for c in test-failure test-validity completeness; do
        run "$BREW_BASH" "$SCRIPT" priority --class "$c"
        [ "$status" -eq 0 ]
        [ "$output" = "high" ] || {
            echo "class $c expected high, got $output"
            false
        }
    done
}

@test "priority: scope maps to med" {
    run "$BREW_BASH" "$SCRIPT" priority --class scope
    [ "$status" -eq 0 ]
    [ "$output" = "med" ]
}

@test "priority: an unknown / warning class maps to low" {
    run "$BREW_BASH" "$SCRIPT" priority --class whatever
    [ "$status" -eq 0 ]
    [ "$output" = "low" ]
}

@test "priority: missing --class → exit 1" {
    run "$BREW_BASH" "$SCRIPT" priority
    [ "$status" -eq 1 ]
}

# ===========================================================================
# Signature (stable function of plan+phase+class)
# ===========================================================================

@test "signature is stable and encodes plan/phase/class" {
    run "$BREW_BASH" "$SCRIPT" signature --plan "$PLAN" --phase 4 --class scope
    [ "$status" -eq 0 ]
    [ "$output" = "stop-cause: plan=$PLAN phase=4 class=scope" ]
}

@test "signature differs when the class differs" {
    a="$("$BREW_BASH" "$SCRIPT" signature --plan "$PLAN" --phase 4 --class scope)"
    b="$("$BREW_BASH" "$SCRIPT" signature --plan "$PLAN" --phase 4 --class completeness)"
    [ "$a" != "$b" ]
}

@test "signature: missing a required field → exit 1" {
    run "$BREW_BASH" "$SCRIPT" signature --plan "$PLAN" --phase 4
    [ "$status" -eq 1 ]
}

@test "stopTriageAcceptsCode" {
    run "$BREW_BASH" "$SCRIPT" signature --plan "$PLAN" --phase 4 --class scope --code impl
    [ "$status" -eq 0 ]
}

@test "stopTriageSignatureIncludesCode" {
    run "$BREW_BASH" "$SCRIPT" signature --plan "$PLAN" --phase 4 --class scope --code verify
    [ "$status" -eq 0 ]
    [[ "$output" == *"code=verify"* ]]
}

@test "stopTriageClassStillWorks" {
    run "$BREW_BASH" "$SCRIPT" priority --class test-failure
    [ "$status" -eq 0 ]
    [ "$output" = "high" ]
}

# ===========================================================================
# Filing / de-dup (hermetic git-bug repo)
# ===========================================================================

@test "a first STOP files exactly one prioritized kind:bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4 --class completeness --handoff "phase agent gave up"
    status_1="$status"
    output_1="$output"
    count="$(open_bug_count)"
    id="$(git bug bug --format json | jq -r '.[0].id')"
    labels="$(git bug bug show "$id" --format json | jq -r '.labels[]?')"
    teardown_repo

    [ "$status_1" -eq 0 ]
    [[ "$output_1" == FILED=* ]]
    [ "$count" -eq 1 ]
    [[ "$labels" == *"kind:bug"* ]]
    # completeness → high
    [[ "$labels" == *"priority:high"* ]]
}

@test "a duplicate stop-cause signature files no second bug (DEDUP)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4 --class completeness --handoff "first" >/dev/null
    # Same plan+phase+class → same signature → must DEDUP, not file again.
    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4 --class completeness --handoff "second"
    status_2="$status"
    output_2="$output"
    count="$(open_bug_count)"
    teardown_repo

    [ "$status_2" -eq 0 ]
    [[ "$output_2" == DEDUP=* ]]
    [ "$count" -eq 1 ]
}

@test "a different stop-cause class files a distinct second bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4 --class completeness --handoff "first" >/dev/null
    # Different class → different signature → a genuinely new stop-cause.
    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4 --class scope --handoff "second"
    status_2="$status"
    output_2="$output"
    count="$(open_bug_count)"
    teardown_repo

    [ "$status_2" -eq 0 ]
    [[ "$output_2" == FILED=* ]]
    [ "$count" -eq 2 ]
}

@test "triage requires --plan, --phase, and --class" {
    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4
    [ "$status" -eq 1 ]
}

# B10: the plan-implement workflow feeds the handoff on stdin rather than writing it to a temp
# file first, because a handoff is agent free text and an apostrophe in it would end the quoting
# of the emitted `bash -c '…'`.
@test "--handoff-stdin carries the handoff, apostrophes and all" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4 --class completeness \
        --handoff-stdin <<<"the agent didn't commit; it's still dirty"
    status_1="$status"
    output_1="$output"
    id="$(git bug bug --format json | jq -r '.[0].id')"
    body="$(git bug bug show "$id" --format json | jq -r '.comments[0].message')"
    teardown_repo

    [ "$status_1" -eq 0 ]
    [[ "$output_1" == FILED=* ]]
    [[ "$body" == *"it's still dirty"* ]]
}

@test "--handoff-stdin refuses to be combined with --handoff" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    run "$BREW_BASH" "$SCRIPT" --plan "$PLAN" --phase 4 --class completeness \
        --handoff x --handoff-stdin <<<"y"
    status_1="$status"
    teardown_repo
    [ "$status_1" -ne 0 ]
}
