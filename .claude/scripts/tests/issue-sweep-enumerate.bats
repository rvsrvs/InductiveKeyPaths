#!/usr/bin/env bats
#
# Tests for issue-sweep-enumerate.sh — the A5 eviction that took the issue-fix-sweep workflow's
# awk/regex/sort pipeline away from an agent and a JavaScript comparator (B10).
#
# `harness` is stubbed so the suite is hermetic: no bug store, no repo state. What it pins is
# the four things the script owns — which bugs it selects, how it ranks them, what `--priority`
# narrows, and what "untagged" counts.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)/issue-sweep-enumerate.sh"
    STUB="$BATS_TEST_TMPDIR/bin"
    TSV="$BATS_TEST_TMPDIR/bugs.tsv"
    mkdir -p "$STUB"
    cat >"$STUB/harness" <<STUBSH
#!/usr/bin/env bash
[[ "\$1" == exec && "\$2" == plan-bug-enumerate.sh ]] && { cat "$TSV"; exit 0; }
exit 1
STUBSH
    chmod +x "$STUB/harness"
    PATH="$STUB:$PATH"
    : >"$TSV"
}

# bug <id> <labels-csv>
bug() { printf '%s\topen\t%s\ta title\n' "$1" "$2" >>"$TSV"; }

@test "sorts P0 first and P3 last regardless of enumeration order" {
    bug ccc 'kind:bug,priority:P3'
    bug aaa 'kind:bug,priority:P0'
    bug bbb 'kind:bug,priority:P1'
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '[.bugs[].priority] | join(",")')" = "P0,P1,P3" ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].id')" = "aaa" ]
}

@test "counts open bugs with no priority label as untagged and skips them" {
    bug aaa 'kind:bug,priority:P1'
    bug bbb 'kind:bug'
    bug ccc 'deferred,kind:bug'
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 1 ]
    [ "$(printf '%s' "$output" | yq '.totalOpen')" -eq 3 ]
    [ "$(printf '%s' "$output" | yq '.untaggedCount')" -eq 2 ]
}

@test "--priority narrows the selection without changing what untagged means" {
    bug aaa 'kind:bug,priority:P0'
    bug bbb 'kind:bug,priority:P2'
    bug ccc 'kind:bug'
    run "$BREW_BASH" "$SCRIPT" --priority P0
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 1 ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].id')" = "aaa" ]
    # bbb is tagged, merely filtered out — only ccc is untagged.
    [ "$(printf '%s' "$output" | yq '.untaggedCount')" -eq 1 ]
}

@test "--priority is case-insensitive" {
    bug aaa 'kind:bug,priority:P1'
    run "$BREW_BASH" "$SCRIPT" --priority p1
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 1 ]
}

@test "a label that merely contains priority:P text is not a priority label" {
    bug aaa 'kind:bug,needs-priority:P0-review'
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.untaggedCount')" -eq 1 ]
}

@test "an empty store is bugCount 0, not an error" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.totalOpen')" -eq 0 ]
}

@test "an unknown --priority value exits 1" {
    run "$BREW_BASH" "$SCRIPT" --priority P9
    [ "$status" -eq 1 ]
    printf '%s\n' "$output" "$stderr" | grep -q 'must be P0'
}
