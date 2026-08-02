#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    RECOVER="$ROOT/.claude/scripts/recover-worktree-branch.sh"
    ORIGIN="$(mktemp -d)"
    WORK="$(mktemp -d)"
    git init -q --bare "$ORIGIN"
    cd "$WORK"
    git init -q
    git config user.email t@example.com
    git config user.name tester
    git remote add origin "$ORIGIN"
    git checkout -q -b master
    printf 'base\n' >f.txt
    git add -A
    git commit -qm "base"
    git push -q origin master
    git checkout -q -b wt/test
    # New file (not f.txt) so cherry-pick onto advanced master does not conflict.
    printf 'feature\n' >feature.txt
    git add feature.txt
    git commit -qm "feature work"
    FEATURE_SHA="$(git rev-parse HEAD)"
    git push -q origin wt/test
    export FEATURE_SHA RECOVER ORIGIN WORK
}

teardown() {
    cd /
    rm -rf "$ORIGIN" "$WORK"
}

@test "dry-run prints plan without rewriting HEAD" {
    before="$(git rev-parse HEAD)"
    run "$BREW_BASH" "$RECOVER" --dry-run --cherry-pick "$FEATURE_SHA"
    [ "$status" -eq 0 ]
    [[ "$output" == *"DRY_RUN=true"* ]]
    [[ "$output" == *"CHERRY_PICKS=$FEATURE_SHA"* ]]
    [ "$(git rev-parse HEAD)" = "$before" ]
}

@test "refuses master branch" {
    git checkout -q master
    run "$BREW_BASH" "$RECOVER" --dry-run --cherry-pick "$FEATURE_SHA"
    [ "$status" -eq 1 ]
    [[ "$output" == *"refusing"* ]] || [[ "$output" == *"Error"* ]]
}

@test "reset onto master and cherry-pick restores feature" {
    # Advance master so branch is behind/divergent shape.
    git checkout -q master
    printf 'master-adv\n' >>f.txt
    git commit -qam "master advances"
    git push -q origin master
    git checkout -q wt/test
    # Messy tip: empty commit on top of old feature
    git commit -q --allow-empty -m "INDEX fill: bogus tip"
    run "$BREW_BASH" "$RECOVER" --cherry-pick "$FEATURE_SHA"
    [ "$status" -eq 0 ]
    [[ "$output" == *"STATUS=recovered"* ]]
    # Feature file restored; subject is feature work after cherry-pick
    grep -q feature feature.txt
    [[ "$(git log -1 --format=%s)" == "feature work" ]]
}
