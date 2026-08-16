#!/usr/bin/env bash
# when: after tagging a release and before declaring land complete — checks that
#   the current branch has no commits that were not included in the tagged merge
#   commit. Prevents the "leftover commit after squash-merge" class of bugs where
#   a fix committed during PR review misses the squash.
# usage: check-post-tag-leftovers.sh --tag <X.Y.Z> [--branch <ref>]
#   --tag <X.Y.Z>    required; the release tag just pushed
#   --branch <ref>   branch to check (default: current branch)
# portability: any
# approved: yes
# Exit: 0 if no leftovers; 1 if commits exist after the tag on the branch.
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

TAG=""
BRANCH=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --tag)
            TAG="${2:?--tag requires a value}"
            shift 2
            ;;
        --branch)
            BRANCH="${2:?--branch requires a value}"
            shift 2
            ;;
        -h | --help)
            sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 1
            ;;
    esac
done

[[ -n "$TAG" ]] || {
    echo "Error: --tag is required" >&2
    exit 1
}

# Resolve branch ref
if [[ -z "$BRANCH" ]]; then
    BRANCH="$(git rev-parse --abbrev-ref HEAD)"
fi

# Fetch to make sure the tag and remote are current
git fetch origin --tags --quiet || echo "warning: fetch failed — leftover check may use stale tag state" >&2

# Collect commits in the tag-to-branch range, then filter to genuine leftovers
# using git-cherry patch-equivalence. A squash-merge creates a new commit S whose
# ancestry does not include the original PR commits, so git log TAG..BRANCH would
# report them as "leftovers" even though their patches are already in S on master.
# git cherry marks each commit '+' (patch not on origin/master) or '-' (applied),
# so only '+' commits are genuine leftovers not yet landed anywhere on master.
in_range=()
while IFS= read -r sha; do
    [[ -n "$sha" ]] && in_range+=("$sha")
done < <(git log --format="%H" "${TAG}..${BRANCH}" 2>/dev/null || true)

leftovers=()
for sha in "${in_range[@]}"; do
    # Use the <limit> form (origin/master <head> <limit>) so git cherry emits
    # exactly one line — the marker for $sha itself. Without a limit, git cherry
    # treats $sha as <head> and outputs the full origin/master..$sha range
    # oldest-first; head -1 would then read the oldest ancestor's marker, not
    # $sha's, silently masking genuine leftovers when the two differ.
    cherry="$(git cherry origin/master "$sha" "${sha}^" 2>/dev/null || true)"
    if [[ "$cherry" == "+"* ]]; then
        leftovers+=("$(git log --oneline -1 "$sha" 2>/dev/null)")
    fi
done

if [[ ${#leftovers[@]} -eq 0 ]]; then
    echo "check-post-tag-leftovers: ok — no commits after ${TAG} on ${BRANCH}"
    exit 0
fi

echo "check-post-tag-leftovers: ${#leftovers[@]} commit(s) after tag ${TAG} on ${BRANCH}:" >&2
for c in "${leftovers[@]}"; do
    echo "  $c" >&2
done
echo "These were not included in the squash-merge. Land them in a follow-up PR." >&2
exit 1
