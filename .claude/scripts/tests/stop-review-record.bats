#!/usr/bin/env bats
#
# Tests for stop-review-record.sh — the A5 eviction that took the stop-review-sweep workflow's
# git-bug mutations away from a prose recipe handed to an agent (B10).
#
# `git` and `harness` are stubbed: `harness exec --path lib/gitbug-store-lock.sh` resolves to a
# fixture lock helper whose `with_store_lock` just runs its argument, and `git bug …` records
# the command line it was given. The suite pins the two things the script owns: which git-bug
# commands each verdict issues, and that the printed object reports what actually happened.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)/stop-review-record.sh"
    STUB="$BATS_TEST_TMPDIR/bin"
    LOG="$BATS_TEST_TMPDIR/git.log"
    mkdir -p "$STUB"
    REAL_GIT="$(command -v git)"

    printf 'with_store_lock() { "$@"; }\n' >"$BATS_TEST_TMPDIR/lock.sh"

    cat >"$STUB/harness" <<STUBSH
#!/usr/bin/env bash
[[ "\$1" == exec && "\$2" == --path ]] && { echo "$BATS_TEST_TMPDIR/lock.sh"; exit 0; }
exit 1
STUBSH

    cat >"$STUB/git" <<STUBSH
#!/usr/bin/env bash
if [[ "\$1" == bug ]]; then
    printf '%s\n' "\$*" >>"$LOG"
    [[ -f "$BATS_TEST_TMPDIR/fail" ]] && exit 1
    exit 0
fi
exec "$REAL_GIT" "\$@"
STUBSH

    chmod +x "$STUB/harness" "$STUB/git"
    PATH="$STUB:$PATH"
}

@test "a passing gate comments the commit and closes the bug" {
    run "$BREW_BASH" "$SCRIPT" --bug abc --passed true --commit deadbee
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.action')" = "closed" ]
    [ "$(printf '%s' "$output" | yq '.bugId')" = "abc" ]
    grep -q 'bug bug comment add abc' "$LOG"
    grep -q 'deadbee' "$LOG"
    grep -q 'bug bug status close abc' "$LOG"
}

@test "a passing gate with no commit still closes, and says the sha was not captured" {
    run "$BREW_BASH" "$SCRIPT" --bug abc --passed true
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.action')" = "closed" ]
    grep -q 'sha not captured' "$LOG"
}

@test "a failing gate labels needs-review and never closes the bug" {
    run "$BREW_BASH" "$SCRIPT" --bug abc --passed false
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.action')" = "labelled" ]
    grep -q 'bug bug label new abc needs-review' "$LOG"
    run grep -q 'status close' "$LOG"
    [ "$status" -ne 0 ]
}

@test "a git-bug failure is reported as action=error, not as success" {
    : >"$BATS_TEST_TMPDIR/fail"
    run "$BREW_BASH" "$SCRIPT" --bug abc --passed true --commit deadbee
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.action')" = "error" ]
}

@test "--passed must be true or false" {
    run "$BREW_BASH" "$SCRIPT" --bug abc --passed yes
    [ "$status" -eq 1 ]
    printf '%s\n' "$output" "$stderr" | grep -q 'must be true or false'
}

@test "--bug is required" {
    run "$BREW_BASH" "$SCRIPT" --passed true
    [ "$status" -eq 1 ]
    printf '%s\n' "$output" "$stderr" | grep -q 'bug is required'
}
