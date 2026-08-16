#!/usr/bin/env bats
#
# Tests for the three issue-triage evictions (B10, A5): the enumerate/parse/filter front half,
# the per-bug label writes, and the report assembly.
#
# `harness` is stubbed throughout, so no bug store is touched. What the suite pins is the
# arithmetic the workflow used to spend agent calls on — a TSV parse, two label regexes, a
# prefix-matching id lookup, an exit-status read per bug, two sorts, a fold and a pipe escape.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPTS="$(cd "$BATS_TEST_DIRNAME/../scripts" && pwd)"
    ENUMERATE="$SCRIPTS/issue-triage-enumerate.sh"
    WRITE="$SCRIPTS/issue-triage-write.sh"
    REPORT="$SCRIPTS/issue-triage-report.sh"
    STUB="$BATS_TEST_TMPDIR/bin"
    TSV="$BATS_TEST_TMPDIR/bugs.tsv"
    CACHE="$BATS_TEST_TMPDIR/cache"
    CALLS="$BATS_TEST_TMPDIR/calls.log"
    FAIL_ON="$BATS_TEST_TMPDIR/fail-on"
    mkdir -p "$STUB" "$CACHE"
    cat >"$STUB/harness" <<STUBSH
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$CALLS"
case "\$2" in
    plan-bug-enumerate.sh) cat "$TSV"; exit 0 ;;
    triage-cache-read.sh)  cat "$CACHE/\$3" 2>/dev/null; exit 0 ;;
    plan-bug-set-priority.sh|triage-cache-write.sh)
        [[ -f "$FAIL_ON" ]] && grep -qx "\$3" "$FAIL_ON" && exit 1
        exit 0 ;;
esac
exit 1
STUBSH
    chmod +x "$STUB/harness"
    PATH="$STUB:$PATH"
    : >"$TSV"
    : >"$CALLS"
}

# bug <id> <labels-csv> [title]
bug() { printf '%s\topen\t%s\t%s\n' "$1" "$2" "${3:-a title}" >>"$TSV"; }

# ─── issue-triage-enumerate.sh ───────────────────────────────────────────────

@test "enumerate selects only untagged bugs by default" {
    bug aaaaaaaaaa 'kind:bug'
    bug bbbbbbbbbb 'kind:bug,priority:P1'
    run "$BREW_BASH" "$ENUMERATE"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.mode')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.totalCount')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.selectedCount')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.alreadyLabeled')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].id')" = "aaaaaaaaaa" ]
}

@test "enumerate --all re-selects every open bug" {
    bug aaaaaaaaaa 'kind:bug'
    bug bbbbbbbbbb 'kind:bug,priority:P1'
    run "$BREW_BASH" "$ENUMERATE" --all
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.selectedCount')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.alreadyLabeled')" = "1" ]
}

@test "enumerate treats a cached decision as already triaged" {
    bug aaaaaaaaaa 'kind:bug'
    printf 'P2\n' >"$CACHE/aaaaaaaaaa"
    run "$BREW_BASH" "$ENUMERATE"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.selectedCount')" = "0" ]
    [ "$(printf '%s' "$output" | yq '.alreadyLabeled')" = "1" ]
}

@test "enumerate carries each bug's current priority and short id" {
    bug abcdefghij 'kind:bug,priority:P0' 'the title'
    run "$BREW_BASH" "$ENUMERATE" --all
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].priority')" = "P0" ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].shortId')" = "abcdefg" ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].title')" = "the title" ]
}

@test "enumerate --ids-stdin is mode 2 and matches a seven-character prefix" {
    bug abcdefghij 'kind:bug,priority:P3'
    bug zzzzzzzzzz 'kind:bug'
    run "$BREW_BASH" "$ENUMERATE" --ids-stdin <<<'["abcdefg"]'
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.mode')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.selectedCount')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.bugs[0].id')" = "abcdefghij" ]
}

@test "enumerate mode 2 selects a pre-labeled bug — re-triage is the whole point" {
    bug abcdefghij 'kind:bug,priority:P3'
    run "$BREW_BASH" "$ENUMERATE" --ids-stdin <<<'["abcdefghij"]'
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.selectedCount')" = "1" ]
}

@test "enumerate mode 2 reports ids the store does not hold" {
    bug abcdefghij 'kind:bug'
    run "$BREW_BASH" "$ENUMERATE" --ids-stdin <<<'["abcdefghij","nosuch1"]'
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.notFoundCount')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.notFound[0]')" = "nosuch1" ]
}

@test "enumerate with an empty store returns zero counts, not an error" {
    run "$BREW_BASH" "$ENUMERATE"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.totalCount')" = "0" ]
    [ "$(printf '%s' "$output" | yq '.mode')" = "1" ]
}

@test "enumerate rejects an unknown argument" {
    run "$BREW_BASH" "$ENUMERATE" --nope
    [ "$status" -eq 1 ]
}

# ─── issue-triage-write.sh ───────────────────────────────────────────────────

@test "write sets a priority and a cache entry for every classified bug" {
    run "$BREW_BASH" "$WRITE" <<'JSON'
[{"component":"Core","classified":[{"id":"aaa","title":"t","priority":"P0","notes":""},
                                   {"id":"bbb","title":"u","priority":"P2","notes":""}]}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.writeCount')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.writeErrors')" = "0" ]
    grep -q 'plan-bug-set-priority.sh aaa P0' "$CALLS"
    grep -q 'triage-cache-write.sh bbb P2 u' "$CALLS"
}

