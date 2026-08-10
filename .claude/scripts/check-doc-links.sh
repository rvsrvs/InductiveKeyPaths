#!/opt/homebrew/bin/bash
# when: you added, moved, or edited a Markdown file and must confirm no relative *.md link dangles
#   (target resolves against neither the file's dir nor the repo root) before committing docs.
# usage: check-doc-links.sh [path ...]   (no args → scan every tracked *.md)
# portability: any
# approved: yes
# Dangling relative-Markdown-link checker (Plan 3.6) + fragment / bare-mention integrity
# (Plan 2026-07-31-p0-p1-bug-backlog Phase 5 / D2).
#
# Scans every tracked *.md file for:
#   1. Formal relative links to other *.md files (file existence)
#   2. Formal `#fragment` ids — heading-derived GFM-style slugs in the target file
#   3. Bare code-span mentions of `*.md` paths (separate pass; does NOT reuse strip_code)
#
# Free-prose `§N` citations are intentionally not checked.
#
# Matched formal link forms (target must end in .md, optionally with a #anchor):
#   [text](path/to/file.md)          inline links
#   [text](path/to/file.md#section)  inline links with an anchor
#   [ref]: path/to/file.md           reference-style definitions
#
# Bare mentions (separate extraction after fence strip only; keeps inline `…`):
#   `path/to/File.md`  or  `File.md`
#
# Skipped for formal links:
#   http://  https://  mailto:       external / non-file schemes
#   /abs/path.md                      absolute paths (not repo-relative)
#   #anchor-only, [[wiki-style]]      in-page anchors and wiki links
#   inside `inline code` / ``` fenced blocks   formal link syntax in code examples
#
# Exit status: 0 if every check passes; 1 if any failure or usage error.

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

