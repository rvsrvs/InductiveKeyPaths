#!/opt/homebrew/bin/bash
# plan-index.sh — Manage plans/INDEX.md
#
# INDEX.md columns: | Plan | Title | Version | Status | Tag |
# A plan ID is a LABEL — a date-slug (YYYY-MM-DD-kebab, Plan 3.8) or a Dewey id
# (deprecated). Its version is data written on completion, NOT derived from the ID
# (see Plan 3.2, D1/D4). Version is "— (pending)" until the plan lands; the declared
# release bump kind lives in the plan file's `> **Release:**` header, not in INDEX.
# Rows are ordered mixed-form: date-slugs chronologically, residual Dewey ids by
# ordinal after all dated slugs (OQ2).
#
# Post-cutover (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5, D6):
# when any `kind:plan` bug exists, INDEX.md is a GENERATED PROJECTION — every
# command delegates to .claude/scripts/plan-project.sh index (which renders every
# kind:plan row from labels + tags), so INDEX is never hand-maintained. The
# file-based commands below stay as the reversible fallback (D9) for a store with
# no plan-bugs (a fresh clone, or the residual Dewey plans never migrated).
#
# Commands:
#   init                                   Create plans/INDEX.md if missing
#   add <id> <title> --release <kind>      Insert an in-progress row (sorted),
#                                          Version "— (pending)" (kind → plan file)
#   add <id> <title> <version>             Back-compat form: literal version
#   complete <id> <tag_url>                Fill Version from the tag URL, mark complete
#   check                                  Exit 0 if each tagged row's Version matches its
#                                          tag URL and status is complete; exit 1 with diff
#   repair [--dry-run]                     Fix rows whose Version/status disagree with their
#                                          recorded tag URL

set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
INDEX="$REPO/plans/INDEX.md"
PLANS_DIR="$REPO/plans"
PROJECT="$REPO/.claude/scripts/plan-project.sh"

# gitbug_is_source — 0 (true) when at least one `kind:plan` bug exists, so INDEX
# is a generated projection and every command delegates to the projector. Empty
# store, or a host without git-bug, → false → the file-based fallback runs (D9).
gitbug_is_source() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; } ||
        return 1
    local n
    n="$(git bug bug --format json 2>/dev/null |
        jq -r 'map(select(any(.labels[]?; . == "kind:plan"))) | length' 2>/dev/null || echo 0)"
    [[ "${n:-0}" -gt 0 ]]
}

cmd="${1:-}"
shift || true

# --- generated-projection short-circuit (D6) --------------------------------
# When git-bug is the source of truth, INDEX.md is regenerated wholesale from the
# graph. init/add/complete become no-ops on the file (the row is derived, never
# hand-inserted); check/repair regenerate and compare. A single regenerate covers
# every command, so the file-based row surgery below runs only in the fallback.
if gitbug_is_source; then
    case "$cmd" in
        init | add)
            bash "$PROJECT" index >/dev/null
            echo "plans/INDEX.md regenerated from the kind:plan git-bug graph" >&2
            exit 0
            ;;
        complete)
            # Landing stamps landed: on the plan-bug (plan-bug.sh land); the row's
            # version/tag are then derived. Regenerate to reflect it.
            bash "$PROJECT" index >/dev/null
            echo "plans/INDEX.md regenerated (version/tag derived from landed: label)" >&2
            exit 0
            ;;
        check)
            # Consistent by construction: the projection IS the source. A drifted
            # committed file is repaired by regenerating; check reports the diff.
            local_tmp="$(mktemp)"
            bash "$PROJECT" index --stdout >"$local_tmp"
            if [[ -f "$INDEX" ]] && diff -q "$INDEX" "$local_tmp" >/dev/null 2>&1; then
                rm -f "$local_tmp"
                echo "plans/INDEX.md matches the kind:plan projection"
                exit 0
            fi
            rm -f "$local_tmp"
            echo "plans/INDEX.md drifted from the projection; run 'plan-index.sh repair'" >&2
            exit 1
            ;;
        repair)
            bash "$PROJECT" index >/dev/null
            echo "plans/INDEX.md regenerated from the kind:plan git-bug graph"
            exit 0
            ;;
        *) : ;; # fall through to usage below
    esac
