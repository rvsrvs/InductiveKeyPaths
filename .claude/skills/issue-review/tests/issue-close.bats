#!/usr/bin/env bats
#
# Tests for issue-close.sh — the A5 eviction that took comment→close→verify→retry away from four
# agent calls in issue-fix.js (B10).
#
# `harness` is stubbed, so the suite is hermetic: no bug store, no git-bug, no repo state. The
# stub records every call it receives and answers `plan-bug-enumerate.sh --status closed` from a
# file the test controls — which is how "the close did not take effect, retry once" is exercised
# without a store that can fail on demand.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPT="$(cd "$BATS_TEST_DIRNAME/../scripts" && pwd)/issue-close.sh"
    STUB="$BATS_TEST_TMPDIR/bin"
    CALLS="$BATS_TEST_TMPDIR/calls.log"
    CLOSED="$BATS_TEST_TMPDIR/closed.tsv"
    # Each --close attempt appends a line here; the enumerate stub reports the bug closed only
    # once the file says so, so a test decides on which attempt the close "takes".
    CLOSE_AFTER="$BATS_TEST_TMPDIR/close-after"
    mkdir -p "$STUB"
    cat >"$STUB/harness" <<STUBSH
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$CALLS"
if [[ "\$2" == plan-bug-enumerate.sh ]]; then
    cat "$CLOSED"
    exit 0
fi
if [[ "\$2" == issue-review.sh ]]; then
    # A --comment-stdin call must be handed its text on stdin; drain it so the writer does not
    # see EPIPE, and record what arrived.
    for arg in "\$@"; do
        [[ "\$arg" == --comment-stdin ]] && cat >>"$BATS_TEST_TMPDIR/comment.txt"
    done
    if [[ " \$* " == *" --close "* ]]; then
        attempts=\$(( \$(cat "$BATS_TEST_TMPDIR/attempts" 2>/dev/null || echo 0) + 1 ))
        printf '%s' "\$attempts" >"$BATS_TEST_TMPDIR/attempts"
        [[ -f "$CLOSE_AFTER" ]] && [[ "\$attempts" -ge "\$(cat "$CLOSE_AFTER")" ]] &&
            printf 'abc123\tclosed\tkind:bug\ta title\n' >"$CLOSED"
    fi
    exit 0
fi
exit 1
STUBSH
    chmod +x "$STUB/harness"
    PATH="$STUB:$PATH"
    : >"$CALLS"
    : >"$CLOSED"
}

@test "closes on the first attempt and reports the verified state" {
    echo 1 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.closed')" = "true" ]
    [ "$(printf '%s' "$output" | yq '.attempts')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.commented')" = "false" ]
}

@test "retries exactly once when the first close does not take effect" {
    echo 2 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.closed')" = "true" ]
    [ "$(printf '%s' "$output" | yq '.attempts')" = "2" ]
}

@test "gives up after the retry and says so rather than exiting non-zero" {
    echo 99 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.closed')" = "false" ]
    [ "$(printf '%s' "$output" | yq '.attempts')" = "2" ]
}

@test "--no-retry makes exactly one attempt" {
    echo 99 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123 --no-retry
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.attempts')" = "1" ]
}

@test "adds the comment before closing, so a failed close still leaves the rationale" {
    echo 99 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123 --comment "Stale — it's gone"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.commented')" = "true" ]
    [ "$(head -1 "$CALLS")" = "exec issue-review.sh --id abc123 --comment-stdin" ]
}

@test "takes the comment on stdin, apostrophes and all" {
    echo 1 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123 --comment-stdin <<<"Not applicable — it's by design"
    [ "$status" -eq 0 ]
    grep -q "it's by design" "$BATS_TEST_TMPDIR/comment.txt"
}

@test "an all-whitespace comment is no comment at all" {
    echo 1 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123 --comment "   "
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.commented')" = "false" ]
}

@test "refuses a missing --id, an unknown argument, and both comment spellings at once" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" --id abc123 --nope
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" --id abc123 --comment x --comment-stdin <<<'y'
    [ "$status" -eq 1 ]
}

@test "verifies through the refs path and never through git bug ls" {
    echo 1 >"$CLOSE_AFTER"
    run "$BREW_BASH" "$SCRIPT" --id abc123
    grep -q 'plan-bug-enumerate.sh --kind bug --status closed' "$CALLS"
    ! grep -q 'bug ls' "$CALLS"
}
