#!/opt/homebrew/bin/bash
# when: you have written or modified Swift files and want to check them against the project-rules
#   AST linter (no-Any, no-@escaping, no-untyped-throws, etc.) outside a full pre-flight run.
# usage: run-project-rules.sh [file1.swift file2.swift ...]  (no args = staged Swift files)
# approved: yes
set -euo pipefail
REPO="$(git rev-parse --show-toplevel)"
LINTER_PKG="$REPO/.claude/linters/SwiftProjectRules"

if [[ ! -d "$LINTER_PKG" ]]; then
    echo "run-project-rules: linter package not found at $LINTER_PKG" >&2
    exit 1
fi

files=("$@")
if [[ ${#files[@]} -eq 0 ]]; then
    while IFS= read -r f; do
        files+=("$f")
    done < <(/opt/homebrew/bin/bash "$REPO/.claude/scripts/staged-swift-files.sh")
fi

if [[ ${#files[@]} -eq 0 ]]; then
    echo "run-project-rules: no Swift files to check"
    exit 0
fi

swift run --package-path "$LINTER_PKG" SwiftProjectRules "${files[@]}"