fi

# A date-slug label matches YYYY-MM-DD-<kebab>; anything else is treated as Dewey.
SLUG_RE='^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$'

# is_slug <id>  → 0 (true) if $id is a date-slug label.
is_slug() { [[ "$1" =~ $SLUG_RE ]]; }

# ---------------------------------------------------------------------------
# entry_lt <a> <b>   (Plan 3.8 mixed-form comparator)
# Returns 0 (true) if plan label $a sorts before $b in INDEX order.
#
# Two date-slugs order chronologically (lexical compare works: the leading
# YYYY-MM-DD makes the string comparison a date comparison, ties broken by the
# rest of the slug). Two Dewey ids order by ordinal via dewey_lt. A Dewey id has
# no derivable date, so it sorts AFTER every dated slug — residual Dewey rows
# (e.g. 3.6/3.7/3.8) group at the end, retrofitted slugs come first (OQ2).
# ---------------------------------------------------------------------------
entry_lt() {
    local a="$1" b="$2"
    if is_slug "$a" && is_slug "$b"; then
        [[ "$a" < "$b" ]] && return 0
        return 1
    fi
    if is_slug "$a" && ! is_slug "$b"; then
        return 0 # slug (dated) before Dewey (undated)
    fi
    if ! is_slug "$a" && is_slug "$b"; then
        return 1 # Dewey after slug
    fi
    dewey_lt "$a" "$b"
}

# ---------------------------------------------------------------------------
# dewey_lt <a> <b>
# Returns 0 (true) if plan ID $a is less than plan ID $b in Dewey order.
# Splits on '.', compares each component as numeric + optional letter suffix.
# ---------------------------------------------------------------------------
dewey_lt() {
    local a="$1" b="$2"
    local -a pa=() pb=()
    IFS='.' read -ra pa <<<"$a"
    IFS='.' read -ra pb <<<"$b"

    local i max_len na la nb lb ca cb
    max_len=$((${#pa[@]} > ${#pb[@]} ? ${#pa[@]} : ${#pb[@]}))

    for ((i = 0; i < max_len; i++)); do
        ca="${pa[$i]:-0}"
        cb="${pb[$i]:-0}"

        na=0
        la=""
        nb=0
        lb=""
        [[ "$ca" =~ ^([0-9]+)([a-z]*)$ ]] && na="${BASH_REMATCH[1]}" la="${BASH_REMATCH[2]}"
        [[ "$cb" =~ ^([0-9]+)([a-z]*)$ ]] && nb="${BASH_REMATCH[1]}" lb="${BASH_REMATCH[2]}"

        ((na < nb)) && return 0
        ((na > nb)) && return 1
        [[ "$la" < "$lb" ]] && return 0
        [[ "$la" > "$lb" ]] && return 1
    done
    return 1 # equal — not less than
}

# ---------------------------------------------------------------------------
# init
# ---------------------------------------------------------------------------
do_init() {
    mkdir -p "$PLANS_DIR"
    [[ -f "$INDEX" ]] && return 0
    cat >"$INDEX" <<'HEADER'
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
HEADER
    echo "Created plans/INDEX.md" >&2
}

# ---------------------------------------------------------------------------
# add <id> <title> --release <kind>   (preferred)
# add <id> <title> <version>          (back-compat)
#
# Insert an in-progress row in mixed-form sorted order (entry_lt). No-op if
# already present. A date-slug id writes link [<slug>](<slug>.md); a Dewey id
# writes [<id>](Plan<id>.md).
# Preferred form records Version "— (pending)"; the concrete version is filled by
# `complete` at land time (Plan 3.2, D1/D4). The release <kind> is validated but
# not stored in INDEX — it lives in the plan file's `> **Release:**` header. The
# back-compat form takes a literal version.
# ---------------------------------------------------------------------------
do_add() {
    local id="$1" title="$2" third="${3:-}" fourth="${4:-}"
    local version

    case "$third" in
        --release)
            case "$fourth" in
                major | minor | patch) ;;
                *)
                    echo "ERROR: --release must be major|minor|patch" >&2
                    return 1
                    ;;
            esac
            version="— (pending)"
            ;;
        "")
            echo "ERROR: add requires <version> or --release <kind>" >&2
            return 1
            ;;
        *)
            version="$third"
            ;;
    esac

    do_init

    # A date-slug label's file link is <slug>.md; a Dewey label's is Plan<N>.md.
    local link
    if is_slug "$id"; then
        link="[${id}](${id}.md)"
    else
        link="[${id}](Plan${id}.md)"
    fi

    if grep -qF "$link" "$INDEX" 2>/dev/null; then
        echo "Plan ${id} already in INDEX.md" >&2
        return 0
    fi

    local new_row="| ${link} | ${title} | ${version} | in-progress | — |"

    # Walk the file and find the first data row whose plan ID sorts after $id.
    local tmp insert_done=false row_id
    tmp=$(mktemp)
    trap 'rm -f "${tmp:-}"' RETURN

    while IFS= read -r line; do
        if ! $insert_done && [[ "$line" =~ ^\|\ \[([^]]+)\]\( ]]; then
            row_id="${BASH_REMATCH[1]}"
            if entry_lt "$id" "$row_id"; then
                printf '%s\n' "$new_row" >>"$tmp"
                insert_done=true
            fi
        fi
        printf '%s\n' "$line" >>"$tmp"
    done <"$INDEX"

    # If no insertion point found, append at end of file.
    $insert_done || printf '%s\n' "$new_row" >>"$tmp"

    mv "$tmp" "$INDEX"
    echo "Added Plan ${id} to INDEX.md"
}

