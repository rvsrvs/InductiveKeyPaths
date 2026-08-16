#!/usr/bin/env bash
# when: you need to mutate a phase's status/body or stamp a plan-bug's land state AND have
#   plans/<slug>.md reflect it immediately — any caller that would otherwise run plan-bug.sh
#   then a separate plan-project.sh call can get the ordering wrong (skip the reproject,
#   reproject before the write lands, or leave the file stale after a failed write).
# usage: plan-sync-and-project.sh <phase-add|phase-status|land|finish-land> <plan-bug.sh args...>
# portability: any
# approved: yes
# plan-sync-and-project.sh — collapses the "write to git-bug, then reproject" two-step
# sequence into one call (bug cdc688b item 6).
#
# plans/<slug>.md is a generated projection of the kind:plan git-bug graph (Decision D6):
# after any write that changes what the projection would render (a phase's body/status,
# or the plan's landed:/close state), plans/<slug>.md must be regenerated or it goes stale
# until someone remembers to run plan-project.sh by hand (the exact class of bug this repairs
# — phase-ledger's own documented "flip the label, then reproject" two commands were the
# original two-step sequence).
#
# Wraps exactly the plan-bug.sh subcommands that take --plan <id> and change projected
# content: phase-add, phase-status, land, finish-land. `new` is deliberately NOT wrapped —
# creating a brand-new plan-bug is plan-create's own first-time-authoring path (the plan-bug.sh
# `new` call and the initial plans/<slug>.md are both authored by that skill in the same flow;
# collapsing them here would fight that ownership, and see the block-plan-file-edit.sh
# PreToolUse hook for how first-time authoring is already handled).
#
# Usage
# -----
#   plan-sync-and-project.sh phase-add    --plan <id> --node <node> [--deps ...] --body-file <f>
#   plan-sync-and-project.sh phase-status --plan <id> --node <node> --state <state>
#   plan-sync-and-project.sh land         --plan <id> [--max-retries <n>]
#   plan-sync-and-project.sh finish-land  --plan <id> --version <X.Y.Z>
#
# Every argument after the subcommand is forwarded to plan-bug.sh verbatim; --plan <id> is
# also read out of that argument list (not re-specified) to know which plan to reproject.
# If the plan-bug.sh call fails, this script exits with the same non-zero status and does NOT
# reproject (a failed write must never be masked by a stale-but-present regeneration).
#
# Exit: 0 on a successful write + reproject; the underlying plan-bug.sh's exit code on a
#       write failure; 1 on a usage error.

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

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PLAN_BUG="$DIR/plan-bug.sh"
readonly PROJECT="$DIR/plan-project.sh"

die() {
    echo "plan-sync-and-project: error: $*" >&2
    exit 1
}

sub="${1:-}"
case "$sub" in
    phase-add | phase-status | land | finish-land) ;;
    new) die "'new' is not wrapped here — plan-create owns first-time plan authoring; run plan-bug.sh new directly" ;;
    "" | -h | --help)
        sed -n '2,7p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'
        exit 1
        ;;
    *) die "unsupported subcommand '$sub' (expected: phase-add|phase-status|land|finish-land)" ;;
esac
shift

# Locate --plan <id> in the forwarded arguments (every wrapped subcommand requires it).
id=""
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    if [[ "${args[$i]}" == "--plan" ]]; then
        id="${args[$((i + 1))]:-}"
        break
    fi
done
[[ -n "$id" ]] || die "$sub requires --plan <id> in its arguments"

rc=0
/opt/homebrew/bin/bash "$PLAN_BUG" "$sub" "${args[@]}" || rc=$?
if ((rc != 0)); then
    exit "$rc"
fi

/opt/homebrew/bin/bash "$PROJECT" plan "$id" >/dev/null
