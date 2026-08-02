#!/opt/homebrew/bin/bash
# when: a create / plan-review Ready / implement preflight / land path must fail-closed
#   unless a date-slug plan resolves SOURCE=gitbug with a non-empty PLAN_BUG_ID — one
#   shared gate so skills never re-implement resolve greps (hard-gate plan D2).
# usage: plan-assert-gitbug.sh [--allow-file] <plan-label>
# approved: yes
# plan-assert-gitbug.sh — fail-closed hard-gate for plan-tracking SOURCE=gitbug
# (Plan 2026-08-02-hard-gate-new-plans-into-git-bug-store, Phase 1).
#
# Read-only: evals plan-resolve.sh only; never writes the store.
#
# Exit codes:
#   0  — SOURCE=gitbug and PLAN_BUG_ID non-empty (or --allow-file with SOURCE=file)
#   1  — malformed label / resolve failure / bad usage
#   2  — SOURCE=file or empty PLAN_BUG_ID (hard-gate failure; not allowed without
#        --allow-file)
#
# --allow-file: exit 0 when SOURCE=file (tests / intentional legacy repair only).
# Production skills (plan-create, plan-review Ready, implement preflight) must not
# pass --allow-file.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly RESOLVE="$DIR/plan-resolve.sh"

ALLOW_FILE=0
LABEL=""

usage() {
    echo "Usage: plan-assert-gitbug.sh [--allow-file] <plan-label>" >&2
    echo "  exit 0  SOURCE=gitbug + non-empty PLAN_BUG_ID" >&2
    echo "  exit 1  malformed label / resolve failure / bad usage" >&2
    echo "  exit 2  SOURCE=file or empty PLAN_BUG_ID (hard-gate failure)" >&2
    echo "  --allow-file  exit 0 on SOURCE=file (tests/repair only)" >&2
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --allow-file)
            ALLOW_FILE=1
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        --)
            shift
            break
            ;;
        -*)
            echo "Error: unknown option: $1" >&2
            usage
            exit 1
            ;;
        *)
            if [[ -n "$LABEL" ]]; then
                echo "Error: unexpected argument: $1" >&2
                usage
                exit 1
            fi
            LABEL="$1"
            shift
            ;;
    esac
done

if [[ -z "$LABEL" ]]; then
    usage
    exit 1
fi

# plan-resolve.sh prints PLAN=/PLAN_FILE=/SOURCE=/PLAN_BUG_ID= on stdout.
# Capture then eval so a non-zero resolve does not abort under set -e before we
# map it to exit 1.
resolve_out=""
resolve_rc=0
resolve_out="$("$RESOLVE" "$LABEL" 2>/dev/null)" || resolve_rc=$?
if [[ "$resolve_rc" -ne 0 ]]; then
    echo "Error: plan-resolve failed for label '${LABEL}' (exit ${resolve_rc})" >&2
    exit 1
fi

# KEY=value lines from plan-resolve; safe to eval in this process.
eval "$resolve_out"

SOURCE="${SOURCE:-}"
PLAN_BUG_ID="${PLAN_BUG_ID:-}"

if [[ "$SOURCE" == gitbug && -n "$PLAN_BUG_ID" ]]; then
    exit 0
fi

if [[ "$ALLOW_FILE" -eq 1 && "$SOURCE" == file ]]; then
    exit 0
fi

if [[ "$SOURCE" != gitbug || -z "$PLAN_BUG_ID" ]]; then
    echo "Error: hard-gate failure for '${LABEL}': SOURCE=${SOURCE:-?} PLAN_BUG_ID=${PLAN_BUG_ID:-<empty>} (want SOURCE=gitbug + non-empty PLAN_BUG_ID)" >&2
    exit 2
fi

# Unreachable defensive default
echo "Error: unexpected resolve state for '${LABEL}'" >&2
exit 1
