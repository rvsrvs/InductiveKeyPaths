#!/usr/bin/env bash
# when: you need to file a kind:bug in git-bug (deferred findings) under the
#   shared store lock instead of bare unlocked git bug CLIs.
# usage: file-bug.sh --title TITLE --body BODY [--label LABEL]…
# approved: yes
#
# Locked create + label stamp for real (non-plan) bugs
# (Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit, Phase 3).
#
# Prep (argv parse, kind label emit) is outside the flock. Under with_store_lock:
#   git bug bug new → with_gitbug_lock label new (kind:bug + optional labels).
# Prints the new bug id on stdout.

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

REPO="$(git rev-parse --show-toplevel 2>/dev/null || true)"
[[ -n "$REPO" ]] || {
    echo "Error: not inside a git repository" >&2
    exit 1
}
SCRIPTS="$REPO/.claude/scripts"
LABELS="$SCRIPTS/plan-labels.sh"
# shellcheck source=../../../scripts/lib/gitbug-store-lock.sh disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

die() {
    echo "Error: $1" >&2
    exit 1
}

TITLE=""
BODY=""
LABELS_EXTRA=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --title)
            TITLE="${2:?}"
            shift 2
            ;;
        --body)
            BODY="${2:?}"
            shift 2
            ;;
        --label)
            LABELS_EXTRA+=("${2:?}")
            shift 2
            ;;
        -h | --help)
            sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            die "unknown argument: $1"
            ;;
    esac
done

[[ -n "$TITLE" ]] || die "--title is required"
[[ -n "$BODY" ]] || die "--body is required"

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}
gitbug_available || die "git-bug not available"

# Prep outside lock: kind:bug + optional labels (grammar emit is pure).
kind_label="$(/opt/homebrew/bin/bash "$LABELS" emit kind bug)" || die "bad kind:bug emit"
label_args=("$kind_label")
for lab in "${LABELS_EXTRA[@]+"${LABELS_EXTRA[@]}"}"; do
    [[ -n "$lab" ]] || continue
    label_args+=("$lab")
done

_do_file() {
    local id
    id="$(git bug bug new --non-interactive -t "$TITLE" -m "$BODY" | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || die "git-bug did not return a bug id"
    with_gitbug_lock git bug bug label new "$id" "${label_args[@]}" ||
        die "labelling bug failed"
    printf '%s\n' "$id"
}

with_store_lock _do_file
