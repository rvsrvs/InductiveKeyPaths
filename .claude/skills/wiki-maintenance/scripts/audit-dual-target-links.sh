#!/usr/bin/env bash
# when: audit Obsidian/GitHub dual-target wikilink hygiene across the vault before push
# usage: audit-dual-target-links.sh [vault_root]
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

VAULT="${1:-.}"
VAULT="$(cd "$VAULT" && pwd)"

NAMESPACES=(Optics TypeTheory Content People Learning Reference Tooling Development)
NS_PAT=$(printf '%s|' "${NAMESPACES[@]}"); NS_PAT="${NS_PAT%|}"

nested_hyphen_list=()
generated_slash_list=()
table_pipe_list=()

while IFS= read -r -d '' fpath; do
    rel="${fpath#"$VAULT/"}"

    # is_generated: only files directly in vault root (no slash in rel), with marker in first 600 bytes
    gen=0
    if [[ "$rel" != */* ]]; then
        if head -c 600 "$fpath" 2>/dev/null | grep -qF 'github-wiki-slug-of:' ||
           head -c 600 "$fpath" 2>/dev/null | grep -qF 'github-wiki-mirror-of:'; then
            gen=1
        fi
    fi

    nested=0
    [[ "$rel" == */* ]] && nested=1

    lnum=0
    while IFS= read -r line; do
        lnum=$(( lnum + 1 ))

        # nested_hyphen_wikilink: nested (non-generated) files with hyphen-namespace wikilinks
        if [[ "$nested" -eq 1 && "$gen" -eq 0 ]]; then
            while IFS= read -r m; do
                [[ -n "$m" ]] && nested_hyphen_list+=("$rel:$lnum: ${m:0:90}")
            done < <(printf '%s\n' "$line" | /opt/homebrew/bin/rg -oP "\[\[($NS_PAT)-[^\]|#/]+(?:\|[^\]]+)?\]\]" 2>/dev/null || true)
        fi

        # generated_slash_wikilink: generated files with slash wikilinks
        if [[ "$gen" -eq 1 ]]; then
            while IFS= read -r m; do
                [[ -n "$m" ]] && generated_slash_list+=("$rel:$lnum: ${m:0:90}")
            done < <(printf '%s\n' "$line" | /opt/homebrew/bin/rg -oP '\[\[[^\]|#]+/[^\]|#]+(?:\|[^\]]+)?\]\]' 2>/dev/null || true)
        fi

        # table_wikilink_with_pipe: table rows containing [[...|...]] without escaped pipe \|
        if printf '%s\n' "$line" | /opt/homebrew/bin/rg -qP '^\s*\|' 2>/dev/null; then
            if printf '%s\n' "$line" | /opt/homebrew/bin/rg -qP '\[\[[^\]]+\|[^\]]+\]\]' 2>/dev/null; then
                if ! printf '%s\n' "$line" | grep -qF '\|'; then
                    trimmed="${line#"${line%%[![:space:]]*}"}"
                    table_pipe_list+=("$rel:$lnum: ${trimmed:0:90}")
                fi
            fi
        fi

    done < "$fpath"

done < <(find "$VAULT" \
    -path "$VAULT/.git"      -prune -o \
    -path "$VAULT/.obsidian" -prune -o \
    -path "$VAULT/.claude"   -prune -o \
    -path "$VAULT/.grok"     -prune -o \
    -path "$VAULT/scripts"   -prune -o \
    -name '*.md' -type f -print0 2>/dev/null | sort -z)

total=0

print_category() {
    local key="$1"
    shift
    local rows=("$@")
    local count="${#rows[@]}"
    if [[ "$count" -gt 0 ]]; then
        printf '%s: %d\n' "$key" "$count"
        local i=0
        for row in "${rows[@]}"; do
            if [[ "$i" -ge 20 ]]; then
                printf '  ... +%d\n' $(( count - 20 ))
                break
            fi
            printf '  %s\n' "$row"
            i=$(( i + 1 ))
        done
    fi
}

# Sort categories alphabetically to match Python's sorted(issues.items())
# Categories: generated_slash_wikilink, nested_hyphen_wikilink, table_wikilink_with_pipe

if [[ "${#generated_slash_list[@]}" -gt 0 ]]; then
    print_category "generated_slash_wikilink" "${generated_slash_list[@]}"
    total=$(( total + ${#generated_slash_list[@]} ))
fi

if [[ "${#nested_hyphen_list[@]}" -gt 0 ]]; then
    print_category "nested_hyphen_wikilink" "${nested_hyphen_list[@]}"
    total=$(( total + ${#nested_hyphen_list[@]} ))
fi

if [[ "${#table_pipe_list[@]}" -gt 0 ]]; then
    print_category "table_wikilink_with_pipe" "${table_pipe_list[@]}"
    total=$(( total + ${#table_pipe_list[@]} ))
fi

if [[ "$total" -eq 0 ]]; then
    printf 'OK: no dual-target link issues found.\n'
    exit 0
fi

printf 'TOTAL issues: %d\n' "$total"
exit 1
