#!/usr/bin/env bash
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
# tag-release.sh — compute the next version from a bump kind, create an annotated
# tag, push to origin, retrying if another plan-final merge grabbed the version first.
#
# Usage:
#   tag-release.sh --bump major|minor|patch --message "MSG" \
#       [--commit <sha>] [--plan-label LABEL] [--max-retries N]
#
# --commit <sha>  Tag that commit object (preferred for land). When omitted, tags
#                 HEAD — the legacy path. Land callers MUST pass --commit so a
#                 worktree sitting on the pre-squash PR tip cannot receive the
#                 release tag (14a41a0 class: tag the squash merge, not the branch).
#
# --plan-label binds the annotated tag back to the plan that produced it (Plan 3.8
# D2, tag→plan direction). When supplied, a trailing `plan: <label>` trailer is
# appended to the tag message after a blank line, making the label greppable from
# the immutable tag object. The label may be a Dewey id (Plan3.8) or a date-slug.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUMP=""
MSG=""
PLAN_LABEL=""
COMMIT=""
RETRIES=5
while [[ $# -gt 0 ]]; do
    case "$1" in
        --bump)
            BUMP="${2:-}"
            shift 2
            ;;
        --message)
            MSG="${2:-}"
            shift 2
            ;;
        --plan-label)
            PLAN_LABEL="${2:-}"
            shift 2
            ;;
        --commit)
            COMMIT="${2:-}"
            shift 2
            ;;
        --max-retries)
            RETRIES="${2:-}"
            shift 2
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 1
            ;;
    esac
done
[[ -n "$BUMP" && -n "$MSG" ]] || {
    echo "Error: --bump and --message required" >&2
    exit 1
}

# Resolve --commit to a real commit object up front so a missing/bad SHA never
# produces a tag on HEAD by accident.
if [[ -n "$COMMIT" ]]; then
    commit_arg="$COMMIT"
    if ! COMMIT="$(git rev-parse --verify "${commit_arg}^{commit}" 2>/dev/null)"; then
        echo "Error: --commit '${commit_arg}' is not a commit object available in this repo" >&2
        exit 1
    fi
fi

# Bind the tag back to its plan (tag→plan). The `plan:` trailer sits below a blank
# line so it reads as a git trailer and stays greppable from the tag object.
if [[ -n "$PLAN_LABEL" ]]; then
    MSG="${MSG}"$'\n\n'"plan: ${PLAN_LABEL}"
fi

attempt=0
while ((attempt < RETRIES)); do
    attempt=$((attempt + 1))
    # Capture separately so a next-version.sh failure surfaces here, not later as an
    # opaque `set -u` unbound-$VERSION_TAG error (eval hides a failing command sub).
    NV_OUT="$(/opt/homebrew/bin/bash "$DIR/next-version.sh" --bump "$BUMP")" || {
        echo "Error: next-version.sh failed" >&2
        exit 1
    }
    eval "$NV_OUT" # sets VERSION_TAG
    if [[ -n "$COMMIT" ]]; then
        git tag -a "$VERSION_TAG" -m "$MSG" "$COMMIT"
    else
        git tag -a "$VERSION_TAG" -m "$MSG"
    fi
    if git push origin "$VERSION_TAG" 2>/dev/null; then
        echo "TAGGED=$VERSION_TAG"
        exit 0
    fi
    git tag -d "$VERSION_TAG" >/dev/null 2>&1 || true # collision — recompute & retry
    git fetch --tags --quiet 2>/dev/null || true
done
echo "Error: could not push a unique version tag after $RETRIES attempts" >&2
exit 1
