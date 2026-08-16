#!/usr/bin/env bash
# Emit wiki health/size metrics for the status mode. Read-only: never edits or
# deletes a page (preservation invariant, stated once in
# .claude/skills/wiki-standards/SKILL.md).
#
# Usage (from vault root, or pass the vault root as the first argument):
#   status-metrics.sh [VAULT_ROOT]
#
# Output: tab-separated metric lines, each "<METRIC>\t<key>\t<value>":
#   PAGES total <n>
#   NAMESPACE <ns> <n>
#   TYPE <type> <n>
#   CROSSREFS total <n>
#   INDEX-LIVE total <n>          (routing lines under ### Index across hubs)
#   INDEX-ARCHIVE total <n>       (routing lines under ### Archive across hubs)
#   LAST-PRUNE date <YYYY-MM-DD|none>   (newest archived:: marker)
#   GIT-7D commits <n>
#   GIT-30D commits <n>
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

ROOT="${1:-$PWD}"
cd "$ROOT"

emit() { printf '%s\t%s\t%s\n' "$1" "$2" "$3"; }

frontmatter_value() {
  awk -v key="$2" '
    NR == 1 && $0 == "---" { infm = 1; next }
    infm && $0 == "---" { exit }
    infm { if ($0 ~ "^" key ":[ \t]*") { sub("^" key ":[ \t]*", ""); print; exit } }
  ' "$1"
}

list_pages() {
  find . -mindepth 2 -name '*.md' -type f \
    ! -path './.git/*' ! -path './.obsidian/*' \
    ! -path './.claude/*' ! -path './.grok/*' \
    ! -path './scripts/*' |
    sed 's|^\./||' | sort
}

mapfile -t PAGES < <(list_pages)
emit PAGES total "${#PAGES[@]}"

# Per-namespace counts (namespace = top-level folder).
declare -A NS_COUNT
declare -A TYPE_COUNT
crossrefs=0
newest_archived=""
for p in "${PAGES[@]}"; do
  ns="${p%%/*}"
  NS_COUNT["$ns"]=$((${NS_COUNT["$ns"]:-0} + 1))

  ptype="$(frontmatter_value "$p" type)"
  [ -n "$ptype" ] || ptype="(untyped)"
  TYPE_COUNT["$ptype"]=$((${TYPE_COUNT["$ptype"]:-0} + 1))

  n="$(grep -oE '\[\[[^]]+\]\]' "$p" 2>/dev/null | wc -l | tr -d ' ')"
  crossrefs=$((crossrefs + n))

  arch="$(frontmatter_value "$p" archived)"
  if [ -n "$arch" ]; then
    case "$arch" in
      [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])
        if [ -z "$newest_archived" ] || [ "$arch" \> "$newest_archived" ]; then
          newest_archived="$arch"
        fi
        ;;
    esac
  fi
done

for ns in $(printf '%s\n' "${!NS_COUNT[@]}" | sort); do
  emit NAMESPACE "$ns" "${NS_COUNT[$ns]}"
done
for t in $(printf '%s\n' "${!TYPE_COUNT[@]}" | sort); do
  emit TYPE "$t" "${TYPE_COUNT[$t]}"
done
emit CROSSREFS total "$crossrefs"

# Live vs. archive index sizes: count routing lines under each section header
# across all pages. A routing line is a list item carrying a [[link]].
count_section_lines() {
  # $1 = section header (### Index or ### Archive)
  local header="$1" total=0 f
  for f in "${PAGES[@]}"; do
    total=$((total + $(awk -v hdr="$header" '
      $0 == hdr { inseg = 1; next }
      /^#/ { inseg = 0 }
      inseg && /^[[:space:]]*-[[:space:]].*\[\[/ { c++ }
      END { print c + 0 }
    ' "$f")))
  done
  echo "$total"
}
emit INDEX-LIVE total "$(count_section_lines '### Index')"
emit INDEX-ARCHIVE total "$(count_section_lines '### Archive')"

emit LAST-PRUNE date "${newest_archived:-none}"

# Git activity (best-effort; 0 if not a git repo).
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  emit GIT-7D commits "$(git log --since='7 days ago' --oneline 2>/dev/null | wc -l | tr -d ' ')"
  emit GIT-30D commits "$(git log --since='30 days ago' --oneline 2>/dev/null | wc -l | tr -d ' ')"
else
  emit GIT-7D commits 0
  emit GIT-30D commits 0
fi
