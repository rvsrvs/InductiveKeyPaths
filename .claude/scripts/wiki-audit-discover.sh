#!/usr/bin/env bash
# when: the wiki-audit workflow needs the vault's source-of-truth page list, or you want that
#       list on the command line — enumerate every *.md under a vault root, excluding the
#       generated GitHub hyphen-slug aliases, and print it as one JSON object.
# usage: wiki-audit-discover.sh [vault-root]        # default: .
# approved: yes
# portability: any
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
#
# A5 eviction (HarnessRefactoring, step B9). The wiki-audit workflow used to ask an agent to run
# `find`, read each file's first line and decide which files were generated aliases. Nothing about
# that is a judgement: an alias carries a `<!-- github-wiki-slug-of: -->` marker on line 1 and the
# nested page is the source of truth. The workflow now calls this script and the model decides
# nothing.
#
# Output — one JSON object on stdout:
#   { "vault": "<root as given>", "pages": ["Namespace/Page.md", …],
#     "pageCount": <n>, "excludedAliases": <n> }
# `pages` is sorted, vault-relative, and holds only source pages. `pageCount` is emitted so a
# caller with no `length` operator (a workflow spec — Rec H) can branch on an empty vault.
#
# exit: 0 ok (including an empty vault) · 2 the vault root does not exist

VAULT="${1:-.}"
MARKER='github-wiki-slug-of:'

if [[ ! -d "$VAULT" ]]; then
    echo "wiki-audit-discover.sh: no such vault root: $VAULT" >&2
    exit 2
fi

# JSON string escaping, for the two characters a path may actually contain.
json_string() {
    local text="$1"
    text="${text//\\/\\\\}"
    text="${text//\"/\\\"}"
    printf '"%s"' "$text"
}

pages=()
excluded=0

# Process substitution, not a pipe: a `find | while read` loop runs the body in a subshell and
# the counters would not survive it (check-bash-hazards.sh fails on that shape).
while IFS= read -r -d '' file; do
    first=""
    IFS= read -r first <"$file" || true
    if [[ "$first" == *"$MARKER"* ]]; then
        excluded=$((excluded + 1))
        continue
    fi
    relative="${file#"$VAULT"/}"
    pages+=("$relative")
done < <(find "$VAULT" -type f -name '*.md' -not -path '*/.git/*' -print0 | sort -z)

printf '{"vault":%s,"pages":[' "$(json_string "$VAULT")"
separator=""
for page in "${pages[@]+"${pages[@]}"}"; do
    printf '%s%s' "$separator" "$(json_string "$page")"
    separator=","
done
printf '],"pageCount":%d,"excludedAliases":%d}\n' "${#pages[@]}" "$excluded"
