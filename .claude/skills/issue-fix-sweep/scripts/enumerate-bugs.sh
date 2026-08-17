#!/opt/homebrew/bin/bash
# when: an issue-fix-sweep turn needs a fresh P0→P3 list of tagged open kind:bug entries
# usage: enumerate-bugs.sh [--priority P0|P1|P2|P3] [--enumerator PATH]
# approved: no
set -euo pipefail
# Top-level: print TOTAL/UNTAGGED then id<TAB>priority for tagged open bugs.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    cat <<'EOF'
Usage: enumerate-bugs.sh [--priority P0|P1|P2|P3] [--enumerator PATH]

Print a machine-readable open-bug list for the issue-fix-sweep loop:

  TOTAL<TAB><n>       all open kind:bug entries (tagged + untagged)
  UNTAGGED<TAB><n>    open kind:bug entries with no priority:P* label
  <id><TAB><P0-P3>    one line per tagged bug, sorted P0 then P1 then P2 then P3

--priority keeps only that tier in the data lines; TOTAL and UNTAGGED stay unfiltered.
--enumerator overrides the default plan-bug-enumerate.sh (tests inject a stub).

Default enumerator is the shared script three levels above this file
(.claude/scripts/plan-bug-enumerate.sh), located via BASH_SOURCE.
EOF
}

PRIORITY=""
ENUMERATOR=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --help | -h)
            usage
            exit 0
            ;;
        --priority)
            PRIORITY="${2:?ERROR: --priority requires P0, P1, P2, or P3}"
            shift 2
            case "$PRIORITY" in
                P0 | P1 | P2 | P3) ;;
                *)
                    echo "ERROR: --priority must be P0, P1, P2, or P3 (got '$PRIORITY')" >&2
                    exit 2
                    ;;
            esac
            ;;
        --enumerator)
            ENUMERATOR="${2:?ERROR: --enumerator requires a path}"
            shift 2
            ;;
        --*)
            echo "ERROR: unknown option $1" >&2
            usage >&2
            exit 2
            ;;
        *)
            echo "ERROR: unexpected argument $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ -z "$ENUMERATOR" ]]; then
    ENUMERATOR="$(cd "${SCRIPT_DIR}/../../../scripts" && pwd)/plan-bug-enumerate.sh"
fi

if [[ ! -f "$ENUMERATOR" ]]; then
    echo "ERROR: enumerator not found: $ENUMERATOR" >&2
    exit 1
fi

total=0
untagged=0
declare -a p0_ids=() p1_ids=() p2_ids=() p3_ids=()

while IFS=$'\t' read -r id _status labels _title || [[ -n "${id:-}" ]]; do
    [[ -z "${id:-}" ]] && continue
    total=$((total + 1))
    pri=""
    if [[ "${labels}" =~ priority:(P[0-3]) ]]; then
        pri="${BASH_REMATCH[1]}"
    fi
    if [[ -z "$pri" ]]; then
        untagged=$((untagged + 1))
        continue
    fi
    if [[ -n "$PRIORITY" && "$PRIORITY" != "$pri" ]]; then
        continue
    fi
    case "$pri" in
        P0) p0_ids+=("$id") ;;
        P1) p1_ids+=("$id") ;;
        P2) p2_ids+=("$id") ;;
        P3) p3_ids+=("$id") ;;
    esac
done < <(/opt/homebrew/bin/bash "$ENUMERATOR" --kind bug)

printf 'TOTAL\t%d\n' "$total"
printf 'UNTAGGED\t%d\n' "$untagged"

emit_tier() {
    local pri="$1"
    shift
    local id
    for id in "$@"; do
        printf '%s\t%s\n' "$id" "$pri"
    done
}

emit_tier P0 "${p0_ids[@]+"${p0_ids[@]}"}"
emit_tier P1 "${p1_ids[@]+"${p1_ids[@]}"}"
emit_tier P2 "${p2_ids[@]+"${p2_ids[@]}"}"
emit_tier P3 "${p3_ids[@]+"${p3_ids[@]}"}"

if [[ "$untagged" -gt 0 ]]; then
    echo "Warning: ${untagged} bug(s) have no priority:P* label and were skipped. Run /issue-triage." >&2
fi