# ---------------------------------------------------------------------------
# complete <id> <tag_url>
# Update an existing row: fill Version from the tag URL, status → complete,
# tag link. The version is the tag URL's basename — the row no longer derives
# anything from the plan id (Plan 3.2, D1). Columns (FS="|"): $4 Version,
# $5 Status, $6 Tag. Uses awk (FS=OFS="|") for reliable column-oriented update.
# ---------------------------------------------------------------------------
do_complete() {
    local id="$1" tag_url="$2"
    local version
    version=$(basename "$tag_url")

    local tag_cell
    tag_cell=" [${version}](${tag_url}) "

    local link
    if is_slug "$id"; then
        link="[${id}](${id}.md)"
    else
        link="[${id}](Plan${id}.md)"
    fi
    if ! grep -qF "$link" "$INDEX" 2>/dev/null; then
        echo "ERROR: Plan ${id} not found in INDEX.md" >&2
        return 1
    fi

    local tmp
    tmp=$(mktemp)
    trap 'rm -f "${tmp:-}"' RETURN
    if awk -v id="$id" -v ver=" ${version} " -v tag="$tag_cell" \
        'BEGIN { FS = OFS = "|" }
         $2 ~ "\\[" id "\\]\\(" { $4 = ver; $5 = " complete "; $6 = tag; found=1 }
         { print }
         END { exit (found ? 0 : 1) }' \
        "$INDEX" >"$tmp"; then
        mv "$tmp" "$INDEX"
    else
        rm -f "$tmp"
        echo "ERROR: awk update failed for Plan ${id}" >&2
        return 1
    fi

    echo "Marked Plan ${id} complete"
}

