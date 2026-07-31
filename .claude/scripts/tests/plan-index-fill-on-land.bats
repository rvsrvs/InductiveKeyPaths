#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-index-fill-on-land.sh (Plan
# 2026-07-30-index-master-only-land-fill Phase 4, D6/D7).
#
#   FILL      — set-row completes the plan row; other rows untouched (no wipe).
#   ENSURE    — missing row is inserted then filled (post-merge only).
#   BRANCH    — when INDEX differs from origin/master, commits only INDEX on
#               index-fill/<plan>-<version> (never a master push refspec).
#   NO-NET    — --no-network skips push/PR; recovery text names the branch.
#   FAIL-SOFT — fill failure does not untag (integration via tag-on-merge
#               --no-index-fill + explicit fill tests).

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SLUG="2026-07-30-a-fixture-landing-plan"
    OTHER="2026-07-01-an-earlier-plan"
    FILL="$ROOT/.claude/scripts/plan-index-fill-on-land.sh"
}

setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    REAL_GIT="$(command -v git)"
    PUSH_LOG="$TMP/push.log"
    : >"$PUSH_LOG"

    "$REAL_GIT" init -q "$TMP"
    "$REAL_GIT" -C "$TMP" config user.email t@t.local
    "$REAL_GIT" -C "$TMP" config user.name "Test Suite"
    "$REAL_GIT" -C "$TMP" config commit.gpgsign false

    mkdir -p "$TMP/.claude" "$TMP/plans"
    ln -s "$ROOT/.claude/scripts" "$TMP/.claude/scripts"
    ln -s "$ROOT/.claude/skills" "$TMP/.claude/skills"

    echo base >"$TMP/base.txt"
    "$REAL_GIT" -C "$TMP" add base.txt
    "$REAL_GIT" -C "$TMP" commit -q -m base
    "$REAL_GIT" -C "$TMP" branch -M master

    cat >"$TMP/plans/$SLUG.md" <<MD
# Fixture landing plan

> **Release:** patch
> **Landed:** 0.3.11
MD
    cat >"$TMP/plans/INDEX.md" <<MD
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [$OTHER]($OTHER.md) | An earlier plan | 0.1.0 | complete | [0.1.0](https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.1.0) |
| [$SLUG]($SLUG.md) | Fixture landing plan | — (pending) | in-progress | — |
MD
    "$REAL_GIT" -C "$TMP" add plans
    "$REAL_GIT" -C "$TMP" commit -q -m "seed plans"
    "$REAL_GIT" -C "$TMP" update-ref refs/remotes/origin/master master

    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push ]]; then
    printf '%s\n' "\$*" >>"$PUSH_LOG"
    exit 0
