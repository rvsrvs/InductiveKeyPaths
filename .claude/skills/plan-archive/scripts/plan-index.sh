#!/opt/homebrew/bin/bash
# plan-index.sh — Manage plans/INDEX.md
#
# INDEX.md columns: | Plan | Title | Version | Release | Status | Tag |
# A plan ID is a Dewey-decimal LABEL; its version is data written on completion,
# NOT derived from the ID (see Plan 3.2, D1/D4). The Release column records the
# declared bump kind; Version is "— (pending)" until the plan lands.
#
# Commands:
#   init                                   Create plans/INDEX.md if missing
#   add <id> <title> --release <kind>      Insert an in-progress row (Dewey-sorted),
#                                          Version "— (pending)", Release <kind>
#   add <id> <title> <version>             Back-compat form: literal version, Release "—"
#   complete <id> <tag_url>                Fill Version from the tag URL, mark complete
#   check                                  Exit 0 if each tagged row's Version matches its
#                                          tag URL and status is complete; exit 1 with diff
#   repair [--dry-run]                     Fix rows whose Version/status disagree with their
#                                          recorded tag URL

set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
INDEX="$REPO/plans/INDEX.md"
PLANS_DIR="$REPO/plans"

cmd="${1:-}"
shift || true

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

| Plan | Title | Version | Release | Status | Tag |
|---|---|---|---|---|---|
HEADER
    echo "Created plans/INDEX.md" >&2
}

# ---------------------------------------------------------------------------
# add <id> <title> --release <kind>   (preferred)
# add <id> <title> <version>          (back-compat)
#
# Insert an in-progress row in Dewey-sorted order. No-op if already present.
# Preferred form records Version "— (pending)" and Release <kind>; the concrete
# version is filled by `complete` at land time (Plan 3.2, D1/D4). The back-compat
# form takes a literal version and records Release "—".
# ---------------------------------------------------------------------------
do_add() {
    local id="$1" title="$2" third="${3:-}" fourth="${4:-}"
    local version release

    case "$third" in
        --release)
            release="$fourth"
            case "$release" in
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
            release="—"
            ;;
    esac

    do_init

    if grep -qF "[${id}](Plan${id}.md)" "$INDEX" 2>/dev/null; then
        echo "Plan ${id} already in INDEX.md" >&2
        return 0
    fi

    local new_row="| [${id}](Plan${id}.md) | ${title} | ${version} | ${release} | in-progress | — |"

    # Walk the file and find the first data row whose plan ID sorts after $id.
    local tmp insert_done=false row_id
    tmp=$(mktemp)
    trap 'rm -f "${tmp:-}"' RETURN

    while IFS= read -r line; do
        if ! $insert_done && [[ "$line" =~ ^\|\ \[([^]]+)\]\( ]]; then
            row_id="${BASH_REMATCH[1]}"
            if dewey_lt "$id" "$row_id"; then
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
# $6 Status, $7 Tag. Uses awk (FS=OFS="|") for reliable column-oriented update.
# ---------------------------------------------------------------------------
do_complete() {
    local id="$1" tag_url="$2"
    local version
    version=$(basename "$tag_url")

    local tag_cell
    tag_cell=" [${version}](${tag_url}) "

    if ! grep -qF "[${id}](Plan${id}.md)" "$INDEX" 2>/dev/null; then
        echo "ERROR: Plan ${id} not found in INDEX.md" >&2
        return 1
    fi

    local tmp
    tmp=$(mktemp)
    trap 'rm -f "${tmp:-}"' RETURN
    if awk -v id="$id" -v ver=" ${version} " -v tag="$tag_cell" \
        'BEGIN { FS = OFS = "|" }
         $2 ~ "\\[" id "\\]\\(" { $4 = ver; $6 = " complete "; $7 = tag; found=1 }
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
    # $2 Plan, $4 Version, $6 Status, $7 Tag.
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
        $2 ~ /\[[^]]+\]\(Plan[^)]+\.md\)/ {
            id = $2; gsub(/^[[:space:]]*\[/, "", id); sub(/\].*/, "", id)
            ver = $4; gsub(/^[[:space:]]+|[[:space:]]+$/, "", ver)
            st = $6; gsub(/^[[:space:]]+|[[:space:]]+$/, "", st)
            tag = $7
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
  add <id> <title> <version>             Back-compat: literal version, Release —
  complete <id> <tag_url>                Fill Version from tag URL, mark complete
  check                                  Verify each tagged row matches its tag URL
  repair [--dry-run]                     Fix stale rows (--dry-run to preview)
USAGE
        exit 1
        ;;
esac
