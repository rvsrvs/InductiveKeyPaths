#!/usr/bin/env bash
# plan-index-cmd-lib.sh — sourceable command helpers for plan-index.sh.
# Not an executable. Sourced by the driver; no set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_INDEX_CMD_LIB_SOURCED:-}" ]] && return 0
_PLAN_INDEX_CMD_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-index-cmd-lib.sh" || {
    unset _PLAN_INDEX_CMD_LIB_SOURCED
    return 1
}

do_init() {
    mkdir -p "$PLANS_DIR"
    [[ -f "$INDEX" ]] && return 0
    local store_n file_n
    read -r store_n file_n < <(_read_counts_for_banner)
    {
        printf '# InductiveKeyPath — Plans Index\n\n'
        # shellcheck disable=SC2016  # intentional markdown backticks, not shell expansion
        printf '> Hybrid INDEX ledger (partial or empty `kind:plan` store: %s bug(s) vs %s schedulable plan file(s)).\n' \
            "$store_n" "$file_n"
        # shellcheck disable=SC2016
        printf '> Edit rows only via `plan-index.sh` (`add` / `set-row` / `complete`); resolve conflicts with merge-resolve / row union.\n'
        printf '> Do not whole-file-regenerate from an incomplete store.\n\n'
        printf '| Plan | Title | Version | Status | Tag |\n'
        printf '|---|---|---|---|---|\n'
    } >"$INDEX"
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
_do_add_version() {
    local third="${1:-}" fourth="${2:-}"
    case "$third" in
        --release)
            case "$fourth" in
                major | minor | patch) ;;
                *)
                    echo "ERROR: --release must be major|minor|patch" >&2
                    return 1
                    ;;
            esac
            printf '%s\n' "— (pending)"
            ;;
        "")
            echo "ERROR: add requires <version> or --release <kind>" >&2
            return 1
            ;;
        *)
            printf '%s\n' "$third"
            ;;
    esac
}

_do_add_insert() {
    local id="$1" new_row="$2"
    local tmp insert_done=false row_id line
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
    $insert_done || printf '%s\n' "$new_row" >>"$tmp"
    mv "$tmp" "$INDEX"
}

do_add() {
    local id="$1" title="$2" version link
    version="$(_do_add_version "${3:-}" "${4:-}")" || return 1
    do_init
    if is_slug "$id"; then
        link="[${id}](${id}.md)"
    else
        link="[${id}](Plan${id}.md)"
    fi
    if grep -qF "$link" "$INDEX" 2>/dev/null; then
        echo "Plan ${id} already in INDEX.md" >&2
        return 0
    fi
    _do_add_insert "$id" "| ${link} | ${title} | ${version} | in-progress | — |"
    _maybe_stamp_hybrid_banner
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
        _maybe_stamp_hybrid_banner
    else
        rm -f "$tmp"
        echo "ERROR: awk update failed for Plan ${id}" >&2
        return 1
    fi

    echo "Marked Plan ${id} complete"
}

# ---------------------------------------------------------------------------
# set-row <id> <tag_url>   (D4 — additive single-row edit under ignition)
#
# The ADDITIVE edit the land path uses to fill exactly one INDEX row while the
# store is only partially ignited. Its row surgery IS do_complete's: an awk
# FS=OFS="|" edit keyed on the plan link that rewrites only $4 Version, $5 Status,
# $6 Tag of the one matching row and leaves every other row byte-for-byte
# untouched. Unlike `complete`, this subcommand is reachable when
# gitbug_is_source() is true (it is deliberately absent from the regen
# short-circuit above), so a 2-of-N store never triggers the whole-file
# plan-project.sh regen that dropped 28 file-only rows at the 0.3.10 land
# (bug 8b0f94a). The row it writes is byte-identical to the row
# `plan-project.sh index` projects for the same plan once its bug is fully
# ignited (same link, single-space cell padding, tag URL basename == Version),
# so the additive and projected states converge. This is the reusable CLI
# plan-land-prep.sh calls instead of re-implementing the awk inline.
# ---------------------------------------------------------------------------
do_set_row() {
    local id="${1:-}" tag_url="${2:-}"
    if [[ -z "$id" || -z "$tag_url" ]]; then
        echo "ERROR: set-row requires <id> <tag_url>" >&2
        return 1
    fi
    do_complete "$id" "$tag_url"
}
