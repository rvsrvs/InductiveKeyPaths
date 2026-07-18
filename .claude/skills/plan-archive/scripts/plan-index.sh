#!/usr/bin/env bash
# plan-index.sh — Manage plans/INDEX.md
#
# Commands:
#   init                                   Create plans/INDEX.md if missing
#   add    <id> <title> <version>          Insert an in-progress row (Dewey-sorted)
#   complete <id> <pr_url> <tag_url>       Mark a row complete with PR + tag links
#   check                                  Exit 0 if INDEX.md matches git tags; exit 1 with diff
#   repair [--dry-run]                     Fix rows inconsistent with git tags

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
    IFS='.' read -ra pa <<< "$a"
    IFS='.' read -ra pb <<< "$b"

    local i max_len na la nb lb ca cb
    max_len=$(( ${#pa[@]} > ${#pb[@]} ? ${#pa[@]} : ${#pb[@]} ))

    for (( i = 0; i < max_len; i++ )); do
        ca="${pa[$i]:-0}"
        cb="${pb[$i]:-0}"

        na=0; la=""
        nb=0; lb=""
        [[ "$ca" =~ ^([0-9]+)([a-z]*)$ ]] && na="${BASH_REMATCH[1]}" la="${BASH_REMATCH[2]}"
        [[ "$cb" =~ ^([0-9]+)([a-z]*)$ ]] && nb="${BASH_REMATCH[1]}" lb="${BASH_REMATCH[2]}"

        (( na < nb )) && return 0
        (( na > nb )) && return 1
        [[ "$la" < "$lb" ]] && return 0
        [[ "$la" > "$lb" ]] && return 1
    done
    return 1  # equal — not less than
}

# ---------------------------------------------------------------------------
# tag_to_plan_id <tag>
# Converts a version tag (0.N.M) to a Dewey plan ID.
# 0.2.0 → 2   0.2.5 → 2.5   Exits 1 for unrecognised formats.
# ---------------------------------------------------------------------------
tag_to_plan_id() {
    local tag="$1"
    if [[ "$tag" =~ ^0\.([0-9]+)\.([0-9]+)$ ]]; then
        local minor="${BASH_REMATCH[1]}" patch="${BASH_REMATCH[2]}"
        if (( patch == 0 )); then
            echo "$minor"
        else
            echo "${minor}.${patch}"
        fi
    else
        return 1
    fi
}

# ---------------------------------------------------------------------------
# init
# ---------------------------------------------------------------------------
do_init() {
    mkdir -p "$PLANS_DIR"
    [[ -f "$INDEX" ]] && return 0
    cat > "$INDEX" <<'HEADER'
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | PR | Tag |
|---|---|---|---|---|---|
HEADER
    echo "Created plans/INDEX.md" >&2
}

# ---------------------------------------------------------------------------
# add <id> <title> <version>
# Insert an in-progress row in Dewey-sorted order. No-op if already present.
# ---------------------------------------------------------------------------
do_add() {
    local id="$1" title="$2" version="$3"
    do_init

    if grep -qF "[${id}](Plan${id}.md)" "$INDEX" 2>/dev/null; then
        echo "Plan ${id} already in INDEX.md" >&2
        return 0
    fi

    local new_row="| [${id}](Plan${id}.md) | ${title} | ${version} | in-progress | — | — |"

    # Walk the file and find the first data row whose plan ID sorts after $id.
    local tmp insert_done=false row_id
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' RETURN

    while IFS= read -r line; do
        if ! $insert_done && [[ "$line" =~ ^\|\ \[([^]]+)\]\( ]]; then
            row_id="${BASH_REMATCH[1]}"
            if dewey_lt "$id" "$row_id"; then
                printf '%s\n' "$new_row" >> "$tmp"
                insert_done=true
            fi
        fi
        printf '%s\n' "$line" >> "$tmp"
    done < "$INDEX"

    # If no insertion point found, append at end of file.
    $insert_done || printf '%s\n' "$new_row" >> "$tmp"

    mv "$tmp" "$INDEX"
    echo "Added Plan ${id} to INDEX.md"
}

# ---------------------------------------------------------------------------
# complete <id> <pr_url> <tag_url>
# Update an existing row: status → complete, PR link, tag link.
# Uses awk (FS=OFS="|") for reliable column-oriented update.
# ---------------------------------------------------------------------------
do_complete() {
    local id="$1" pr_url="$2" tag_url="$3"
    local version
    version=$(basename "$tag_url")

    local pr_cell tag_cell
    [[ "$pr_url" == "—" ]] && pr_cell=" — " || pr_cell=" [PR](${pr_url}) "
    tag_cell=" [${version}](${tag_url}) "

    if ! grep -qF "[${id}](Plan${id}.md)" "$INDEX" 2>/dev/null; then
        echo "ERROR: Plan ${id} not found in INDEX.md" >&2
        return 1
    fi

    local tmp
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' RETURN
    if awk -v id="$id" -v pr="$pr_cell" -v tag="$tag_cell" \
        'BEGIN { FS = OFS = "|" }
         $2 ~ "\\[" id "\\]\\(" { $5 = " complete "; $6 = pr; $7 = tag; found=1 }
         { print }
         END { exit (found ? 0 : 1) }' \
        "$INDEX" > "$tmp"; then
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
# Source of truth: git tags of the form 0.N.M
# For each tag the corresponding INDEX.md row must show status=complete.
# ---------------------------------------------------------------------------
do_repair() {
    local dry_run=false
    [[ "${1:-}" == "--dry-run" ]] && dry_run=true

    local remote_url repo_slug=""
    remote_url=$(git -C "$REPO" remote get-url origin 2>/dev/null || true)
    [[ "$remote_url" =~ github\.com[:/]([^/]+/[^/.]+)(\.git)?$ ]] \
        && repo_slug="${BASH_REMATCH[1]}"

    local -a tags=()
    while IFS= read -r t; do [[ -n "$t" ]] && tags+=("$t"); done \
        < <(git -C "$REPO" tag -l '0.*' | sort -V)

    if (( ${#tags[@]} == 0 )); then
        echo "No version tags found; nothing to check"
        return 0
    fi

    local has_missing=false
    local -a stale_ids=() stale_tags=() stale_pr_urls=() stale_tag_urls=()

    for tag in "${tags[@]}"; do
        local plan_id
        plan_id=$(tag_to_plan_id "$tag") || continue

        if ! grep -qF "[${plan_id}](Plan${plan_id}.md)" "$INDEX" 2>/dev/null; then
            echo "WARNING: Plan ${plan_id} (tag ${tag}) has no row — run 'plan-index.sh add' manually" >&2
            has_missing=true
            continue
        fi

        # Extract status from column 5 (FS="|", fields are 1-indexed, col5 = status).
        local status
        status=$(awk -v id="$plan_id" \
            'BEGIN{FS="|"} $2 ~ "\\[" id "\\]\\(" { gsub(/ /,"",$5); print $5 }' \
            "$INDEX")

        [[ "$status" == "complete" ]] && continue

        # Derive PR and tag URLs from git log.
        local pr_num="" pr_url="—" tag_url="—"
        pr_num=$(git -C "$REPO" log --oneline --first-parent "origin/master" 2>/dev/null \
            | grep -iE "Plan[[:space:]]+${plan_id//\./\\.}[[:space:]]" \
            | grep -oE '#[0-9]+\)' | tr -d '#)' | head -1 || true)

        [[ -n "$pr_num" && -n "$repo_slug" ]] \
            && pr_url="https://github.com/${repo_slug}/pull/${pr_num}"
        [[ -n "$repo_slug" ]] \
            && tag_url="https://github.com/${repo_slug}/releases/tag/${tag}"

        stale_ids+=("$plan_id")
        stale_tags+=("$tag")
        stale_pr_urls+=("$pr_url")
        stale_tag_urls+=("$tag_url")
    done

    local n_stale=${#stale_ids[@]}

    if (( n_stale == 0 )) && ! $has_missing; then
        echo "plans/INDEX.md is consistent with git tags"
        return 0
    fi

    if $dry_run; then
        echo "plans/INDEX.md needs repair (--dry-run, no changes made):"
        local i
        for (( i = 0; i < n_stale; i++ )); do
            echo "  STALE status: Plan ${stale_ids[$i]} (tag ${stale_tags[$i]}) expected 'complete'"
        done
        $has_missing && echo "  Missing rows: see warnings above"
        return 1
    fi

    # Apply fixes.
    local i
    for (( i = 0; i < n_stale; i++ )); do
        do_complete "${stale_ids[$i]}" "${stale_pr_urls[$i]}" "${stale_tag_urls[$i]}"
        echo "Fixed Plan ${stale_ids[$i]}: marked complete (tag ${stale_tags[$i]})"
    done

    $has_missing && return 1 || return 0
}

case "$cmd" in
    init)     do_init ;;
    add)      do_add "$@" ;;
    complete) do_complete "$@" ;;
    check)    do_repair --dry-run ;;
    repair)   do_repair "${@}" ;;
    *)
        cat >&2 <<'USAGE'
Usage: plan-index.sh <command> [args]

Commands:
  init                                   Create plans/INDEX.md if missing
  add <id> <title> <version>             Insert in-progress row (Dewey-sorted)
  complete <id> <pr_url> <tag_url>       Mark row complete
  check                                  Verify INDEX.md matches git tags (exit 1 on mismatch)
  repair [--dry-run]                     Fix stale rows (--dry-run to preview)
USAGE
        exit 1
        ;;
esac
