#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/build-executable-index.sh — the Discovery-Optimization index
# generator (plan 2026-07-30-executable-discovery-optimization-index-and-surfacing, Phase 1).
#
# Each test builds a throwaway git repo (the generator resolves $REPO via
# `git rev-parse --show-toplevel`) with a synthetic .claude/scripts + .claude/workflows corpus,
# then asserts: header harvesting, the headerless hard-fail (all offenders listed), approved-first
# ordering, the whenToUse→description fallback, byte-stable output, and --check drift detection.
# A final case drives the route-verify contract for the pure decision functions.

setup() {
    REPO_ROOT="$(git rev-parse --show-toplevel)"
    GEN="$REPO_ROOT/.claude/scripts/build-executable-index.sh"
    CONTRACT="$REPO_ROOT/.claude/scripts/tests/fixtures/build-executable-index.contract"
    ASSERT_ROUTE="$REPO_ROOT/.claude/skills/route-verify/scripts/assert-route.sh"

    FIXTURE="$(mktemp -d)"
    git -C "$FIXTURE" init -q
    git -C "$FIXTURE" config user.email test@example.com
    git -C "$FIXTURE" config user.name test
    mkdir -p "$FIXTURE/.claude/scripts/lib" "$FIXTURE/.claude/workflows"
    cp "$GEN" "$FIXTURE/.claude/scripts/build-executable-index.sh"
    cp "$REPO_ROOT/.claude/scripts/lib/build-executable-index-lib.sh" \
        "$FIXTURE/.claude/scripts/lib/build-executable-index-lib.sh"
    printf '{ "permissions": { "allow": [] } }\n' >"$FIXTURE/.claude/settings.json"
    ORIG_PWD="$PWD"
    cd "$FIXTURE"
}

teardown() {
    cd "$ORIG_PWD"
    rm -rf "$FIXTURE"
}

# Write a headered shared script.  $1=name $2=when $3=approved
headered_script() {
    {
        printf '#!/opt/homebrew/bin/bash\n'
        printf '# when: %s\n' "$2"
        printf '# usage: %s\n' "$1"
        printf '# approved: %s\n' "$3"
        printf 'echo hi\n'
    } >".claude/scripts/$1"
}

# ---------------------------------------------------------------------------

@test "headerless shared script → fail, listing every offender" {
    # The copied generator carries a header; add two headerless offenders.
    printf '#!/opt/homebrew/bin/bash\necho a\n' >.claude/scripts/aaa.sh
    printf '#!/opt/homebrew/bin/bash\necho b\n' >.claude/scripts/bbb.sh

    run "$BREW_BASH" .claude/scripts/build-executable-index.sh
    [ "$status" -ne 0 ]
    [[ "$output" == *".claude/scripts/aaa.sh"* ]]
    [[ "$output" == *".claude/scripts/bbb.sh"* ]]
    # No INDEX.md should be written on failure.
    [ ! -f .claude/scripts/INDEX.md ]
}

@test "generates INDEX.md with kind/when/path/approved columns" {
    headered_script "one.sh" "when you need one" "yes"

    run "$BREW_BASH" .claude/scripts/build-executable-index.sh
    [ "$status" -eq 0 ]
    [ -f .claude/scripts/INDEX.md ]
    run cat .claude/scripts/INDEX.md
    [[ "$output" == *"| kind | when | path | approved |"* ]]
    [[ "$output" == *"| script | when you need one | \`.claude/scripts/one.sh\` | yes |"* ]]
}

@test "approved-first, then path ordering" {
    headered_script "zulu.sh" "zulu when" "yes"     # approved, late path
    headered_script "alpha.sh" "alpha when" "no"    # not approved, early path

    "$BREW_BASH" .claude/scripts/build-executable-index.sh
    # An approved script (zulu) must appear before a non-approved one (alpha) despite path order.
    zulu_line=$(grep -n 'zulu.sh' .claude/scripts/INDEX.md | cut -d: -f1)
    alpha_line=$(grep -n 'alpha.sh' .claude/scripts/INDEX.md | cut -d: -f1)
    [ "$zulu_line" -lt "$alpha_line" ]
}

