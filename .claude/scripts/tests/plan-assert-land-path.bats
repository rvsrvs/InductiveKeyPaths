#!/usr/bin/env bats
# Land-path assert-first: when plan-assert-gitbug is clean, full migrate is skipped
# (Plan 2026-08-02-hard-gate-new-plans-into-git-bug-store Phase 4 / D4).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    ASSERT="$ROOT/.claude/scripts/plan-assert-gitbug.sh"
    TAGSCRIPT="$ROOT/.claude/scripts/plan-tag-on-merge.sh"
    SLUG="2026-07-30-assert-land-fixture"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

@test "assert-first decision: SOURCE=file date-slug → hard-gate exit 2 (land would emergency-migrate)" {
    run "$BREW_BASH" "$ASSERT" "2026-01-01-never-imported-land-path-slug"
    [ "$status" -eq 2 ]
}

@test "assert-first decision: Dewey → exit 2 (legacy; implement skips hard gate by form)" {
    run "$BREW_BASH" "$ASSERT" 2.5
    [ "$status" -eq 2 ]
}

@test "land-time: CUTOVER_SKIPPED=assert-clean when plan-bug exists (skip full migrate)" {
    gitbug_available || skip "git-bug not installed"
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    REAL_GIT="$(command -v git)"
    PUSH_LOG="$TMP/push.log"
    : >"$PUSH_LOG"
    BASE_TAG="0.3.10"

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
    "$REAL_GIT" -C "$TMP" tag "$BASE_TAG"
    "$REAL_GIT" -C "$TMP" update-ref refs/remotes/origin/master master
    echo merged >"$TMP/merged.txt"
    "$REAL_GIT" -C "$TMP" add merged.txt
    "$REAL_GIT" -C "$TMP" commit -q -m "squash merge"
    MERGE_SHA="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    "$REAL_GIT" -C "$TMP" update-ref refs/remotes/origin/master "$MERGE_SHA"
    "$REAL_GIT" -C "$TMP" checkout -q -b wt/fixture

    cat >"$TMP/plans/${SLUG}.md" <<EOF
# Fixture

> **Release:** patch
> **Landed:** _assigned at land_

## Phase 0

- [ ] a
EOF

    # plan-bug / resolve use CWD's git-common-dir — must run inside TMP.
    (
        cd "$TMP" || exit 1
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
        id="$("$BREW_BASH" .claude/scripts/plan-bug.sh new --slug "$SLUG" --title "Fixture" \
            --type tooling --release patch --body "overview")"
        "$BREW_BASH" .claude/scripts/plan-bug.sh phase-add --plan "$id" --node phase-0 --body "goal"
        printf '%s' "$id" >"$TMP/plan-bug-id"
    )
    id="$(cat "$TMP/plan-bug-id")"

    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push ]]; then
    echo "\$*" >>"$PUSH_LOG"
    exit 0
fi
if [[ "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"
    cat >"$TMP/bin/gh" <<GH
#!/usr/bin/env bash
if [[ "\$1" == pr && "\$2" == view ]]; then
    printf '{"state":"MERGED","mergeCommit":{"oid":"%s"}}\\n' "$MERGE_SHA"
    exit 0
fi
exit 0
GH
    chmod +x "$TMP/bin/gh"

    PATH="$TMP/bin:$OLD_PATH"
    cd "$TMP" || return 1

    assert_rc=0
    assert_out="$("$BREW_BASH" "$TMP/.claude/scripts/plan-assert-gitbug.sh" "$SLUG" 2>&1)" || assert_rc=$?
    if [[ "$assert_rc" -ne 0 ]]; then
        echo "pre-land assert failed rc=$assert_rc out=$assert_out id=$id" >&2
        cd "$OLD_PWD" || true
        PATH="$OLD_PATH"
        rm -rf "$TMP"
        return 1
    fi

    run env LAND_CUTOVER_TIMEOUT=5 "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-index-fill
    st=$status
    out=$output
    cd "$OLD_PWD" || true
    PATH="$OLD_PATH"
    rm -rf "$TMP"

    echo "$out" >&2
    [ "$st" -eq 0 ]
    [[ "$out" == *"STATUS=tagged"* ]]
    [[ "$out" == *"CUTOVER_SKIPPED=assert-clean"* ]]
}