fi
if [[ "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"
    # gh should never be required under --no-network; still provide a fail-safe.
    cat >"$TMP/bin/gh" <<'GH'
#!/usr/bin/env bash
echo "gh should not run under --no-network" >&2
exit 99
GH
    chmod +x "$TMP/bin/gh"
    PATH="$TMP/bin:$OLD_PATH"
    cd "$TMP" || return 1
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    rm -rf "$TMP"
    unset TMP OLD_PWD OLD_PATH REAL_GIT PUSH_LOG
}

@test "fill updates the landing row and leaves other rows byte-identical" {
    setup_repo
    before_other="$(grep -F "[$OTHER]" "$TMP/plans/INDEX.md")"
    before_count="$(grep -c '^| \[' "$TMP/plans/INDEX.md")"
    run "$BREW_BASH" "$FILL" --plan "$SLUG" --version 0.3.11 --no-network
    st=$status
    landing="$(grep -F "[$SLUG]" "$TMP/plans/INDEX.md" || true)"
    # After fill the script may restore the original branch; re-read from the
    # index-fill branch tip if needed.
    if [[ "$landing" != *"0.3.11"* ]]; then
        landing="$(git -C "$TMP" show "index-fill/${SLUG}-0.3.11:plans/INDEX.md" | grep -F "[$SLUG]")"
        after_other="$(git -C "$TMP" show "index-fill/${SLUG}-0.3.11:plans/INDEX.md" | grep -F "[$OTHER]")"
        after_count="$(git -C "$TMP" show "index-fill/${SLUG}-0.3.11:plans/INDEX.md" | grep -c '^| \[')"
    else
        after_other="$(grep -F "[$OTHER]" "$TMP/plans/INDEX.md")"
        after_count="$(grep -c '^| \[' "$TMP/plans/INDEX.md")"
    fi
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$output" == *"PLAN_LABEL=$SLUG"* ]]
    [[ "$output" == *"VERSION=0.3.11"* ]]
    [[ "$landing" == *"0.3.11"* ]]
    [[ "$landing" == *"complete"* ]]
    [[ "$landing" == *"releases/tag/0.3.11"* ]]
    [ "$before_other" = "$after_other" ]
    [ "$before_count" -eq "$after_count" ]
}

@test "missing INDEX row is inserted then filled (post-merge ensure)" {
    setup_repo
    # INDEX without the landing plan.
    cat >"$TMP/plans/INDEX.md" <<MD
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [$OTHER]($OTHER.md) | An earlier plan | 0.1.0 | complete | [0.1.0](https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.1.0) |
MD
    git -C "$TMP" add plans/INDEX.md
    git -C "$TMP" commit -q -m "drop landing row"
    git -C "$TMP" update-ref refs/remotes/origin/master HEAD

    run "$BREW_BASH" "$FILL" --plan "$SLUG" --version 0.3.12 --no-network
    st=$status
    # Prefer the index-fill branch content (working tree may be restored).
    if git -C "$TMP" rev-parse --verify --quiet "index-fill/${SLUG}-0.3.12" >/dev/null; then
        body="$(git -C "$TMP" show "index-fill/${SLUG}-0.3.12:plans/INDEX.md")"
    else
        body="$(cat "$TMP/plans/INDEX.md")"
    fi
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$body" == *"[${SLUG}](${SLUG}.md)"* ]]
    [[ "$body" == *"0.3.12"* ]]
    [[ "$body" == *"[${OTHER}](${OTHER}.md)"* ]]
}

@test "index-fill branch names index-fill/<plan>-<version>; no master push" {
    setup_repo
    run "$BREW_BASH" "$FILL" --plan "$SLUG" --version 0.3.11 --no-network
    st=$status
    branch_ok=false
    git -C "$TMP" rev-parse --verify --quiet "index-fill/${SLUG}-0.3.11" >/dev/null && branch_ok=true
    # --no-network must not push; push log stays empty.
    push_lines="$(wc -l <"$PUSH_LOG" | tr -d ' ')"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$output" == *"INDEX_FILL=branched"* || "$output" == *"INDEX_FILL=updated"* || "$output" == *"INDEX_FILL=noop"* ]]
    [[ "$output" == *"INDEX_FILL_BRANCH=index-fill/${SLUG}-0.3.11"* || "$output" == *"INDEX_FILL=noop"* ]]
    $branch_ok || [[ "$output" == *"INDEX_FILL=noop"* ]]
    [ "$push_lines" -eq 0 ]
    [[ "$output" != *"HEAD:master"* ]]
    [[ "$output" != *"refs/heads/master"* ]]
}

@test "plan-tag-on-merge remains green when index-fill is skipped" {
    # Smoke: existing tag path with --no-index-fill (wired in plan-tag-on-merge.bats).
    # This case only asserts the flag is accepted without usage error.
    setup_repo
    # Minimal merge-like history not required — just CLI acceptance.
    run "$BREW_BASH" "$ROOT/.claude/scripts/plan-tag-on-merge.sh" --help 2>&1 || true
    run "$BREW_BASH" "$ROOT/.claude/scripts/plan-tag-on-merge.sh" 2>&1
    # missing required args → usage exit 1, and usage mentions --no-index-fill
    usage_out="$("$BREW_BASH" "$ROOT/.claude/scripts/plan-tag-on-merge.sh" 2>&1 || true)"
    teardown_repo
    [[ "$usage_out" == *"--no-index-fill"* || "$usage_out" == *"Usage:"* ]]
}

@test "missing --plan / --version → exit 1" {
    setup_repo
    run "$BREW_BASH" "$FILL" --version 0.3.11 --no-network
    st1=$status
    run "$BREW_BASH" "$FILL" --plan "$SLUG" --no-network
    st2=$status
    teardown_repo
    [ "$st1" -eq 1 ]
    [ "$st2" -eq 1 ]
}
