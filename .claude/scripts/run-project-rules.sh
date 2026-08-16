#!/usr/bin/env bash
# when: you have written or modified Swift files and want to check them against the project-rules
#   AST linter (no-Any, no-@escaping, no-untyped-throws, etc.) outside a full pre-flight run.
# usage: run-project-rules.sh [file1.swift file2.swift ...]  (no args = staged Swift files)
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
LINTER_PKG="$REPO/.claude/skills/swift-project-rules/SwiftProjectRules"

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

# Filter files against .lintignore (path-substring matching).
lintignore="$LINTER_PKG/.lintignore"
if [[ -f "$lintignore" ]]; then
    patterns=()
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" == "#"* ]] && continue
        patterns+=("$line")
    done < "$lintignore"
    filtered=()
    for f in "${files[@]}"; do
        skip=false
        for p in "${patterns[@]}"; do
            if [[ "$f" == *"$p"* ]]; then
                skip=true
                break
            fi
        done
        [[ "$skip" == false ]] && filtered+=("$f")
    done
    files=("${filtered[@]}")
fi

if [[ ${#files[@]} -eq 0 ]]; then
    echo "run-project-rules: no Swift files to check after applying .lintignore"
    exit 0
fi

swift run --package-path "$LINTER_PKG" SwiftProjectRules "${files[@]}"
