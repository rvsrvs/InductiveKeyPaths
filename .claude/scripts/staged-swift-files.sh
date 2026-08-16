#!/usr/bin/env bash
# when: you need the absolute paths of staged Swift files in Sources/ and Tests/ — typically before
#   running butler check or the project-rules linter in a pre-flight gate.
# usage: staged-swift-files.sh  (no args; reads git diff --cached; prints one path per line)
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
REPO="$(git rev-parse --show-toplevel)"
while IFS= read -r f; do
    if [[ "$f" == Sources/* || "$f" == Tests/* ]]; then
        echo "$REPO/$f"
    fi
done < <(git diff --cached --name-only --diff-filter=ACM | grep '\.swift$' || true)