@test "write records a failed bug and keeps going" {
    printf 'bbb\n' >"$FAIL_ON"
    run "$BREW_BASH" "$WRITE" <<'JSON'
[{"component":"Core","classified":[{"id":"aaa","priority":"P0"},
                                   {"id":"bbb","priority":"P2"},
                                   {"id":"ccc","priority":"P3"}]}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.writeCount')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.writeErrors')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.errors[0].id')" = "bbb" ]
    [ "$(printf '%s' "$output" | yq '.errors[0].step')" = "set-priority" ]
}

@test "write accepts an already-flat classified array" {
    run "$BREW_BASH" "$WRITE" <<'JSON'
[{"id":"aaa","priority":"P1","title":"t"}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.writeCount')" = "1" ]
}

@test "write --no-cache writes the label only" {
    run "$BREW_BASH" "$WRITE" --no-cache <<'JSON'
[{"id":"aaa","priority":"P1","title":"t"}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.writeCount')" = "1" ]
    ! grep -q 'triage-cache-write' "$CALLS"
}

@test "write survives an empty payload and rejects an unknown argument" {
    run "$BREW_BASH" "$WRITE" <<<''
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.writeCount')" = "0" ]
    run "$BREW_BASH" "$WRITE" --nope <<<'[]'
    [ "$status" -eq 1 ]
}

# ─── issue-triage-report.sh ──────────────────────────────────────────────────

@test "report puts the P0 group first and sorts within a group" {
    run "$BREW_BASH" "$REPORT" --mode 1 --total 3 --newly 3 --date 2026-08-16 <<'JSON'
{"classified":[{"component":"Docs","classified":[{"id":"ccccccc33","title":"t3","priority":"P3","notes":""}]},
               {"component":"Core","classified":[{"id":"aaaaaaaa1","title":"t1","priority":"P2","notes":""},
                                                 {"id":"bbbbbbbb2","title":"t2","priority":"P0","notes":""}]}],
 "bugs":[]}
JSON
    [ "$status" -eq 0 ]
    report="$(printf '%s' "$output" | yq '.report')"
    [ "$(printf '%s' "$report" | grep -n '### ' | head -1 | cut -d: -f2-)" = "### Core" ]
    [ "$(printf '%s' "$report" | grep -c '^| bbbbbbb .* P0 ')" = "1" ]
    # Within Core, P0 precedes P2.
    [ "$(printf '%s' "$report" | grep -n '^| bbbbbbb' | cut -d: -f1)" -lt \
      "$(printf '%s' "$report" | grep -n '^| aaaaaaa' | cut -d: -f1)" ]
}

@test "report escapes a pipe in a title so the table still renders" {
    run "$BREW_BASH" "$REPORT" --mode 1 --total 1 --newly 1 <<'JSON'
{"classified":[{"component":"Core","classified":[{"id":"aaaaaaaa1","title":"a | b","priority":"P1","notes":"c | d"}]}],"bugs":[]}
JSON
    [ "$status" -eq 0 ]
    printf '%s' "$output" | yq '.report' | grep -q 'a \\| b'
    printf '%s' "$output" | yq '.report' | grep -q 'c \\| d'
}

@test "report counts each priority and keeps the Total open anchor" {
    run "$BREW_BASH" "$REPORT" --mode 1 --total 9 --newly 2 <<'JSON'
{"classified":[{"component":"Core","classified":[{"id":"a1","priority":"P0"},{"id":"a2","priority":"P0"},
                                                 {"id":"a3","priority":"P3"}]}],"bugs":[]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.P0')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.P3')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.classifiedCount')" = "3" ]
    printf '%s' "$output" | yq '.report' | grep -q '\*\*Total open:\*\* 9'
}

@test "report mode 2 shows old and new priority and names what was not found" {
    run "$BREW_BASH" "$REPORT" --mode 2 --total 5 --write-count 1 --write-errors 0 <<'JSON'
{"classified":[{"component":"Targeted","classified":[{"id":"aaaaaaaa1","title":"t1","priority":"P1","notes":""}]}],
 "bugs":[{"id":"aaaaaaaa1","priority":"P3"}],
 "notFound":["zzz1111"]}
JSON
    [ "$status" -eq 0 ]
    report="$(printf '%s' "$output" | yq '.report')"
    printf '%s' "$report" | grep -q 'Bug Re-Triage (Mode 2)'
    printf '%s' "$report" | grep -qE '^\| aaaaaaa \| t1 \| P3 \| P1 \|'
    printf '%s' "$report" | grep -q 'zzz1111'
}

@test "report mode 2 shows an em dash when the bug had no prior priority" {
    run "$BREW_BASH" "$REPORT" --mode 2 --total 1 <<'JSON'
{"classified":[{"component":"Targeted","classified":[{"id":"aaaaaaaa1","title":"t1","priority":"P1","notes":""}]}],
 "bugs":[{"id":"aaaaaaaa1","priority":""}]}
JSON
    [ "$status" -eq 0 ]
    printf '%s' "$output" | yq '.report' | grep -qE '\| — \| P1 \|'
}

@test "report dates itself when no --date is given" {
    run "$BREW_BASH" "$REPORT" --mode 1 --total 0 <<<'{"classified":[],"bugs":[]}'
    [ "$status" -eq 0 ]
    printf '%s' "$output" | yq '.report' | grep -qE '## Bug Triage — [0-9]{4}-[0-9]{2}-[0-9]{2}'
}

@test "report rejects a bad mode and an unknown argument" {
    run "$BREW_BASH" "$REPORT" --mode 3 --total 0 <<<'{}'
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$REPORT" --nope <<<'{}'
    [ "$status" -eq 1 ]
}