# ---------------------------------------------------------------------------
# check / repair [--dry-run]
#
# Source of truth: each row's own recorded Tag URL (column 7). The plan id is a
# label and is no longer used to reconstruct a version (Plan 3.2, D1 — the
# tag_to_plan_id bijection is gone). A row is CONSISTENT when either:
#   - it carries no tag URL (Tag cell is "—", still in-progress/pending), or
#   - it carries a tag URL whose basename equals the stored Version cell AND its
#     status is "complete".
# An inconsistent row (tag URL present but Version mismatched or status not
# complete) is repaired by re-running `complete <id> <its own tag url>`, which
# rewrites Version + status from that URL. Nothing is derived from git tags.
# ---------------------------------------------------------------------------
do_repair() {
    local dry_run=false
    [[ "${1:-}" == "--dry-run" ]] && dry_run=true

    if [[ ! -f "$INDEX" ]]; then
        echo "No plans/INDEX.md; nothing to check"
        return 0
    fi

    # Emit one "id<TAB>version<TAB>status<TAB>tagurl" record per row that has a
    # tag URL, reading the row's own columns — never git. Columns (FS="|"):
    # $2 Plan, $4 Version, $5 Status, $6 Tag.
    local -a stale_ids=() stale_urls=() stale_reasons=()
    local line row_id ver status tag_url tag_ver
    while IFS=$'\t' read -r row_id ver status tag_url; do
        [[ -z "$row_id" ]] && continue
        tag_ver=$(basename "$tag_url")
        if [[ "$ver" == "$tag_ver" && "$status" == "complete" ]]; then
            continue
        fi
        stale_ids+=("$row_id")
        stale_urls+=("$tag_url")
        if [[ "$status" != "complete" ]]; then
            stale_reasons+=("status '${status}' expected 'complete' (tag ${tag_ver})")
        else
            stale_reasons+=("Version '${ver}' expected '${tag_ver}'")
        fi
    done < <(awk '
        BEGIN { FS = "|" }
        $2 ~ /\[[^]]+\]\([^)]+\.md\)/ {
            id = $2; gsub(/^[[:space:]]*\[/, "", id); sub(/\].*/, "", id)
            ver = $4; gsub(/^[[:space:]]+|[[:space:]]+$/, "", ver)
            st = $5; gsub(/^[[:space:]]+|[[:space:]]+$/, "", st)
            tag = $6
            if (match(tag, /\(https?:\/\/[^)]+\)/)) {
                url = substr(tag, RSTART + 1, RLENGTH - 2)
                printf "%s\t%s\t%s\t%s\n", id, ver, st, url
            }
        }' "$INDEX")

    local n_stale=${#stale_ids[@]}

    if ((n_stale == 0)); then
        echo "plans/INDEX.md is consistent with its recorded tags"
        return 0
    fi

    if $dry_run; then
        echo "plans/INDEX.md needs repair (--dry-run, no changes made):"
        local i
        for ((i = 0; i < n_stale; i++)); do
            echo "  Plan ${stale_ids[$i]}: ${stale_reasons[$i]}"
        done
        return 1
    fi

    # Apply fixes — re-complete each stale row from its own recorded tag URL.
    local i
    for ((i = 0; i < n_stale; i++)); do
        do_complete "${stale_ids[$i]}" "${stale_urls[$i]}"
        echo "Fixed Plan ${stale_ids[$i]}: ${stale_reasons[$i]}"
    done

    return 0
}

case "$cmd" in
    init) do_init ;;
    add) do_add "$@" ;;
    complete) do_complete "$@" ;;
    check) do_repair --dry-run ;;
    repair) do_repair "${@}" ;;
    *)
        cat >&2 <<'USAGE'
Usage: plan-index.sh <command> [args]

Commands:
  init                                   Create plans/INDEX.md if missing
  add <id> <title> --release <kind>      Insert in-progress row (pending version)
  add <id> <title> <version>             Back-compat: literal version
  complete <id> <tag_url>                Fill Version from tag URL, mark complete
  check                                  Verify each tagged row matches its tag URL
  repair [--dry-run]                     Fix stale rows (--dry-run to preview)
USAGE
        exit 1
        ;;
esac
