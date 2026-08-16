#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/issue-compliance-eval.sh — the deterministic half of the
# `issue-compliance-check` workflow (HarnessRefactoring step A1, §7.5 contract).
#
# Every `state` value the contract names gets a test:
#   already-flagged · already-ok · compliant · non-compliant · error
# plus the boundary rules the eviction moved out of the two dialects: a bare `horizon:`
# with no value does not satisfy the horizon rule, `Owner:` must start a line, and the
# idempotency guards win over the verdict.
#
# Hermetic: no git-bug store and no git repo. A stub `git` on PATH answers
# `git bug bug show --field <f> <id>` from files in $BATS_TEST_TMPDIR, and
# GITBUG_STORE_LOCK points the store lock at a scratch file, so with_store_lock never
# touches the live repo's lock.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/issue-compliance-eval.sh"
    FIX="$BATS_TEST_TMPDIR/fixtures"
    mkdir -p "$FIX" "$BATS_TEST_TMPDIR/bin"
    export GITBUG_STORE_LOCK="$BATS_TEST_TMPDIR/store.lock"

    REAL_GIT="$(command -v git)"
    cat >"$BATS_TEST_TMPDIR/bin/git" <<SHIM
#!/usr/bin/env bash
# Stub: answer 'git bug bug show --field <field> <id>' from the fixture dir; delegate the rest.
if [[ "\$1" == bug && "\$2" == bug && "\$3" == show && "\$4" == --field ]]; then
    f="$FIX/\$6.\$5"
    [[ -f "\$f" ]] || exit 1
    cat "\$f"
    exit 0
fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$BATS_TEST_TMPDIR/bin/git"
    OLD_PATH="$PATH"
    PATH="$BATS_TEST_TMPDIR/bin:$OLD_PATH"
}

teardown() {
    PATH="$OLD_PATH"
}

# make_bug <id> <body> <labels>
make_bug() {
    printf '%s' "$2" >"$FIX/$1.body"
    printf '%s' "$3" >"$FIX/$1.labels"
}

# field <json-key> — read a key out of the script's stdout
field() {
    printf '%s' "$output" | jq -r ".$1"
}

# --- state: compliant ---

@test "compliant: Owner:, Resolution: and a horizon:<value> label" {
    make_bug abc1234 $'Title\nOwner: rvs\nResolution: fix the parser\n' 'kind:bug horizon:now P1'
    run "$BREW_BASH" "$SCRIPT" abc1234
    [ "$status" -eq 0 ]
    [ "$(field state)" = "compliant" ]
    [ "$(field bugId)" = "abc1234" ]
    [ "$(field hasOwner)" = "true" ]
    [ "$(field hasResolution)" = "true" ]
    [ "$(field hasHorizon)" = "true" ]
    [ "$(field missing)" = "" ]
    [ "$(field reason)" = "Owner:true Resolution:true horizon:true" ]
}

@test "compliant: comma-separated labels parse the same as space-separated" {
    make_bug abc1235 $'Owner: rvs\nResolution: fix\n' 'kind:bug,horizon:next'
    run "$BREW_BASH" "$SCRIPT" abc1235
    [ "$status" -eq 0 ]
    [ "$(field state)" = "compliant" ]
}

# --- state: non-compliant ---

@test "non-compliant: no Owner: line" {
    make_bug abc2001 $'Resolution: fix\n' 'horizon:now'
    run "$BREW_BASH" "$SCRIPT" abc2001
    [ "$status" -eq 0 ]
    [ "$(field state)" = "non-compliant" ]
    [ "$(field hasOwner)" = "false" ]
    [ "$(field missing)" = "Owner" ]
    [ "$(field reason)" = "missing: Owner" ]
}

@test "non-compliant: nothing present lists all three in contract order" {
    make_bug abc2002 $'just prose\n' 'kind:bug'
    run "$BREW_BASH" "$SCRIPT" abc2002
    [ "$status" -eq 0 ]
    [ "$(field state)" = "non-compliant" ]
    [ "$(field missing)" = "Owner, Resolution, horizon" ]
}

@test "non-compliant: a bare horizon: with no value does not satisfy the rule" {
    make_bug abc2003 $'Owner: rvs\nResolution: fix\n' 'kind:bug horizon:'
    run "$BREW_BASH" "$SCRIPT" abc2003
    [ "$status" -eq 0 ]
    [ "$(field state)" = "non-compliant" ]
    [ "$(field hasHorizon)" = "false" ]
    [ "$(field missing)" = "horizon" ]
}

@test "non-compliant: Owner: must start a line, not appear mid-line" {
    make_bug abc2004 $'see Owner: rvs inline\nResolution: fix\n' 'horizon:now'
    run "$BREW_BASH" "$SCRIPT" abc2004
    [ "$status" -eq 0 ]
    [ "$(field state)" = "non-compliant" ]
    [ "$(field hasOwner)" = "false" ]
}

# --- state: already-flagged ---

@test "already-flagged: needs-actionability short-circuits the verdict" {
    make_bug abc3001 $'just prose\n' 'kind:bug needs-actionability'
    run "$BREW_BASH" "$SCRIPT" abc3001
    [ "$status" -eq 0 ]
    [ "$(field state)" = "already-flagged" ]
    [ "$(field reason)" = "already carries needs-actionability" ]
}

@test "already-flagged: wins even when the bug is now compliant" {
    make_bug abc3002 $'Owner: rvs\nResolution: fix\n' 'horizon:now needs-actionability'
    run "$BREW_BASH" "$SCRIPT" abc3002
    [ "$status" -eq 0 ]
    [ "$(field state)" = "already-flagged" ]
    [ "$(field hasOwner)" = "true" ]
}

# --- state: already-ok ---

@test "already-ok: compliance-ok short-circuits the verdict" {
    make_bug abc4001 $'Owner: rvs\nResolution: fix\n' 'horizon:now compliance-ok'
    run "$BREW_BASH" "$SCRIPT" abc4001
    [ "$status" -eq 0 ]
    [ "$(field state)" = "already-ok" ]
    [ "$(field reason)" = "already carries compliance-ok" ]
}

# --- state: error ---

@test "error: an unreadable bug reports state=error and writes no verdict" {
    run "$BREW_BASH" "$SCRIPT" nosuchbug
    [ "$status" -eq 0 ]
    [ "$(field state)" = "error" ]
    [ "$(field reason)" = "could not read bug data" ]
    [ "$(field hasOwner)" = "false" ]
    [ "$(field hasResolution)" = "false" ]
    [ "$(field hasHorizon)" = "false" ]
}

# --- shape and usage ---

@test "output is exactly one JSON object carrying all seven contract keys" {
    make_bug abc5001 $'Owner: rvs\nResolution: fix\n' 'horizon:now'
    run "$BREW_BASH" "$SCRIPT" abc5001
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | wc -l | tr -d ' ')" = "0" ]
    keys="$(printf '%s' "$output" | jq -r 'keys_unsorted | join(",")')"
    [ "$keys" = "bugId,state,hasOwner,hasResolution,hasHorizon,missing,reason" ]
}

@test "no argument is a usage error (exit 2), not a JSON state" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 2 ]
    [[ "$output" == *"Usage: issue-compliance-eval.sh"* ]]
}

@test "an empty bugId is a usage error" {
    run "$BREW_BASH" "$SCRIPT" ""
    [ "$status" -eq 2 ]
}