@test "workflow WHEN summary uses whenToUse when set, else description" {
    headered_script "s.sh" "s when" "yes"
    {
        printf 'export const meta = {\n'
        printf "  name: 'wt-flow',\n"
        printf "  description: 'the description',\n"
        printf "  whenToUse: 'the whenToUse text',\n"
        printf '}\n'
    } >.claude/workflows/wt-flow.js
    {
        printf 'export const meta = {\n'
        printf "  name: 'desc-flow',\n"
        printf "  description: 'only a description',\n"
        printf '}\n'
    } >.claude/workflows/desc-flow.js

    "$BREW_BASH" .claude/scripts/build-executable-index.sh
    run cat .claude/scripts/INDEX.md
    [[ "$output" == *"the whenToUse text"* ]]
    [[ "$output" != *"the description"* ]]   # whenToUse wins for wt-flow
    [[ "$output" == *"only a description"* ]] # description fallback for desc-flow
}

@test "workflow approved only when Workflow(name) is in the allow-list" {
    headered_script "s.sh" "s when" "yes"
    printf '{ "permissions": { "allow": [ "Workflow(ok-flow)" ] } }\n' >.claude/settings.json
    {
        printf 'export const meta = {\n'
        printf "  name: 'ok-flow',\n"
        printf "  description: 'approved flow',\n"
        printf '}\n'
    } >.claude/workflows/ok-flow.js
    {
        printf 'export const meta = {\n'
        printf "  name: 'no-flow',\n"
        printf "  description: 'unapproved flow',\n"
        printf '}\n'
    } >.claude/workflows/no-flow.js

    "$BREW_BASH" .claude/scripts/build-executable-index.sh
    run grep -F 'ok-flow.js' .claude/scripts/INDEX.md
    [[ "$output" == *"| yes |"* ]]
    run grep -F 'no-flow.js' .claude/scripts/INDEX.md
    [[ "$output" == *"| no |"* ]]
}

@test "byte-stable output across two runs on the same corpus" {
    headered_script "b.sh" "b when" "yes"
    headered_script "a.sh" "a when" "no"
    printf '{ "permissions": { "allow": [ "Workflow(f)" ] } }\n' >.claude/settings.json
    {
        printf 'export const meta = {\n'
        printf "  name: 'f',\n"
        printf "  description: 'flow f',\n"
        printf '}\n'
    } >.claude/workflows/f.js

    "$BREW_BASH" .claude/scripts/build-executable-index.sh
    first="$(cat .claude/scripts/INDEX.md)"
    "$BREW_BASH" .claude/scripts/build-executable-index.sh
    second="$(cat .claude/scripts/INDEX.md)"
    [ "$first" = "$second" ]
}

@test "--check passes on an up-to-date INDEX.md" {
    headered_script "one.sh" "one when" "yes"
    "$BREW_BASH" .claude/scripts/build-executable-index.sh

    run "$BREW_BASH" .claude/scripts/build-executable-index.sh --check
    [ "$status" -eq 0 ]
    [[ "$output" == *"up to date"* ]]
}

@test "--check fails on drift" {
    headered_script "one.sh" "one when" "yes"
    "$BREW_BASH" .claude/scripts/build-executable-index.sh
    printf 'stray line\n' >>.claude/scripts/INDEX.md

    run "$BREW_BASH" .claude/scripts/build-executable-index.sh --check
    [ "$status" -ne 0 ]
    [[ "$output" == *"out of date"* ]]
}

@test "multi-line # when: continuation is captured and collapsed" {
    {
        printf '#!/opt/homebrew/bin/bash\n'
        printf '# when: first line\n'
        printf '#   second line\n'
        printf '# usage: m.sh\n'
        printf '# approved: yes\n'
        printf 'echo hi\n'
    } >.claude/scripts/m.sh

    "$BREW_BASH" .claude/scripts/build-executable-index.sh
    run cat .claude/scripts/INDEX.md
    [[ "$output" == *"first line second line"* ]]
}

@test "unknown argument → exit 2" {
    headered_script "one.sh" "one when" "yes"
    run "$BREW_BASH" .claude/scripts/build-executable-index.sh --bogus
    [ "$status" -eq 2 ]
}

@test "route-verify contracts for the decision functions all pass" {
    run "$BREW_BASH" "$ASSERT_ROUTE" "$GEN" "$CONTRACT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"9/9 passed"* ]]
}

# Corpus invariant (Phase 2, D4): the generator must exit zero on the REAL repo corpus — i.e. no
# shared .claude/scripts/*.sh is headerless. Runs from the real repo root (not the throwaway
# FIXTURE), and uses --check so it neither rewrites the committed INDEX.md nor leaves the tree
# dirty; --check additionally proves the committed INDEX.md is up to date. A future headerless
# addition (or a stale INDEX) fails this case.
@test "no shared script is headerless — generator passes --check on the real corpus" {
    cd "$REPO_ROOT"
    run "$BREW_BASH" "$GEN" --check
    [ "$status" -eq 0 ]
    [[ "$output" == *"up to date"* ]]
}
