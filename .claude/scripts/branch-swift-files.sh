#!/usr/bin/env bash
# when: you need the Swift files changed in a branch diff (not staged files) —
#   typically to pass to a code-review or vision-consistency-review agent during
#   a PR review where no files are staged (post-push context).
# usage: branch-swift-files.sh [--base <ref>]  (default base: origin/master)
#   prints one absolute path per line; exits 0 with no output if no Swift files changed.
# portability: any
# approved: yes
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

BASE_REF="origin/master"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --base) BASE_REF="${2:?--base requires a value}"; shift 2 ;;
        -h|--help)
            sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) echo "Error: unknown argument '$1'" >&2; exit 1 ;;
    esac
done

REPO="$(git rev-parse --show-toplevel)"

git rev-parse --verify "$BASE_REF" >/dev/null 2>&1 || { echo "Error: ref '$BASE_REF' not found" >&2; exit 1; }

while IFS= read -r f; do
    [[ "$f" == *.swift ]] && echo "$REPO/$f"
done < <(git diff "${BASE_REF}..HEAD" --name-only --diff-filter=ACM)
