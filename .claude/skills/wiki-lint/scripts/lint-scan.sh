#!/usr/bin/env bash
# Scan a wiki vault and emit structured lint findings, one per line.
#
# The skill (wiki-lint) interprets these findings and, on --fix, applies
# judgment-backed backfills. This script only DETECTS — it never edits a page
# and never deletes anything (preservation invariant, stated once in
# .claude/skills/wiki-standards/SKILL.md).
#
# Usage (from vault root, or pass the vault root as the first argument):
#   lint-scan.sh [VAULT_ROOT]
#
# Output: one finding per line, tab-separated:
#   <SEVERITY>\t<CHECK>\t<PAGE>\t<detail>
# SEVERITY ∈ {critical, warning, info}. CHECK is a stable machine token.
# A trailing summary line: "SCANNED\t<n>\tpages" (info) closes the report.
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

emit() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4"; }

# Page = any .md under a namespace folder, excluding tooling/vcs dirs and the
# generated GitHub root hyphen-slug aliases (they carry the slug-of marker).
# Root meta (Home = catalog, index = Home mirror, log) is not listed here — those
# files are allowlisted into EXISTS only (see below) so links resolve without
# treating them as namespaced knowledge pages.
list_pages() {
    find . -mindepth 2 -name '*.md' -type f \
        ! -path './.git/*' ! -path './.obsidian/*' \
        ! -path './.claude/*' ! -path './.grok/*' \
        ! -path './scripts/*' |
        sed 's|^\./||' | sort
}

# Page name as used in [[wikilinks]]: strip the .md extension.
page_name() { echo "${1%.md}"; }

frontmatter_value() {
    # frontmatter_value FILE KEY  -> value of a YAML `key: value` in the first
    # frontmatter block, or empty. Only reads the leading --- ... --- block.
    awk -v key="$2" '
    NR == 1 && $0 == "---" { infm = 1; next }
    infm && $0 == "---" { exit }
    infm {
      if ($0 ~ "^" key ":[ \t]*") { sub("^" key ":[ \t]*", ""); print; exit }
    }
  ' "$1"
}

is_access_log() { [ "$(frontmatter_value "$1" access-log)" = "true" ]; }
page_type() { frontmatter_value "$1" type; }

# Body = everything after the first frontmatter block.
body_of() {
    awk '
    NR == 1 && $0 == "---" { infm = 1; next }
    infm && $0 == "---" { infm = 0; started = 1; next }
    started { print }
    !infm && !started { print }
  ' "$1"
}

mapfile -t PAGES < <(list_pages)

# Build the set of existing page names for broken-ref detection.
declare -A EXISTS
for p in "${PAGES[@]}"; do EXISTS["$(page_name "$p")"]=1; done
# Root meta pages (authoring exceptions — not nested knowledge).
for root_meta in Home index log; do
    [ -f "./${root_meta}.md" ] && EXISTS["$root_meta"]=1
done

# Count incoming links per page name (for orphan detection).
declare -A INCOMING
for p in "${PAGES[@]}"; do
    while IFS= read -r target; do
        [ -n "$target" ] || continue
        # A link may be [[NS/Page]] or [[NS/Page|alias]]; take before the pipe.
        target="${target%%|*}"
        INCOMING["$target"]=$((${INCOMING["$target"]:-0} + 1))
    done < <(grep -oE '\[\[[^]]+\]\]' "$p" 2>/dev/null | sed -E 's/^\[\[//; s/\]\]$//')
done

scanned=0
for p in "${PAGES[@]}"; do
    scanned=$((scanned + 1))
    name="$(page_name "$p")"
    ptype="$(page_type "$p")"
    body="$(body_of "$p")"

    # Access-Log page is exempt from orphan / stale / empty rules.
    if is_access_log "$p"; then continue; fi

    # Orphan: no incoming [[links]] (hub pages exempt — they are entry points).
    if [ "$ptype" != "hub" ] && [ "${INCOMING[$name]:-0}" -eq 0 ]; then
        emit warning orphan "$name" "no incoming [[links]]"
    fi

    # Missing type: every page must declare a type in frontmatter.
    if [ -z "$ptype" ]; then
        emit critical missing-type "$name" "no type: in frontmatter"
    fi

    # Stale: knowledge page with confidence high but updated > 90 days ago.
    if [ "$ptype" = knowledge ] && [ "$(frontmatter_value "$p" confidence)" = high ]; then
        updated="$(frontmatter_value "$p" updated)"
        if [ -n "$updated" ]; then
            updated_epoch="$(date -j -f '%Y-%m-%d' "$updated" +%s 2>/dev/null ||
                date -d "$updated" +%s 2>/dev/null || echo '')"
            if [ -n "$updated_epoch" ]; then
                age_days=$((($(date +%s) - updated_epoch) / 86400))
                [ "$age_days" -gt 90 ] &&
                    emit warning stale "$name" "confidence high, updated ${age_days}d ago"
            fi
        fi
    fi

    # Broken references: [[link]] to a page name that does not exist.
    # Strip |alias and #heading — Obsidian heading fragments are not separate pages.
    while IFS= read -r target; do
        [ -n "$target" ] || continue
        target="${target%%|*}"
        target="${target%%#*}"
        [ -n "$target" ] || continue
        [ -n "${EXISTS[$target]:-}" ] ||
            emit critical broken-ref "$name" "[[${target}]] has no page"
    done < <(grep -oE '\[\[[^]]+\]\]' "$p" 2>/dev/null | sed -E 's/^\[\[//; s/\]\]$//')

    # Empty page: frontmatter only, no body content.
    if [ -z "$(echo "$body" | tr -d '[:space:]')" ]; then
        emit warning empty-page "$name" "frontmatter only, no content"
    fi

    # Weak cross-ref: fewer than one outgoing [[link]] (hubs exempt).
    if [ "$ptype" != "hub" ]; then
        out=$(grep -oE '\[\[[^]]+\]\]' "$p" 2>/dev/null | wc -l | tr -d ' ')
        [ "$out" -eq 0 ] &&
            emit info weak-crossref "$name" "no outgoing [[links]]"
    fi

    # Credential-pattern leak: obvious secret-shaped assignments.
    if grep -inE '(password|passwd|secret|api[_-]?key|token|bearer)[[:space:]]*[:=][[:space:]]*[^[:space:]]{6,}' "$p" >/dev/null 2>&1; then
        emit critical credential-leak "$name" "possible secret pattern in page"
    fi
