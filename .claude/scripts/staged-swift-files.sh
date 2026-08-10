#!/opt/homebrew/bin/bash
# when: you need the absolute paths of staged Swift files in Sources/ and Tests/ — typically before
#   running butler check or the project-rules linter in a pre-flight gate.
# usage: staged-swift-files.sh  (no args; reads git diff --cached; prints one path per line)
# portability: any
# approved: yes
set -euo pipefail
REPO="$(git rev-parse --show-toplevel)"
while IFS= read -r f; do
    if [[ "$f" == Sources/* || "$f" == Tests/* ]]; then
        echo "$REPO/$f"
    fi
done < <(git diff --cached --name-only --diff-filter=ACM | grep '\.swift$' || true)