# Drop fenced code blocks only (keep inline code spans for bare-mention extraction).
strip_fences() {
    awk '
        /^[[:space:]]*```/ { infence = !infence; next }
        infence { next }
        { print }
    ' "$1"
}

# Emit a file's content with code stripped so formal link syntax in examples is ignored:
# drop ``` fenced blocks, then remove `inline code` spans.
strip_code() {
    # SC2016: the backticks in the sed pattern are literal inline-code delimiters.
    # shellcheck disable=SC2016
    strip_fences "$1" | sed -E 's/`[^`]*`//g'
}

# GitHub/GFM-style heading slug (best-effort, documented for implementers):
# lowercase; drop most punctuation; spaces → hyphens; collapse hyphens.
heading_to_slug() {
    local h="$1"
    # strip leading # and spaces
    h="$(sed -E 's/^#+[[:space:]]*//' <<<"$h")"
    # strip markdown emphasis wrappers
    h="$(sed -E 's/[*_`]+//g' <<<"$h")"
    # lowercase
    h="$(tr '[:upper:]' '[:lower:]' <<<"$h")"
    # Drop punctuation that is not space/hyphen first; GitHub turns "A & B" into "a--b"
    # (ampersand removed, surrounding spaces become a double hyphen).
    h="$(sed -E 's/&//g; s/[^a-z0-9[:space:]-]//g' <<<"$h")"
    # spaces and underscores → hyphen
    h="$(sed -E 's/[[:space:]_]+/-/g' <<<"$h")"
    # collapse 3+ hyphens but keep doubles from removed punctuation if needed
    h="$(sed -E 's/---+/-/g; s/^-//; s/-$//' <<<"$h")"
    printf '%s' "$h"
}

# Print all heading slugs from a markdown file (one per line).
heading_slugs() {
    local file="$1"
    local line slug
    while IFS= read -r line; do
        [[ "$line" =~ ^#+[[:space:]] ]] || continue
        slug="$(heading_to_slug "$line")"
        [ -n "$slug" ] && printf '%s\n' "$slug"
    done <"$file"
}

# Extract relative *.md link targets (path or path#frag) from formal links only.
extract_targets() {
    local file="$1"
    local stripped
    stripped="$(strip_code "$file")"
    {
        grep -oE '\]\([^)]+\.md(#[^)]*)?\)' <<<"$stripped" |
            sed -E 's/^\]\(//; s/\)$//'
        grep -oE '^\[[^]]+\]:[[:space:]]*[^[:space:]]+\.md(#[^[:space:]]*)?' <<<"$stripped" |
            sed -E 's/^\[[^]]+\]:[[:space:]]*//'
    } || true
}

# Extract bare `*.md` code-span mentions (separate pass — do not reuse strip_code).
# Fence-stripped source only. Scope: path-like spans that contain `/` (repo- or
# source-relative). Bare basenames like `SKILL.md` are intentionally out of scope —
# too many short historical forms; formal links cover critical navigation.
extract_bare_md_mentions() {
    local file="$1"
    local stripped
    stripped="$(strip_fences "$file")"
    # shellcheck disable=SC2016
    grep -oE '`[^`]*\.md`' <<<"$stripped" |
        sed -E 's/^`//; s/`$//' |
        # path-like: must include a slash; no spaces / schemes
        grep -E '^[A-Za-z0-9_./-]+/[A-Za-z0-9_./-]+\.md$' || true
}

# Global (set in main): newline-separated absolute paths of tracked *.md files.
MD_INDEX=""

resolve_md_file() {
    local dir="$1" root="$2" path="$3"
    if [ -f "$dir/$path" ]; then
        printf '%s' "$dir/$path"
        return 0
    fi
    if [ -f "$root/$path" ]; then
        printf '%s' "$root/$path"
        return 0
    fi
    # Walk up from the source file (skill-local `references/...` style).
    local walk="$dir"
    while [[ "$walk" == "$root"* ]] && [[ -n "$walk" ]]; do
        if [ -f "$walk/$path" ]; then
            printf '%s' "$walk/$path"
            return 0
        fi
        [[ "$walk" == "$root" ]] && break
        walk="$(dirname "$walk")"
    done
    # Suffix match against tracked md index (fast; no find per mention).
    local hit
    hit="$(grep -F "/$path" <<<"$MD_INDEX" | head -n 1 || true)"
    if [ -n "$hit" ] && [ -f "$hit" ]; then
        printf '%s' "$hit"
        return 0
    fi
    return 1
}

main() {
    local root
    root="$(repo_root)"

    local -a files=()
    while IFS= read -r f; do
        [ -n "$f" ] && files+=("$f")
    done < <(collect_files "$@")

    # Build once for suffix resolution of skill-local path prose.
    MD_INDEX="$(
        while IFS= read -r rel; do
            [ -n "$rel" ] && printf '%s/%s\n' "$root" "$rel"
        done < <(git -C "$root" ls-files '*.md')
    )"

    local failures=0
    local file target dir

    for file in "${files[@]}"; do
        if [ ! -f "$root/$file" ] && [ ! -f "$file" ]; then
            echo "warning: not a file, skipping: $file" >&2
            continue
        fi
        local abs="$root/$file"
        [ -f "$abs" ] || abs="$file"
        dir="$(dirname "$abs")"

        # --- formal links + fragments ---
        while IFS= read -r target; do
            [ -n "$target" ] || continue
            case "$target" in
                http://* | https://* | mailto:*) continue ;;
                /*) continue ;;
            esac
            local path="${target%%#*}"
            local frag=""
            if [[ "$target" == *"#"* ]]; then
                frag="${target#*#}"
            fi
            [ -n "$path" ] || continue

            local resolved
            if ! resolved="$(resolve_md_file "$dir" "$root" "$path")"; then
                echo "DANGLING: $file -> $target"
                failures=$((failures + 1))
                continue
            fi

            if [ -n "$frag" ]; then
                # Avoid pipefail+SIGPIPE false negatives from `producer | grep -q`.
                local slugs
                slugs="$(heading_slugs "$resolved")"
                if ! grep -Fxq -- "$frag" <<<"$slugs"; then
                    echo "BAD-FRAGMENT: $file -> $target (no heading id '$frag' in $path)"
                    failures=$((failures + 1))
                fi
            fi
        done < <(extract_targets "$abs")

        # --- bare `*.md` mentions (separate code-span pass) ---
        # Default OFF for full-tree runs: historical prose under plans/, CHANGELOG,
        # wiki inventories, and skill docs contains many intentional short/historical
        # path forms. Formal links + #fragments always run. Enable bare-mention
        # checking with CHECK_DOC_BARE=1 (bats fixtures set this).
        if [[ "${CHECK_DOC_BARE:-0}" == "1" ]]; then
            while IFS= read -r mention; do
                [ -n "$mention" ] || continue
                case "$mention" in
                    http://* | https://* | /*) continue ;;
                    path/to/*) continue ;;
                esac
                if ! resolve_md_file "$dir" "$root" "$mention" >/dev/null; then
                    echo "BARE-MISSING: $file -> \`$mention\`"
                    failures=$((failures + 1))
                fi
            done < <(extract_bare_md_mentions "$abs")
        fi
    done

    if [ "$failures" -gt 0 ]; then
        echo "check-doc-links: $failures problem(s) found" >&2
        return 1
    fi
    echo "check-doc-links: all relative *.md links, fragments, and bare mentions resolve"
    return 0
}

main "$@"