done

# Index drift: an active (non-archived) page carrying no routing line in any hub
# ### Index, and routing lines pointing at pages that do not exist.
# Only scan vault content hubs — not skill docs, fixtures, or generated root aliases.
declare -A ROUTED
while IFS= read -r line; do
    # A routing line: [[NS/Page]] -- description #tags
    ref="$(echo "$line" | grep -oE '\[\[[^]]+\]\]' | head -1 | sed -E 's/^\[\[//; s/\]\]$//')"
    [ -n "$ref" ] || continue
    ref="${ref%%|*}"
    ref="${ref%%#*}"
    ROUTED["$ref"]=1
    [ -n "${EXISTS[$ref]:-}" ] ||
        emit critical index-drift-orphan "$ref" "routing line but no page"
done < <(grep -rhE '^[[:space:]]*-[[:space:]]*\[\[[^]]+\]\][[:space:]]*--' . \
    --include='*.md' \
    --exclude-dir='.git' --exclude-dir='.obsidian' \
    --exclude-dir='.claude' --exclude-dir='.grok' --exclude-dir='scripts' \
    2>/dev/null | grep -v 'github-wiki-slug-of' || true)

for p in "${PAGES[@]}"; do
    name="$(page_name "$p")"
    ptype="$(page_type "$p")"
    is_access_log "$p" && continue
    [ "$ptype" = hub ] && continue
    # An archived page is expected to be out of ### Index; skip drift check.
    [ -n "$(frontmatter_value "$p" archived)" ] && continue
    [ -n "${ROUTED[$name]:-}" ] ||
        emit warning index-drift-unrouted "$name" "active page, no routing line in any hub"
done

# Root knowledge pages: knowledge must live under a namespace folder. Allow only
# meta/nav + tooling docs + generated GitHub aliases (marker) + daily notes.
# See wiki-standards/references/schema.md and github-wiki.md.
is_root_meta() {
    case "$1" in
        Home.md | index.md | log.md | README.md | CLAUDE.md | AGENTS.md | Evolution.md | Vision.md | VisionSupplement.md | GeneralizedAlgebraicDataTypes.md)
            return 0
            ;;
        # Daily notes YYYY-MM-DD.md
        [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9].md)
            return 0
            ;;
        *) return 1 ;;
    esac
}

is_generated_root_alias() {
    local f="$1"
    head -5 "$f" 2>/dev/null | grep -q 'github-wiki-slug-of' && return 0
    return 1
}

for f in *.md; do
    [ -f "$f" ] || continue
    is_root_meta "$f" && continue
    is_generated_root_alias "$f" && continue
    emit critical root-knowledge-page "${f%.md}" \
        "knowledge page at vault root; move under a namespace (Optics/, TypeTheory/, …)"
done

# Cross-wiki integrity (forest): registered-prefix [[Prefix/rest]] must resolve
# against a stub or page under ./Prefix/rest.md when a forest cache is available.
# Cache: $WIKI_FOREST_CACHE or ../../../../.claude/wiki-forest/wiki-forest.json from
# package root (when vault is package/wiki).
forest_cache="${WIKI_FOREST_CACHE:-}"
if [[ -z "$forest_cache" ]]; then
    if [[ -f "../.claude/wiki-forest/wiki-forest.json" ]]; then
        forest_cache="../.claude/wiki-forest/wiki-forest.json"
    elif [[ -f "../../.claude/wiki-forest/wiki-forest.json" ]]; then
        forest_cache="../../.claude/wiki-forest/wiki-forest.json"
    fi
fi
if [[ -n "$forest_cache" && -f "$forest_cache" ]] && command -v jq >/dev/null 2>&1; then
    while IFS= read -r pref; do
        [[ -n "$pref" && "$pref" != "IKP" ]] || continue
        while IFS= read -r -d '' pf; do
            while IFS= read -r match; do
                inner="${match#\[\[}"
                inner="${inner%\]\]}"
                inner="${inner%%|*}"
                [[ "$inner" == "$pref/"* ]] || continue
                rest="${inner#"$pref"/}"
                target="./${pref}/${rest}.md"
                if [[ ! -f "$target" ]]; then
                    emit critical cross-wiki-dangling "$inner" "registered-prefix link has no local stub/page at $target"
                fi
            done < <(grep -oE "\[\[${pref}/[^]]+\]\]" "$pf" 2>/dev/null || true)
        done < <(find . -name '*.md' -type f ! -path './.git/*' -print0)
    done < <(jq -r 'keys[]' "$forest_cache")
fi

emit info SCANNED "$scanned" pages
