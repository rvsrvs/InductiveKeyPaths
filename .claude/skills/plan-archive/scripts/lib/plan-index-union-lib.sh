#!/usr/bin/env bash
# plan-index-union-lib.sh — sourceable merge-resolve helpers for plan-index.sh.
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
[[ -n "${_PLAN_INDEX_UNION_LIB_SOURCED:-}" ]] && return 0
_PLAN_INDEX_UNION_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-index-union-lib.sh" || {
    unset _PLAN_INDEX_UNION_LIB_SOURCED
    return 1
}

_extract_index_rows() {
    local f="$1" line
    [[ -f "$f" ]] || return 0
    while IFS= read -r line || [[ -n "$line" ]]; do
        case "$line" in
            '<<<<<<<'* | '======='* | '>>>>>>>'*) continue ;;
        esac
        # Data rows start with "| [" (Plan link cell).
        [[ "$line" == '| ['* ]] || continue
        printf '%s\n' "$line"
    done <"$f"
}

# _row_plan_id <row> — plan id from the first markdown link in the row.
_row_plan_id() {
    local row="$1"
    if [[ "$row" =~ \[([^]]+)\]\( ]]; then
        printf '%s\n' "${BASH_REMATCH[1]}"
        return 0
    fi
    return 1
}

# _row_version <row> — Version cell (column 3 of 5), trimmed.
_row_version() {
    local row="$1" ver
    ver="$(awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $4); print $4}' <<<"$row")"
    printf '%s\n' "$ver"
}

# _row_status <row> — Status cell, trimmed.
_row_status() {
    local row="$1" st
    st="$(awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $5); print $5}' <<<"$row")"
    printf '%s\n' "$st"
}

# _row_prefer <ours_row> <theirs_row> — print the preferred row for the same id.
_row_prefer() {
    local ours="$1" theirs="$2"
    local ov tv os ts
    ov="$(_row_version "$ours")"
    tv="$(_row_version "$theirs")"
    os="$(_row_status "$ours")"
    ts="$(_row_status "$theirs")"
    local o_sem=false t_sem=false
    [[ "$ov" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && o_sem=true
    [[ "$tv" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && t_sem=true
    local o_done=false t_done=false
    [[ "$os" == "complete" && $o_sem == true ]] && o_done=true
    [[ "$ts" == "complete" && $t_sem == true ]] && t_done=true

    if $o_done && ! $t_done; then
        printf '%s\n' "$ours"
        return 0
    fi
    if $t_done && ! $o_done; then
        printf '%s\n' "$theirs"
        return 0
    fi
    if $o_done && $t_done; then
        # Higher semver wins; tie → ours.
        if [[ "$(printf '%s\n%s\n' "$ov" "$tv" | sort -V | tail -1)" == "$tv" && "$ov" != "$tv" ]]; then
            printf '%s\n' "$theirs"
        else
            printf '%s\n' "$ours"
        fi
        return 0
    fi
    # Neither complete+semver: prefer a complete status, else ours.
    if [[ "$os" == "complete" && "$ts" != "complete" ]]; then
        printf '%s\n' "$ours"
        return 0
    fi
    if [[ "$ts" == "complete" && "$os" != "complete" ]]; then
        printf '%s\n' "$theirs"
        return 0
    fi
    printf '%s\n' "$ours"
}

_mr_parse_args() {
    _MR_OURS=""
    _MR_THEIRS=""
    _MR_OUT=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --ours)
                _MR_OURS="${2:-}"
                shift 2
                ;;
            --theirs)
                _MR_THEIRS="${2:-}"
                shift 2
                ;;
            --out)
                _MR_OUT="${2:-}"
                shift 2
                ;;
            *)
                echo "ERROR: merge-resolve unknown arg '$1'" >&2
                return 1
                ;;
        esac
    done
}

_mr_resolve_paths() {
    if [[ -z "$_MR_OURS" && -z "$_MR_THEIRS" ]]; then
        _MR_OURS="$INDEX"
        _MR_THEIRS="$INDEX"
        [[ -f "$INDEX" ]] || {
            echo "ERROR: merge-resolve: plans/INDEX.md not found" >&2
            return 1
        }
    fi
    [[ -n "$_MR_OURS" && -f "$_MR_OURS" ]] || {
        echo "ERROR: merge-resolve: --ours file required" >&2
        return 1
    }
    [[ -n "$_MR_THEIRS" && -f "$_MR_THEIRS" ]] || {
        echo "ERROR: merge-resolve: --theirs file required" >&2
        return 1
    }
    [[ -n "$_MR_OUT" ]] || _MR_OUT="$INDEX"
}

_mr_find_id() {
    local needle="$1" j
    for ((j = 0; j < ${#_MR_IDS[@]}; j++)); do
        if [[ "${_MR_IDS[$j]}" == "$needle" ]]; then
            printf '%s\n' "$j"
            return 0
        fi
    done
    return 1
}

_mr_ingest() {
    local file="$1" prefer="$2"
    local line id i
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        id="$(_row_plan_id "$line")" || continue
        if i="$(_mr_find_id "$id")"; then
            if [[ "$prefer" == "1" ]]; then
                _MR_ROWS[$i]="$(_row_prefer "${_MR_ROWS[$i]}" "$line")"
            fi
        else
            _MR_IDS+=("$id")
            _MR_ROWS+=("$line")
        fi
    done < <(_extract_index_rows "$file")
}

_mr_sort_idx() {
    _MR_SORTED=()
    local oi si j inserted
    for ((oi = 0; oi < ${#_MR_IDS[@]}; oi++)); do
        inserted=false
        for ((j = 0; j < ${#_MR_SORTED[@]}; j++)); do
            si="${_MR_SORTED[$j]}"
            if entry_lt "${_MR_IDS[$oi]}" "${_MR_IDS[$si]}"; then
                _MR_SORTED=("${_MR_SORTED[@]:0:j}" "$oi" "${_MR_SORTED[@]:j}")
                inserted=true
                break
            fi
        done
        $inserted || _MR_SORTED+=("$oi")
    done
}

_mr_write() {
    local tmp store_n file_n j
    tmp=$(mktemp)
    read -r store_n file_n < <(_read_counts_for_banner)
    {
        printf '# InductiveKeyPath — Plans Index\n\n'
        # shellcheck disable=SC2016
        printf '> Hybrid INDEX ledger (partial or empty `kind:plan` store: %s bug(s) vs %s schedulable plan file(s)).\n' \
            "$store_n" "$file_n"
        # shellcheck disable=SC2016
        printf '> Edit rows only via `plan-index.sh` (`add` / `set-row` / `complete` / `merge-resolve`); resolve conflicts with merge-resolve / row union.\n'
        printf '> Do not whole-file-regenerate from an incomplete store.\n\n'
        printf '| Plan | Title | Version | Status | Tag |\n'
        printf '|---|---|---|---|---|\n'
        for j in "${_MR_SORTED[@]}"; do
            printf '%s\n' "${_MR_ROWS[$j]}"
        done
    } >"$tmp"
    mv "$tmp" "$_MR_OUT"
    echo "merge-resolve: wrote ${#_MR_IDS[@]} row(s) to $_MR_OUT"
}

do_merge_resolve() {
    _mr_parse_args "$@" || return 1
    _mr_resolve_paths || return 1
    _MR_IDS=()
    _MR_ROWS=()
    _mr_ingest "$_MR_OURS" 0
    _mr_ingest "$_MR_THEIRS" 1
    _mr_sort_idx
    _mr_write
}
