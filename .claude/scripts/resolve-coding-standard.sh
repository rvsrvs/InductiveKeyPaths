#!/usr/bin/env bash
# when: you need to find which coding-standards file actually defines the rule for a topic
#   (e.g. "static builder functions", "temporal comments") before flagging a violation, instead
#   of hand-walking SKILL.md -> per-format README.md -> numbered file -> sub-file across several
#   Read calls per lookup.
# usage: resolve-coding-standard.sh <keyword-phrase> [<keyword-phrase> ...]
# approved: yes
#
# Deterministic full-text sweep of the coding-standards references tree, classified into:
#   HEADING  — a markdown heading line containing the keyword (the strongest "this IS the
#              defining section" signal)
#   POINTER  — a non-heading line containing the keyword AND a markdown link; the link target
#              is resolved and printed, since quick-reference tables and README index lists
#              point at the real definition rather than being it
#   BODY     — any other matching line (weakest signal; capped to avoid a wall of output)
#
# Exit status: 0 if at least one keyword produced any match; 1 if every keyword was a miss;
#              2 on a usage error.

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

usage() {
    echo "Usage: $(basename "$0") <keyword-phrase> [<keyword-phrase> ...]" >&2
    echo "  e.g.: $(basename "$0") \"static builder functions\"" >&2
}

if (($# == 0)); then
    usage
    exit 2
fi

repo_root() {
    git rev-parse --show-toplevel
}

REPO_ROOT="$(repo_root)"

# Overridable for test fixtures; defaults to the live coding-standards tree.
REFS_DIR="${CODING_STANDARDS_REFERENCES_DIR:-$REPO_ROOT/.claude/skills/coding-standards/references}"

if [[ ! -d "$REFS_DIR" ]]; then
    echo "Error: coding-standards references directory not found at $REFS_DIR" >&2
    exit 2
fi

# relpath <absolute-path> — strips the repo-root prefix for readable output; passes through
# unchanged (e.g. a test-fixture path outside the repo) when the prefix doesn't match.
relpath() {
    local p="$1"
    printf '%s\n' "${p#"$REPO_ROOT"/}"
}

# is_pointer_line <text> — true if the line contains a markdown link `[label](target)`.
is_pointer_line() {
    printf '%s' "$1" | command grep -qE '\[[^]]*\]\([^)]+\)'
}

# resolve_link_target <containing-file> <link-target-from-markdown>
# Prints the resolved absolute path if it exists on disk; prints nothing otherwise.
resolve_link_target() {
    local containing_file="$1" link_target="$2" dir resolved
    dir="$(dirname "$containing_file")"
    resolved="$(cd "$dir" && realpath -q -- "$link_target" 2>/dev/null || true)"
    [[ -n "$resolved" && -f "$resolved" ]] && printf '%s\n' "$resolved"
}

any_match=0

for keyword in "$@"; do
    echo "=== \"$keyword\" ==="

    matches="$(command grep -rniF -- "$keyword" "$REFS_DIR" 2>/dev/null || true)"
    if [[ -z "$matches" ]]; then
        echo "  (no matches)"
        echo
        continue
    fi
    any_match=1

    headings=()
    pointers=()
    body=()

    while IFS=: read -r file line text; do
        trimmed="${text#"${text%%[![:space:]]*}"}"
        if [[ "$trimmed" =~ ^#+[[:space:]] ]]; then
            headings+=("$file:$line: $trimmed")
        elif is_pointer_line "$trimmed"; then
            pointers+=("$file:$line: $trimmed")
        else
            body+=("$file:$line: $trimmed")
        fi
    done <<<"$matches"

    if ((${#headings[@]} > 0)); then
        echo "  HEADING (defining section):"
        for h in "${headings[@]}"; do
            file="${h%%:*}"
            echo "    $(relpath "$file")${h#"$file"}"
        done
    fi

    if ((${#pointers[@]} > 0)); then
        echo "  POINTER (see linked target):"
        for p in "${pointers[@]}"; do
            file="${p%%:*}"
            echo "    $(relpath "$file")${p#"$file"}"
            link_target="$(printf '%s' "$p" | command grep -oE '\([^)]+\)' | head -1 | tr -d '()')"
            [[ -n "$link_target" ]] || continue
            resolved="$(resolve_link_target "$file" "$link_target")"
            [[ -n "$resolved" ]] && echo "      -> $(relpath "$resolved")"
        done
    fi

    if ((${#body[@]} > 0)); then
        echo "  BODY (other mentions, first 10):"
        for b in "${body[@]:0:10}"; do
            file="${b%%:*}"
            echo "    $(relpath "$file")${b#"$file"}"
        done
        ((${#body[@]} > 10)) && echo "    … and $((${#body[@]} - 10)) more"
    fi

    echo
done

((any_match == 1)) || exit 1
exit 0
