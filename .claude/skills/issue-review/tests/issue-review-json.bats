#!/usr/bin/env bats
#
# Tests for issue-review.sh's two B10 additions: `--json`, which prints the bug record as data
# rather than as prose an agent has to parse back into fields, and `--comment-stdin`, which is
# how a comment written by an agent reaches the store without passing through a shell word.
#
# `git` and `harness` are both stubbed, so no store is touched. `git bug bug show --format json`
# is answered from a fixture; everything the script does to that fixture is what is under test.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPT="$(cd "$BATS_TEST_DIRNAME/../scripts" && pwd)/issue-review.sh"
    STUB="$BATS_TEST_TMPDIR/bin"
    RECORD="$BATS_TEST_TMPDIR/record.json"
    CALLS="$BATS_TEST_TMPDIR/calls.log"
    mkdir -p "$STUB"

    # The lock library the script sources: a no-op that runs its argv, so the suite exercises the
    # script's own logic and not git-bug's locking.
    cat >"$BATS_TEST_TMPDIR/lock.sh" <<'LOCKSH'
with_store_lock() { "$@"; }
with_gitbug_lock() { "$@"; }
LOCKSH

    cat >"$STUB/harness" <<STUBSH
#!/usr/bin/env bash
[[ "\$1" == exec && "\$2" == --path ]] && { printf '%s\n' "$BATS_TEST_TMPDIR/lock.sh"; exit 0; }
exit 1
STUBSH
    chmod +x "$STUB/harness"

    cat >"$STUB/git" <<STUBSH
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$CALLS"
if [[ "\$*" == *"show --format json"* ]]; then cat "$RECORD"; exit 0; fi
if [[ "\$*" == *"comment new"* ]]; then printf '%s\n' "\$*" >>"$BATS_TEST_TMPDIR/comment.log"; exit 0; fi
exit 0
STUBSH
    chmod +x "$STUB/git"
    PATH="$STUB:$PATH"

    cat >"$RECORD" <<'JSON'
{
  "id": "abc123def",
  "human_id": "abc123d",
  "status": "open",
  "labels": ["kind:bug", "priority:P1"],
  "title": "A title",
  "comments": [
    {"message": "the description"},
    {"message": "first comment"},
    {"message": "second comment"}
  ]
}
JSON
    : >"$CALLS"
}

@test "--json names comment zero the body and the rest comments" {
    run "$BREW_BASH" "$SCRIPT" --id abc123d --json
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.body')" = "the description" ]
    [ "$(printf '%s' "$output" | yq '.comments | length')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.comments[0]')" = "first comment" ]
}

@test "--json carries id, title, status and every label" {
    run "$BREW_BASH" "$SCRIPT" --id abc123d --json
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.id')" = "abc123def" ]
    [ "$(printf '%s' "$output" | yq '.title')" = "A title" ]
    [ "$(printf '%s' "$output" | yq '.status')" = "open" ]
    [ "$(printf '%s' "$output" | yq '.labels | join(",")')" = "kind:bug,priority:P1" ]
}

@test "--json produces all six fields for a bug with no comments at all" {
    cat >"$RECORD" <<'JSON'
{"id": "x", "status": "open", "title": "T"}
JSON
    run "$BREW_BASH" "$SCRIPT" --id x --json
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.body')" = "" ]
    [ "$(printf '%s' "$output" | yq '.comments | length')" = "0" ]
    [ "$(printf '%s' "$output" | yq '.labels | length')" = "0" ]
}

@test "--json is a show mode and refuses to be combined with a mutation" {
    run "$BREW_BASH" "$SCRIPT" --id abc123d --json --close
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" --id abc123d --json --comment hello
    [ "$status" -eq 1 ]
}

@test "--comment-stdin passes the text through untouched, apostrophes included" {
    run "$BREW_BASH" "$SCRIPT" --id abc123d --comment-stdin <<<"Stale — it's gone now"
    [ "$status" -eq 0 ]
    grep -q "it's gone now" "$BATS_TEST_TMPDIR/comment.log"
}

@test "--comment-stdin refuses an empty comment and the other spelling" {
    run "$BREW_BASH" "$SCRIPT" --id abc123d --comment-stdin <<<'   '
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" --id abc123d --comment x --comment-stdin <<<'y'
    [ "$status" -eq 1 ]
}

@test "the show path without --json is unchanged" {
    run "$BREW_BASH" "$SCRIPT" --id abc123d
    [ "$status" -eq 0 ]
    grep -q 'bug bug show abc123d' "$CALLS"
    ! grep -q 'format json' "$CALLS"
}
