#!/usr/bin/env bash
# when: a plans/*.md or plans/INDEX.md file is in the staged set for a commit — verify the
#   staged projection still matches a fresh plan-project.sh render before letting the commit
#   through, so a hand-edit (or a git-bug write that never got re-projected) is caught at
#   commit time instead of being silently reverted on the next real regeneration.
# usage: plan-projection-staleness-gate.sh [<path>...]   (no args -> gates the staged ACM plans/* set)
# portability: any
# approved: yes
# plan-projection-staleness-gate.sh — the commit-time staleness gate for plans/*.md
# (bug cdc688b item 5).
#
# plans/*.md and plans/INDEX.md are generated projections of the kind:plan git-bug graph
# (Decision D6): the store is the single source of truth, and plan-project.sh's render is
# byte-stable, so a staged file that does not byte-match a fresh render is either a hand-edit
# that bypassed git-bug (would be silently reverted on the next real regeneration) or a file
# left stale after a git-bug write that was never re-projected. Either way it is a defect this
# gate catches at commit time rather than letting it land.
#
# For each staged plans/*.md, the file's slug (its basename minus .md) is looked up against
# the store; a slug with no matching plan-bug yet is SKIPPED (this is plan-create authoring a
# brand-new plan for the first time — there is nothing in git-bug to compare against). For
# plans/INDEX.md, the comparison is against `plan-project.sh index --stdout` (the whole-store
# projection).
#
# Usage
# -----
#   plan-projection-staleness-gate.sh [<path>...]
#       → check each given path (each must be a `plans/*.md` or `plans/INDEX.md` path,
#         relative to the repo root). With no arguments, gates every staged (added, copied,
#         modified) `plans/*.md`/`plans/INDEX.md` path.
#
# Exit: 0 if every checked path matches its live render (or was skipped as un-imported);
#       1 if any checked path is stale.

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
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT="$DIR/plan-project.sh"
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"

REPO="$(git rev-parse --show-toplevel)"
readonly REPO

log() { echo "plan-projection-staleness-gate: $*" >&2; }

# staged_plan_paths — every staged (added/copied/modified) plans/*.md or plans/INDEX.md path,
# one per line, relative to the repo root.
staged_plan_paths() {
    git -C "$REPO" diff --cached --name-only --diff-filter=ACM |
        grep -E '^plans/.*\.md$' || true
}

# render_matches <path> — 0 if <path>'s staged content byte-matches its live
# plan-project.sh render; 2 if the render could not be produced (no plan-bug yet for the
# slug — skip, not a failure); 3 if plan-project.sh itself errored (git-bug unavailable,
# locked, a corrupt bug — a tooling failure, not a content mismatch: reported and treated
# as blocking, but never mislabeled STALE); 1 on a genuine content mismatch.
render_matches() {
    local path="$1" staged rendered slug bug_id err_file rc=0
    staged="$(git -C "$REPO" show ":$path" 2>/dev/null || true)"
    [[ -n "$staged" ]] || return 2 # deleted/unreadable — nothing to compare

    err_file="$(mktemp)"
    if [[ "$(basename "$path")" == "INDEX.md" ]]; then
        rendered="$(/opt/homebrew/bin/bash "$PROJECT" index --stdout 2>"$err_file")" || rc=$?
    else
        slug="$(basename "$path" .md)"
        bug_id="$(/opt/homebrew/bin/bash "$ENUMERATE" --kind plan --status all \
            --label "slug:${slug}" 2>/dev/null | awk 'NR==1{print $1}')"
        if [[ -z "$bug_id" ]]; then
            log "SKIP $path (no plan-bug yet for slug:$slug — first-time authoring)"
            rm -f "$err_file"
            return 2
        fi
        rendered="$(/opt/homebrew/bin/bash "$PROJECT" plan "$bug_id" --stdout 2>"$err_file")" || rc=$?
    fi

    if ((rc != 0)); then
        log "ERROR rendering $path: plan-project.sh exited $rc: $(cat "$err_file")"
        rm -f "$err_file"
        return 3
    fi
    rm -f "$err_file"

    [[ "$rendered" == "$staged" ]] && return 0
    return 1
}

main() {
    local -a files=("$@")
    if ((${#files[@]} == 0)); then
        local f
        while IFS= read -r f; do
            [[ -n "$f" ]] && files+=("$f")
        done < <(staged_plan_paths)
    fi
    ((${#files[@]} > 0)) || exit 0

    local stale=0 path rc
    for path in "${files[@]}"; do
        [[ "$path" == plans/*.md ]] || continue
        rc=0
        render_matches "$path" || rc=$?
        case "$rc" in
            0) : ;;
            2) : ;; # skipped
            3)
                # A tooling failure (git-bug unavailable/locked, a corrupt bug), not a
                # content mismatch — render_matches already logged the real error.
                # Block the commit, but never call this "STALE": that would send the
                # caller chasing a reimport/regenerate that cannot fix a broken store.
                stale=1
                ;;
            *)
                stale=1
                log "STALE $path — staged content does not match a fresh plan-project.sh render."
                log "  If this is an intentional content edit: run 'plan-reimport.sh --file $path' to push it into git-bug, then re-stage."
                log "  If git-bug already has the right content: run 'plan-project.sh plan <id> --force' (or 'index --force') to regenerate, then re-stage."
                ;;
        esac
    done

    ((stale == 0)) || exit 1
    exit 0
}

# Run only when executed directly; a `source` (bats) leaves the functions
# callable for direct unit testing (mirrors plan-bug.sh / plan-project.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
