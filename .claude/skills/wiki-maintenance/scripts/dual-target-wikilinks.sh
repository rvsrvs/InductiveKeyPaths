#!/opt/homebrew/bin/bash
# when: rewrite Obsidian/GitHub dual-target wikilinks in Home.md and log.md, or add frontmatter aliases
# usage: dual-target-wikilinks.sh {ensure-aliases|to-github|to-obsidian|label-home} [vault_root]
# approved: yes
set -euo pipefail

NAMESPACES=(Optics TypeTheory Content People Learning Reference Tooling Development)

if [[ -z "${1:-}" ]]; then
    printf 'usage: dual-target-wikilinks.sh {ensure-aliases|to-github|to-obsidian|label-home} [vault_root]\n' >&2
    exit 1
fi
MODE="$1"
VAULT="${2:-.}"
VAULT="$(cd "$VAULT" && pwd)"

# add_alias_to_file <fpath> <slug>
# Returns 0 if file was modified, 1 if unchanged (slug already present or no frontmatter).
add_alias_to_file() {
    local fpath="$1"
    local slug="$2"

    local first_line
    IFS= read -r first_line < "$fpath" 2>/dev/null || return 1
    [[ "$first_line" == "---" ]] || return 1

    # Quick exit if slug already present anywhere in file
    grep -qF "$slug" "$fpath" 2>/dev/null && return 1

    local -a lines=()
    while IFS= read -r line || [[ -n "$line" ]]; do
        lines+=("$line")
    done < "$fpath"

    local n=${#lines[@]}
    local -a output=()
    local in_fm=0 fm_done=0 found_aliases=0
    local i

    for (( i=0; i<n; i++ )); do
        local line="${lines[$i]}"

        if [[ $i -eq 0 && "$line" == "---" ]]; then
            in_fm=1
            output+=("$line")
            continue
        fi

        if [[ $in_fm -eq 1 && $fm_done -eq 0 && "$line" == "---" ]]; then
            if [[ $found_aliases -eq 0 ]]; then
                output+=("aliases: [$slug]")
            fi
            fm_done=1
            in_fm=0
            output+=("$line")
            continue
        fi

        if [[ $in_fm -eq 1 && $fm_done -eq 0 && "$line" == aliases:* && $found_aliases -eq 0 ]]; then
            # Slug already in this line — no change needed
            if [[ "$line" == *"$slug"* ]]; then
                output+=("$line")
                found_aliases=1
                continue
            fi
            # Parse the bracket list content: aliases: [foo, bar]  or  aliases: []  or  aliases:
            local rest="${line#aliases:}"
            rest="${rest#"${rest%%[![:space:]]*}"}"  # ltrim
            # Strip surrounding brackets if present
            if [[ "$rest" == \[*\] ]]; then
                rest="${rest#[}"
                rest="${rest%]}"
            fi
            # Trim whitespace from rest
            local trimmed_rest="${rest#"${rest%%[![:space:]]*}"}"
            trimmed_rest="${trimmed_rest%"${trimmed_rest##*[![:space:]]}"}"
            if [[ -z "$trimmed_rest" ]]; then
                output+=("aliases: [$slug]")
            else
                output+=("aliases: [$rest, $slug]")
            fi
            found_aliases=1
            continue
        fi

        output+=("$line")
    done

    local tmp
    tmp=$(mktemp)
    printf '%s\n' "${output[@]}" > "$tmp"
    mv "$tmp" "$fpath"
    return 0
}

cmd_ensure_aliases() {
    local updated=0

    while IFS= read -r -d '' fpath; do
        local rel="${fpath#"$VAULT/"}"
        # Skip root-level files (no slash in relative path)
        [[ "$rel" == */* ]] || continue

        # Skip dotfile/script directories
        local skip=0
        local prefix
        for prefix in ".git/" ".obsidian/" ".claude/" ".grok/" "scripts/"; do
            if [[ "$rel" == "$prefix"* ]]; then
                skip=1
                break
            fi
        done
        [[ $skip -eq 1 ]] && continue

        local slug="${rel%.md}"
        slug="${slug//\//-}"

        if add_alias_to_file "$fpath" "$slug"; then
            updated=$(( updated + 1 ))
            printf 'aliases: updated %s\n' "$rel"
        fi
    done < <(find "$VAULT" \
        -path "$VAULT/.git"      -prune -o \
        -path "$VAULT/.obsidian" -prune -o \
        -path "$VAULT/.claude"   -prune -o \
        -path "$VAULT/.grok"     -prune -o \
        -path "$VAULT/scripts"   -prune -o \
        -name '*.md' -type f -print0 2>/dev/null | sort -z)

    printf 'aliases updated on %d nested pages\n' "$updated"
}

# process_file <fpath> <mode>
# mode: "github" or "obsidian"
# Rewrites wikilinks in-place; prints a status line.
process_file() {
    local fpath="$1"
    local mode="$2"
    [[ -f "$fpath" ]] || return 0

    local tmp changed=0
    tmp=$(mktemp)

    while IFS= read -r line || [[ -n "$line" ]]; do
        local new_line="$line"
        # Compute trimmed (leading whitespace stripped) for table detection
        local trimmed="${new_line#"${new_line%%[![:space:]]*}"}"
        local in_table=0
        [[ "$trimmed" == \|* ]] && in_table=1

        local ns
        for ns in "${NAMESPACES[@]}"; do
            if [[ "$mode" == "github" ]]; then
                if [[ $in_table -eq 1 ]]; then
                    # [[NS/Page|label]] → [label](NS-Page)
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)[|]([^]]+)\]\]/[\2](${ns}-\1)/g")
                    # [[NS/Page]] → [NS-Page](NS-Page)
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)\]\]/[${ns}-\1](${ns}-\1)/g")
                else
                    # [[NS/Page|label]] → [[NS-Page|label]]
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)[|]([^]]+)\]\]/[[${ns}-\1|\2]]/g")
                    # [[NS/Page]] → [[NS-Page]]
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)\]\]/[[${ns}-\1]]/g")
                fi
            else
                # obsidian
                if [[ $in_table -eq 1 ]]; then
                    # [[NS-Page|label]] → [label](NS/Page)
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)[|]([^]]+)\]\]/[\2](${ns}\/\1)/g")
                    # [[NS-Page]] → [NS-Page](NS/Page)
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)\]\]/[${ns}-\1](${ns}\/\1)/g")
                else
                    # [[NS-Page|label]] → [[NS/Page|label]]
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)[|]([^]]+)\]\]/[[${ns}\/\1|\2]]/g")
                    # [[NS-Page]] → [[NS/Page]]
                    new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)\]\]/[[${ns}\/\1]]/g")
                fi
            fi
        done

        [[ "$new_line" != "$line" ]] && changed=1
        printf '%s\n' "$new_line"
    done < "$fpath" > "$tmp"

    if [[ $changed -eq 1 ]]; then
        mv "$tmp" "$fpath"
        printf '%s: rewrote → %s\n' "$(basename "$fpath")" "$mode"
    else
        rm "$tmp"
        printf '%s: already %s\n' "$(basename "$fpath")" "$mode"
    fi
}

case "$MODE" in
    ensure-aliases)
        cmd_ensure_aliases
        ;;
    to-github)
        process_file "$VAULT/Home.md" "github"
        process_file "$VAULT/log.md"  "github"
        ;;
    to-obsidian)
        process_file "$VAULT/Home.md" "obsidian"
        process_file "$VAULT/log.md"  "obsidian"
        ;;
    label-home)
        process_file "$VAULT/Home.md" "obsidian"
        process_file "$VAULT/log.md"  "obsidian"
        ;;
    *)
        printf 'Error: unknown mode "%s"\n' "$MODE" >&2
        printf 'Usage: dual-target-wikilinks.sh {ensure-aliases|to-github|to-obsidian|label-home} [vault_root]\n' >&2
        exit 2
        ;;
esac
