#!/usr/bin/env bash
# when: you added, moved, or edited a Markdown file and must confirm no relative *.md link dangles
#   (target resolves against neither the file's dir nor the repo root) before committing docs.
# usage: check-doc-links.sh [--cycles] [path ...]   (no args → scan every tracked *.md)
# portability: any
# approved: yes
# Dangling relative-Markdown-link checker (Plan 3.6) + fragment / bare-mention integrity
# (Plan 2026-07-31-p0-p1-bug-backlog Phase 5 / D2). Optional --cycles (Phase 3).
#
# Exit status: 0 if every check passes; 1 if any failure or usage error.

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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

repo_root() {
    git rev-parse --show-toplevel
}

collect_files() {
    if [ $# -gt 0 ]; then
        printf '%s\n' "$@"
    else
        git ls-files '*.md'
    fi
}

# shellcheck source-path=SCRIPTDIR source=lib/check-doc-links-collect.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/check-doc-links-collect.sh"
# shellcheck source-path=SCRIPTDIR source=lib/check-doc-links-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/check-doc-links-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/check-doc-links-cycles.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/check-doc-links-cycles.sh"

main() {
    local root want_cycles=0
    local -a args=()
    local a
    for a in "$@"; do
        if [ "$a" = "--cycles" ]; then
            want_cycles=1
        else
            args+=("$a")
        fi
    done
    root="$(repo_root)"

    local -a files=()
    local f
    while IFS= read -r f; do
        [ -n "$f" ] && files+=("$f")
    done < <(collect_files "${args[@]+"${args[@]}"}")

    MD_INDEX="$(
        while IFS= read -r rel; do
            [ -n "$rel" ] && printf '%s/%s\n' "$root" "$rel"
        done < <(git -C "$root" ls-files '*.md')
    )"

    local file
    failures=0
    for file in "${files[@]}"; do
        check_one_doc "$root" "$file"
    done
    if [ "$want_cycles" -eq 1 ]; then
        check_doc_cycles "$root" "${files[@]}"
    fi

    if [ "$failures" -gt 0 ]; then
        echo "check-doc-links: $failures problem(s) found" >&2
        return 1
    fi
    echo "check-doc-links: all relative *.md links, fragments, and bare mentions resolve"
    return 0
}

main "$@"
