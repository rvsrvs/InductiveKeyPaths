#!/opt/homebrew/bin/bash
# when: you need a complete, kind-scoped list of git-bug store entries — use instead of
#   `git bug ls` which has a stale bleve index on git-bug 0.10.1.
# usage: plan-bug-enumerate.sh [--kind plan|bug] [--status open|closed|all] [--label <k>] [--strict]
# portability: any
# approved: yes
# plan-bug-enumerate.sh — the RELIABLE, kind-scoped enumeration of the git-bug
# store (Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening,
# Phase 2; bug aaf8251, Decision Log D3/D6).
#
# `git bug ls` (bleve index) is the only fast list view, but on git-bug 0.10.1 it
# is stale/incomplete here — it surfaces only 3 of 135 bugs and `--format json`
# fails on ~19 — while per-ref `git bug bug show` and a direct `refs/bugs/*` scan
# work fine (bug aaf8251). This script IS the fallback the index cannot provide.
#
# Fast path (default). Reads git objects directly — no git-bug process per entry.
# Algorithm: git for-each-ref → level-by-level chain walk with two batch-check calls
# per level → one git cat-file --batch for all blob content → jq --slurp reconstruction.
# Approximately 10× faster than the git-bug-per-bug loop on a store with deep chains.
# LC_ALL=C guards the read -N byte count against multi-byte UTF-8 desync in blob content.
#
# Delineation contract (D6). Plans and real bugs share one `refs/bugs/*` namespace,
# distinguished only by the `kind:plan` / `kind:bug` discriminator label. This
# script makes the two DISJOINT views the invariant: `--kind plan` emits only
# kind:plan bugs and `--kind bug` only kind:bug bugs, so a bug listing can NEVER
# show a plan (and vice versa). A bug carrying neither discriminator, or both, is a
# delineation violation: under `--strict` it is emitted to a warning channel
# (stderr, `DELINEATION-VIOLATION=<id> (<why>)`) so kindless/dual-kind bugs are
# surfaced, not silently mis-filed.
#
# Usage
# -----
#   plan-bug-enumerate.sh [--kind plan|bug] [--status open|closed|all] [--label <k>] [--strict]
#       → emit a stable TSV, one row per matching bug, columns:
#           <id>\t<status>\t<labels-csv>\t<title>
#         sorted by id (deterministic). No header row (machine-readable).
#         --kind plan|bug           restrict to that discriminator (default: all).
#         --status open|closed|all  filter by status (default: open).
#         --label <k>               restrict to bugs carrying the exact label <k>.
#         --strict                  emit `DELINEATION-VIOLATION=<id> (<why>)` to stderr
#                                   for any bug with neither or both discriminators,
#                                   and exit 2 if any violation was seen (rows still print).
#
# Exit: 0 on success; 1 on bad arguments; 2 under --strict when a violation was found.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
    echo "Error: $1" >&2
    exit 1
}

