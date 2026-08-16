#!/usr/bin/env bash
# Emit LRU demote CANDIDATES for a wiki vault. Never deletes, never edits pages.
#
# PRESERVATION INVARIANT (canonical statement in
# .claude/skills/wiki-standards/SKILL.md): nothing in the wiki is ever deleted.
# This script contains no `rm`. It only PRINTS which pages have gone cold; the
# wiki-lint skill confirms each demotion and performs the index-line move +
# `archived::` marker by hand. Demotion is a routing-line move plus a marker —
# the file, its content, and its incoming [[links]] all stay in place.
#
# Cold = an active page with no access-log entry in the last N months (default
# 6, via --months N), using its `created` date as a proxy when never logged.
#
# Usage (from vault root, or pass the vault root as the first argument):
#   prune-lru.sh [--months N] [VAULT_ROOT]
#
# Output: one candidate per line, tab-separated:
#   CANDIDATE\t<PAGE>\t<last-access-YYYY-MM-DD>\t<age-months>
# A trailing "EXEMPT\t<PAGE>\t<reason>" line is emitted per skipped page, and a
# final "THRESHOLD\t<N>\tmonths" line records the cadence used.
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

MONTHS=6
ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --months)
      MONTHS="$2"
      shift 2
      ;;
    *)
      ROOT="$1"
      shift
      ;;
  esac
done
ROOT="${ROOT:-$PWD}"
cd "$ROOT"

emit() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4"; }

to_epoch() {
  date -j -f '%Y-%m-%d' "$1" +%s 2>/dev/null || date -d "$1" +%s 2>/dev/null || echo ''
}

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
page_name() { echo "${1%.md}"; }

# Find the Access-Log page (frontmatter access-log: true).
ACCESS_LOG=""
while IFS= read -r p; do
  if [ "$(frontmatter_value "$p" access-log)" = true ]; then
    ACCESS_LOG="$p"
    break
  fi
done < <(list_pages)

# Parse the log: for each [[NS/Page]], keep the newest ISO date. Parsing is
# positional — split on ' -- ', take field 1 (date) and field 2 (the [[page]]).
declare -A LAST_ACCESS
if [ -n "$ACCESS_LOG" ] && [ -f "$ACCESS_LOG" ]; then
  while IFS= read -r line; do
    date_field="$(echo "$line" | sed -E 's/^-[[:space:]]*//' | awk -F ' -- ' '{print $1}' | tr -d '[:space:]')"
    page_field="$(echo "$line" | awk -F ' -- ' '{print $2}' | grep -oE '\[\[[^]]+\]\]' | head -1 | sed -E 's/^\[\[//; s/\]\]$//')"
    [ -n "$page_field" ] || continue
    page_field="${page_field%%|*}"
    case "$date_field" in
      [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
      *) continue ;;
    esac
    prev="${LAST_ACCESS[$page_field]:-}"
    if [ -z "$prev" ] || [ "$date_field" \> "$prev" ]; then
      LAST_ACCESS["$page_field"]="$date_field"
    fi
  done < <(grep -E '^[[:space:]]*-[[:space:]]' "$ACCESS_LOG" 2>/dev/null || true)
fi

now_epoch="$(date +%s)"
cutoff_epoch=$((now_epoch - MONTHS * 2629800)) # 2629800 s ≈ 1 month (30.44 d)

while IFS= read -r p; do
  name="$(page_name "$p")"
  ptype="$(frontmatter_value "$p" type)"
  status="$(frontmatter_value "$p" status)"
  archived="$(frontmatter_value "$p" archived)"

  # Exemptions: hubs, the access-log itself, already-archived pages, and
  # active projects (never evict in-flight work).
  if [ "$ptype" = hub ]; then
    emit EXEMPT "$name" hub -
    continue
  fi
  if [ "$(frontmatter_value "$p" access-log)" = true ]; then
    emit EXEMPT "$name" access-log -
    continue
  fi
  if [ -n "$archived" ]; then
    emit EXEMPT "$name" already-archived -
    continue
  fi
  if [ "$ptype" = project ] && [ "$status" = active ]; then
    emit EXEMPT "$name" active-project -
    continue
  fi

  # Last-access date: newest log entry, else `created` as a proxy.
  last="${LAST_ACCESS[$name]:-}"
  [ -n "$last" ] || last="$(frontmatter_value "$p" created)"
  [ -n "$last" ] || continue # no signal at all — leave it alone

  last_epoch="$(to_epoch "$last")"
  [ -n "$last_epoch" ] || continue

  if [ "$last_epoch" -lt "$cutoff_epoch" ]; then
    age_months=$(((now_epoch - last_epoch) / 2629800))
    emit CANDIDATE "$name" "$last" "$age_months"
  fi
done < <(list_pages)

emit THRESHOLD "$MONTHS" months -
