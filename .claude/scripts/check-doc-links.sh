#!/opt/homebrew/bin/bash
# when: you added, moved, or edited a Markdown file and must confirm no relative *.md link dangles
#   (target resolves against neither the file's dir nor the repo root) before committing docs.
# usage: check-doc-links.sh [path ...]   (no args → scan every tracked *.md)
# approved: yes
# Dangling relative-Markdown-link checker (Plan 3.6).
#
# Scans every tracked *.md file for relative links to other *.md files and reports
# any whose target does not exist on disk. A link's target is resolved against both
# the directory of the file that contains it and the repo (worktree) root; it dangles
# only if neither resolution exists. This proves that after a document is migrated
# (and a redirect stub placed at its old path), no inbound reference is left dangling.
#
# Matched link forms (target must end in .md, optionally with a #anchor):
#   [text](path/to/file.md)          inline links
#   [text](path/to/file.md#section)  inline links with an anchor
#   [ref]: path/to/file.md           reference-style definitions
#
# Skipped (never treated as a dangling link):
#   http://  https://  mailto:       external / non-file schemes
#   /abs/path.md                      absolute paths (not repo-relative)
#   #anchor-only, [[wiki-style]]      in-page anchors and wiki links
#   inside `inline code` / ``` fenced blocks   link syntax in code examples
#
# Usage:  check-doc-links.sh [path ...]
#   With no arguments, checks every tracked *.md file in the repo.
#   With paths, checks only those files (each must be a *.md file).
#
# Exit status: 0 if every relative *.md link resolves; 1 if any link dangles or on
# a usage error.

set -euo pipefail

repo_root() {
    git rev-parse --show-toplevel
}

# List the markdown files to check: explicit args if given, else all tracked *.md.
collect_files() {
    if [ $# -gt 0 ]; then
        printf '%s\n' "$@"
    else
        git ls-files '*.md'
    fi
}

# Emit a file's content with code stripped so link syntax appearing inside a code
# example is not mistaken for a real link: drop ``` fenced blocks entirely, then
# remove `inline code` spans from the surviving lines.
strip_code() {
    # SC2016: the backticks in the sed pattern are literal inline-code delimiters,
    # not a command substitution — single quotes are intentional.
    # shellcheck disable=SC2016
    awk '
        /^[[:space:]]*```/ { infence = !infence; next }
        infence { next }
        { print }
    ' "$1" | sed -E 's/`[^`]*`//g'
}

# Extract relative *.md link targets from one file, one per line.
# The trailing '|| true' keeps a no-match grep from aborting the script under
# `set -o pipefail` (see .claude/learnings.md 2026-07-27).
extract_targets() {
    local file="$1"
    local stripped
    stripped="$(strip_code "$file")"
    {
        # Inline links:  [text](target.md)  or  [text](target.md#anchor)
        grep -oE '\]\([^)]+\.md(#[^)]*)?\)' <<<"$stripped" |
            sed -E 's/^\]\(//; s/\)$//'
        # Reference-style definitions:  [ref]: target.md
        grep -oE '^\[[^]]+\]:[[:space:]]*[^[:space:]]+\.md' <<<"$stripped" |
            sed -E 's/^\[[^]]+\]:[[:space:]]*//'
    } || true
}

main() {
    local root
    root="$(repo_root)"

    local -a files=()
    while IFS= read -r f; do
        [ -n "$f" ] && files+=("$f")
    done < <(collect_files "$@")

    local dangling=0
    local file target dir

    for file in "${files[@]}"; do
        if [ ! -f "$root/$file" ] && [ ! -f "$file" ]; then
            echo "warning: not a file, skipping: $file" >&2
            continue
        fi
        # Resolve the file path relative to the repo root when possible.
        local abs="$root/$file"
        [ -f "$abs" ] || abs="$file"
        dir="$(dirname "$abs")"

        while IFS= read -r target; do
            [ -n "$target" ] || continue
            # Skip external schemes and absolute paths.
            case "$target" in
                http://* | https://* | mailto:*) continue ;;
                /*) continue ;;
            esac
            # Strip any #anchor suffix before resolving the file.
            local path="${target%%#*}"
            [ -n "$path" ] || continue
            # Resolve against the containing directory first, then the repo
            # (worktree) root; the link dangles only if neither exists.
            if [ ! -f "$dir/$path" ] && [ ! -f "$root/$path" ]; then
                echo "DANGLING: $file -> $target"
                dangling=$((dangling + 1))
            fi
        done < <(extract_targets "$abs")
    done

    if [ "$dangling" -gt 0 ]; then
        echo "check-doc-links: $dangling dangling link(s) found" >&2
        return 1
    fi
    echo "check-doc-links: all relative *.md links resolve"
    return 0
}

main "$@"
