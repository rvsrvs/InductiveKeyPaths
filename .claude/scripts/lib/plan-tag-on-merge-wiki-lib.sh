#!/usr/bin/env bash
# plan-tag-on-merge-wiki-lib.sh — best-effort wiki archive helpers.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
[[ -n "${_PLAN_TAG_ON_MERGE_WIKI_LIB_SOURCED:-}" ]] && return 0
_PLAN_TAG_ON_MERGE_WIKI_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-tag-on-merge-wiki-lib.sh" || {
    unset _PLAN_TAG_ON_MERGE_WIKI_LIB_SOURCED
    return 1
}

# wiki_main_root — main clone root from git-common-dir (worktree-safe).
wiki_main_root() {
    local git_common_dir
    git_common_dir=$(git rev-parse --git-common-dir 2>/dev/null) || git_common_dir=".git"
    if [[ "$git_common_dir" == ".git" ]]; then
        printf '%s\n' "$REPO"
    else
        dirname "$git_common_dir"
    fi
}

# wiki_copy_landed_plan <label> — copy plan + optional spec into WIKI_ROOT.
# Sets WIKI_SPEC_BASE when a spec file was copied.
wiki_copy_landed_plan() {
    local label="$1"
    local plan_file="$REPO/plans/${label}.md"
    local spec_line spec_path spec_base
    WIKI_SPEC_BASE=""
    if [[ ! -f "$plan_file" ]]; then
        echo "Warning: wiki_archive_plan: plan file not found: $plan_file" >&2
        return 1
    fi
    mkdir -p "$WIKI_ROOT/Reference/Plans" "$WIKI_ROOT/Reference/Specs"
    cp "$plan_file" "$WIKI_ROOT/Reference/Plans/${label}.md"
    spec_line="$(grep -m1 'docs/specs/' "$plan_file" 2>/dev/null || true)"
    if [[ -n "$spec_line" ]]; then
        spec_path="$(printf '%s' "$spec_line" | grep -oE 'docs/specs/[^[:space:]>)"'"'"']+' | head -1 || true)"
        if [[ -n "$spec_path" && -f "$REPO/$spec_path" ]]; then
            spec_base="$(basename "$spec_path")"
            cp "$REPO/$spec_path" "$WIKI_ROOT/Reference/Specs/$spec_base"
            WIKI_SPEC_BASE="$spec_base"
        fi
    fi
    return 0
}

# wiki_commit_archive <label> — stage, commit, and push wiki archive (best-effort).
wiki_commit_archive() {
    local label="$1"
    git -C "$WIKI_ROOT" add -- "Reference/Plans/${label}.md" 2>/dev/null || true
    if [[ -n "${WIKI_SPEC_BASE:-}" ]]; then
        git -C "$WIKI_ROOT" add -- "Reference/Specs/$WIKI_SPEC_BASE" 2>/dev/null || true
    fi
    if git -C "$WIKI_ROOT" diff --cached --quiet 2>/dev/null; then
        return 0
    fi
    git -C "$WIKI_ROOT" commit -q -m "Archive landed plan ${label}" 2>/dev/null || return 1
    git -C "$WIKI_ROOT" push wiki-github wt/wiki:master 2>/dev/null || return 1
    return 0
}

# wiki_archive_plan <plan_label> — best-effort non-blocking wiki copy + push.
wiki_archive_plan() {
    local label="$1"
    local wiki_candidate main_root
    main_root="$(wiki_main_root)"
    wiki_candidate="$main_root/.worktrees/wiki"
    if [[ ! -d "$wiki_candidate" ]]; then
        return 0
    fi
    (
        # `lib/wiki-root.sh` belongs to the knowledge pack (B9), so it is reached by name rather
        # than by path — the same cross-pack call this file always was, now that the callee lives
        # somewhere else. `harness exec --path` fails loudly if knowledge is not installed.
        # shellcheck disable=SC1091
        source "$(harness exec --path lib/wiki-root.sh)" || exit 1
        wiki_copy_landed_plan "$label" || exit 1
        wiki_commit_archive "$label" || exit 1
    ) || {
        echo "Warning: wiki_archive_plan failed for '${label}'; wiki not updated. Tag is already live — wiki sync can be retried by hand." >&2
    }
    return 0
}
