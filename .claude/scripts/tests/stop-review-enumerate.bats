#!/usr/bin/env bats
#
# Tests for stop-review-enumerate.sh — the A5 eviction that took the stop-review-sweep
# workflow's TSV filtering and stop-cause parsing away from an agent (B10).
#
# Both collaborators are stubbed on PATH: `harness` (which the script calls to reach
# plan-bug-enumerate.sh) and `git` (whose `bug bug show` it reads). That keeps the suite
# hermetic — no git-bug store, no repo state — and pins exactly the two things the script owns:
# which rows it selects, and what it parses out of each body.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)/stop-review-enumerate.sh"
    STUB="$BATS_TEST_TMPDIR/bin"
    BODIES="$BATS_TEST_TMPDIR/bodies"
    mkdir -p "$STUB" "$BODIES"
    REAL_GIT="$(command -v git)"

    # `harness exec plan-bug-enumerate.sh …` → the fixture TSV; `--path …` unused here.
    cat >"$STUB/harness" <<STUBSH
#!/usr/bin/env bash
if [[ "\$1" == exec && "\$2" == plan-bug-enumerate.sh ]]; then
    cat "$BATS_TEST_TMPDIR/enumerate.tsv"
    exit 0
fi
exit 1
STUBSH

    # \`git -C <repo> bug bug show <id>\` → bodies/<id>; every other git call is the real one,
    # so \`rev-parse --show-toplevel\` still works.
    cat >"$STUB/git" <<STUBSH
#!/usr/bin/env bash
args=("\$@")
for ((i = 0; i < \${#args[@]}; i++)); do
    if [[ "\${args[i]}" == bug && "\${args[i + 1]:-}" == bug && "\${args[i + 2]:-}" == show ]]; then
        f="$BODIES/\${args[i + 3]:-}"
        [[ -f "\$f" ]] || exit 1
        cat "\$f"
        exit 0
    fi
done
exec "$REAL_GIT" "\$@"
STUBSH

    chmod +x "$STUB/harness" "$STUB/git"
    PATH="$STUB:$PATH"
    : >"$BATS_TEST_TMPDIR/enumerate.tsv"
}

# body <id> <title> [<stop-cause line>]
body() {
    {
        printf '%s\n' "$2"
        if [[ $# -ge 3 ]]; then printf '%s\n' "$3"; fi
    } >"$BODIES/$1"
}

row() { printf '%s\topen\tkind:bug\t%s\n' "$1" "$2" >>"$BATS_TEST_TMPDIR/enumerate.tsv"; }

@test "selects only titles carrying both STOP and (completeness)" {
    row aaa 'STOP at phase 3 (completeness)'
    row bbb 'STOP at phase 4 (scope)'
    row ccc 'a plain bug'
    body aaa 'STOP at phase 3 (completeness)' 'stop-cause: plan=2026-08-01-x phase=3 class=completeness'
    body bbb 'STOP at phase 4 (scope)' 'stop-cause: plan=2026-08-01-x phase=4 class=scope'
    body ccc 'a plain bug'
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 1 ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].id')" = "aaa" ]
}

@test "parses planLabel and phaseId out of the stop-cause line" {
    row aaa 'STOP (completeness)'
    body aaa 'STOP (completeness)' 'stop-cause: plan=2026-08-01-a-plan phase=12.3 class=completeness code=7'
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].planLabel')" = "2026-08-01-a-plan" ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].phaseId')" = "12.3" ]
}

@test "a body with no completeness stop-cause is skipped, not guessed at" {
    row aaa 'STOP (completeness)'
    body aaa 'STOP (completeness)'
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.skipped[0]')" = "aaa" ]
}

@test "explicit bug ids bypass the sweep and are resolved directly" {
    row zzz 'STOP (completeness)'
    body ddd 'STOP somewhere (completeness)' 'stop-cause: plan=p phase=1 class=completeness'
    run "$BREW_BASH" "$SCRIPT" ddd
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 1 ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].id')" = "ddd" ]
}

@test "no matching bug is bugCount 0, not an error" {
    row bbb 'STOP at phase 4 (scope)'
    body bbb 'STOP at phase 4 (scope)'
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugCount')" -eq 0 ]
}
