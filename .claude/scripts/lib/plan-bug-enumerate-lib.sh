#!/usr/bin/env bash
# plan-bug-enumerate-lib.sh — sourceable _enumerate_fast helpers.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_BUG_ENUMERATE_LIB_SOURCED:-}" ]] && return 0
_PLAN_BUG_ENUMERATE_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-bug-enumerate-lib.sh" || {
    unset _PLAN_BUG_ENUMERATE_LIB_SOURCED
    return 1
}

_enum_collect_heads() {
    bug_ids=()
    head_shas=()
    local refname sha
    while IFS=' ' read -r refname sha; do
        bug_ids+=("${refname#refs/bugs/}")
        head_shas+=("$sha")
    done < <(git for-each-ref --format='%(refname) %(objectname)' 'refs/bugs/*')
}

_enum_walk_chains() {
    pairs=()
    local -a cur_shas=("${head_shas[@]}")
    local -a cur_bugs=("${bug_ids[@]}")
    local -a ops_lines parent_lines next_shas next_bugs
    local i ops_line parent_line
    while ((${#cur_shas[@]} > 0)); do
        ops_lines=()
        mapfile -t ops_lines < <(
            printf '%s:ops\n' "${cur_shas[@]}" |
                git cat-file --batch-check='%(objectname) %(objecttype)' 2>/dev/null
        )
        parent_lines=()
        mapfile -t parent_lines < <(
            printf '%s^1\n' "${cur_shas[@]}" |
                git cat-file --batch-check='%(objectname) %(objecttype)' 2>/dev/null
        )
        next_shas=()
        next_bugs=()
        for i in "${!cur_shas[@]}"; do
            ops_line="${ops_lines[$i]:-}"
            [[ "$ops_line" != *" missing" && -n "$ops_line" ]] &&
                pairs+=("${cur_bugs[$i]}"$'\t'"${ops_line%% *}")
            parent_line="${parent_lines[$i]:-}"
            [[ "$parent_line" != *" missing" && -n "$parent_line" ]] && {
                next_shas+=("${parent_line%% *}")
                next_bugs+=("${cur_bugs[$i]}")
            }
        done
        cur_shas=("${next_shas[@]+"${next_shas[@]}"}")
        cur_bugs=("${next_bugs[@]+"${next_bugs[@]}"}")
    done
}

_enum_read_blobs() {
    local -a blob_shas=()
    local pair i=0 sha type size content bug_id
    for pair in "${pairs[@]}"; do
        blob_shas+=("${pair##*$'\t'}")
    done
    tmpfile=$(mktemp /tmp/enum-ops.XXXXXX.ndjson)
    while LC_ALL=C IFS=' ' read -r sha type size; do
        if [[ "$type" != "blob" ]]; then
            LC_ALL=C IFS= read -r -N "$((size + 1))" _ 2>/dev/null || true
            i=$((i + 1))
            continue
        fi
        content=""
        LC_ALL=C IFS= read -r -N "$((size + 1))" content 2>/dev/null || true
        content="${content%$'\n'}"
        bug_id="${pairs[$i]%%$'\t'*}"
        printf '{"bug":"%s","d":%s}\n' "$bug_id" "$content" >>"$tmpfile"
        i=$((i + 1))
    done < <(printf '%s\n' "${blob_shas[@]}" | git cat-file --batch 2>/dev/null)
}

_enum_emit_tsv() {
    local kind="$1" status_filter="$2" label="$3"
    jq -rs --arg kind "$kind" --arg status "$status_filter" --arg label "$label" '
      group_by(.bug) |
      map({
        bug:     .[0].bug,
        ops:     (map(.d.ops // []) | add // [])
      }) |
      map({
        bug:     .bug,
        title:   (.ops | map(select(.type==1)) | last | .title // ""),
        status:  (.ops | map(select(.type==4))
                  | if length > 0
                    then (.[0].status | if . == 2 then "closed" else "open" end)
                    else "open" end),
        labels:  (.ops | reverse | map(select(.type==5))
                  | reduce .[] as $l ([]; . + ($l.added // []) - ($l.removed // [])) | sort),
        is_plan: (.ops | map(select(.type==5)) | map(.added // []) | flatten | any(. == "kind:plan")),
        is_bug:  (.ops | map(select(.type==5)) | map(.added // []) | flatten | any(. == "kind:bug"))
      }) |
      if $kind == ""       then .
      elif $kind == "plan" then map(select(.is_plan))
      else                      map(select(.is_bug)) end |
      if $status == "all"     then .
      elif $status == "closed" then map(select(.status == "closed"))
      else                          map(select(.status == "open")) end |
      if $label == "" then .
      else map(select(.labels | any(. == $label))) end |
      .[] |
      "\(.bug)\t\(.status)\t\(.labels | join(","))\t\(.title)"
    ' "$tmpfile" | LC_ALL=C sort -t$'\t' -k1,1
}

_enum_strict_pass() {
    local violations line
    violations=$(jq -rs '
      group_by(.bug) |
      map({
        bug:     .[0].bug,
        is_plan: (map(.d.ops // []) | add // [] | map(select(.type==5)) | map(.added // []) | flatten | any(. == "kind:plan")),
        is_bug:  (map(.d.ops // []) | add // [] | map(select(.type==5)) | map(.added // []) | flatten | any(. == "kind:bug"))
      }) |
      map(select((.is_plan == false and .is_bug == false) or (.is_plan and .is_bug))) |
      .[] |
      if (.is_plan and .is_bug)
      then "\(.bug) (both kind:plan and kind:bug)"
      else "\(.bug) (no kind: discriminator)"
      end
    ' "$tmpfile" 2>/dev/null || true)
    if [[ -n "$violations" ]]; then
        while IFS= read -r line; do
            echo "DELINEATION-VIOLATION=${line}" >&2
        done <<<"$violations"
        return 2
    fi
    return 0
}

_enumerate_fast() {
    local kind="${1:-}" status_filter="${2:-open}" label="${3:-}" strict="${4:-false}"
    _enum_collect_heads
    ((${#bug_ids[@]} > 0)) || return 0
    _enum_walk_chains
    ((${#pairs[@]} > 0)) || return 0
    _enum_read_blobs
    # shellcheck disable=SC2064
    trap "rm -f '$tmpfile'" RETURN EXIT
    _enum_emit_tsv "$kind" "$status_filter" "$label"
    if [[ "$strict" == true ]]; then
        _enum_strict_pass
        return $?
    fi
    return 0
}