# _enumerate_fast — direct git object reads, ~10× faster than git-bug per-bug reads.
# Walks refs/bugs/* chain levels in batches; reads all ops blobs in one cat-file pass.
# Args: kind status_filter label strict
# Outputs: TSV rows to stdout; DELINEATION-VIOLATION lines to stderr under --strict.
# Returns 2 if any violation was found with --strict, 0 otherwise.
_enumerate_fast() {
    local kind="${1:-}" status_filter="${2:-open}" label="${3:-}" strict="${4:-false}"

    # Phase 1: head commit SHAs for every bug ref
    local -a bug_ids=() head_shas=()
    while IFS=' ' read -r refname sha; do
        bug_ids+=("${refname#refs/bugs/}")
        head_shas+=("$sha")
    done < <(git for-each-ref --format='%(refname) %(objectname)' 'refs/bugs/*')
    (( ${#bug_ids[@]} > 0 )) || return 0

    # Phase 2: level-by-level chain walk — 2 batch-check calls per level (ops + parent).
    # pairs[] = "bug_id TAB blob_sha" in head-to-root order per bug.
    local -a pairs=()
    local -a cur_shas=("${head_shas[@]}")
    local -a cur_bugs=("${bug_ids[@]}")

    while (( ${#cur_shas[@]} > 0 )); do
        local -a ops_lines=()
        mapfile -t ops_lines < <(
            printf '%s:ops\n' "${cur_shas[@]}" |
            git cat-file --batch-check='%(objectname) %(objecttype)' 2>/dev/null
        )
        local -a parent_lines=()
        mapfile -t parent_lines < <(
            printf '%s^1\n' "${cur_shas[@]}" |
            git cat-file --batch-check='%(objectname) %(objecttype)' 2>/dev/null
        )
        local -a next_shas=()
        local -a next_bugs=()
        local i
        for i in "${!cur_shas[@]}"; do
            local ops_line="${ops_lines[$i]:-}"
            [[ "$ops_line" != *" missing" && -n "$ops_line" ]] &&
                pairs+=("${cur_bugs[$i]}"$'\t'"${ops_line%% *}")
            local parent_line="${parent_lines[$i]:-}"
            [[ "$parent_line" != *" missing" && -n "$parent_line" ]] && {
                next_shas+=("${parent_line%% *}")
                next_bugs+=("${cur_bugs[$i]}")
            }
        done
        cur_shas=("${next_shas[@]+"${next_shas[@]}"}")
        cur_bugs=("${next_bugs[@]+"${next_bugs[@]}"}")
    done

    (( ${#pairs[@]} > 0 )) || return 0

    # Phase 3: extract blob SHAs (same order as pairs[])
    local -a blob_shas=()
    local pair
    for pair in "${pairs[@]}"; do
        blob_shas+=("${pair##*$'\t'}")
    done

    # Phase 4: read ALL blob content in ONE git cat-file --batch call.
    # LC_ALL=C: read -N counts bytes (not chars), preventing multi-byte UTF-8 desync.
    local tmpfile
    tmpfile=$(mktemp /tmp/enum-ops.XXXXXX.ndjson)
    # shellcheck disable=SC2064
    trap "rm -f '$tmpfile'" RETURN EXIT

    local i=0
    while LC_ALL=C IFS=' ' read -r sha type size; do
        if [[ "$type" != "blob" ]]; then
            LC_ALL=C IFS= read -r -N "$((size+1))" _ 2>/dev/null || true
            i=$((i+1)); continue
        fi
        local content=""
        LC_ALL=C IFS= read -r -N "$((size+1))" content 2>/dev/null || true
        content="${content%$'\n'}"
        local bug_id="${pairs[$i]%%$'\t'*}"
        printf '{"bug":"%s","d":%s}\n' "$bug_id" "$content" >> "$tmpfile"
        i=$((i+1))
    done < <(printf '%s\n' "${blob_shas[@]}" | git cat-file --batch 2>/dev/null)

    # Phase 5: jq --slurp — group by bug, accumulate ops (newest-first per bug), filter, emit TSV.
    # ops[] order: head commit first → root commit last.
    #   title  = last type==1 op (root CreateOp has the original title)
    #   status = first type==3 op (most recent SetStatusOp); 1=open, 2=closed
    #   labels = reverse (oldest-first) for correct add/remove accumulation, then sorted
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

    # --strict: second pass to detect delineation violations (bugs with neither/both discriminators)
    if [[ "$strict" == true ]]; then
        local violations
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
            done <<< "$violations"
            return 2
        fi
    fi
    return 0
}

cmd_enumerate() {
    local kind="" label="" strict=false status_filter="open"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --kind)   kind="${2:-}"          && shift 2 ;;
            --status) status_filter="${2:-}" && shift 2 ;;
            --label)  label="${2:-}"         && shift 2 ;;
            --strict) strict=true            && shift   ;;
            *) die "enumerate: unknown argument '$1'" ;;
        esac
    done
    case "$kind" in
        "" | plan | bug) ;;
        *) die "enumerate: --kind must be 'plan' or 'bug' (got '$kind')" ;;
    esac
    case "$status_filter" in
        open | closed | all) ;;
        *) die "enumerate: --status must be 'open', 'closed', or 'all' (got '$status_filter')" ;;
    esac

    _enumerate_fast "$kind" "$status_filter" "$label" "$strict"
}

main() {
    case "${1:-}" in
        -h | --help)
            sed -n '2,50p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *) cmd_enumerate "$@" ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
