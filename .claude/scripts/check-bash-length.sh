#!/usr/bin/env bash
# when: you are committing or reviewing a .sh or .bash file and must fail on a
#   file over 300 lines or a function over 50 lines, or you are auditing the
#   tracked repo .sh/.bash set for those caps before wiring the gate.
# usage: check-bash-length.sh [file ...]   (no args → gate git-tracked *.sh *.bash)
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
# check-bash-length.sh — file/function length gate for shell scripts
# (Plan 2026-08-12-bash-and-swift-size-limit-enforcement).
#
# Caps (override via env):
#   MAX_FILE_LINES  default 300
#   MAX_FUNC_LINES  default 50
#
# Function length uses brace-depth counting (Decision D1): a function closes
# only when depth returns to zero, so nested `{ }` command-grouping blocks are
# not truncated at the first lone `}`. Limitation: a heredoc body containing
# unbalanced literal `{`/`}` can fool the depth counter. Route a real false
# positive through the governance/ exception process.
#
# Usage:
#   check-bash-length.sh                 # gate tracked *.sh and *.bash
#   check-bash-length.sh <file> [file…]  # gate an explicit file list (gate/tests)
#
# Exit codes:
#   0  — every checked file is within both caps (or there is nothing to check)
#   1  — at least one file-length or function-length violation

MAX_FILE_LINES="${MAX_FILE_LINES:-300}"
MAX_FUNC_LINES="${MAX_FUNC_LINES:-50}"

# The bash-5 guard preamble (coding-standards → bash/01-ScriptDevelopment.md §5.1.5.1)
# is 11 lines that the scripting-language policy requires verbatim in every shell
# script. Counting boilerplate nobody may edit would silently tighten the cap from 300
# to 289 corpus-wide, so it is subtracted from the file's line count. The cap still
# measures what an author controls.
readonly GUARD_PREAMBLE_LINES=11

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

files=()
if [[ $# -gt 0 ]]; then
    files=("$@")
else
    while IFS= read -r f; do
        files+=("$f")
    done < <(git ls-files '*.sh' '*.bash')
fi

if [[ ${#files[@]} -eq 0 ]]; then
    exit 0
fi

rc=0
fail() {
    echo "$1" >&2
    rc=1
}

count_char() {
    local s="$1" c="$2" stripped
    stripped="${s//[^"$c"]/}"
    printf '%s' "${#stripped}"
}

check_file_length() {
    local file="$1" lines
    lines=$(wc -l <"$file" | tr -d '[:space:]')
    if grep -qF 'if ((BASH_VERSINFO[0] < 5)); then' "$file"; then
        lines=$((lines - GUARD_PREAMBLE_LINES))
    fi
    if [[ "$lines" -gt "$MAX_FILE_LINES" ]]; then
        fail "File Length Violation: '$file' has $lines lines (max $MAX_FILE_LINES)"
    fi
}

# Extract a function name from a declaration line, or return 1.
# Matches `name() {` and `function name {` / `function name() {`.
parse_fn_name() {
    local line="$1"
    if [[ "$line" =~ ^[[:space:]]*function[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*(\(\))?[[:space:]]*\{ ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ "$line" =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*\(\)[[:space:]]*\{ ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return 0
    fi
    return 1
}

check_function_lengths() {
    local file="$1"
    local in_fn=0 name="" start=0 depth=0 lineno=0
    local line n_open n_close span parsed

    while IFS= read -r line || [[ -n "$line" ]]; do
        lineno=$((lineno + 1))

        if [[ "$in_fn" -eq 0 ]]; then
            parsed=""
            if parsed="$(parse_fn_name "$line")"; then
                in_fn=1
                name="$parsed"
                start=$lineno
                n_open="$(count_char "$line" '{')"
                n_close="$(count_char "$line" '}')"
                depth=$((n_open - n_close))
                if [[ "$depth" -le 0 ]]; then
                    span=1
                    if [[ "$span" -gt "$MAX_FUNC_LINES" ]]; then
                        fail "Function Length Violation: '$name' in '$file' spans $span lines (max $MAX_FUNC_LINES)"
                    fi
                    in_fn=0
                fi
            fi
            continue
        fi

        n_open="$(count_char "$line" '{')"
        n_close="$(count_char "$line" '}')"
        depth=$((depth + n_open - n_close))
        if [[ "$depth" -le 0 ]]; then
            span=$((lineno - start + 1))
            if [[ "$span" -gt "$MAX_FUNC_LINES" ]]; then
                fail "Function Length Violation: '$name' in '$file' spans $span lines (max $MAX_FUNC_LINES)"
            fi
            in_fn=0
        fi
    done <"$file"
}

for f in "${files[@]}"; do
    [[ -f "$f" ]] || continue
    check_file_length "$f"
    check_function_lengths "$f"
done

exit "$rc"
