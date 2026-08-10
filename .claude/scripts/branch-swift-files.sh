#!/opt/homebrew/bin/bash
# when: you need the Swift files changed in a branch diff (not staged files) —
#   typically to pass to a code-review or vision-consistency-review agent during
#   a PR review where no files are staged (post-push context).
# usage: branch-swift-files.sh [--base <ref>]  (default base: origin/master)
#   prints one absolute path per line; exits 0 with no output if no Swift files changed.
# portability: any
# approved: yes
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
