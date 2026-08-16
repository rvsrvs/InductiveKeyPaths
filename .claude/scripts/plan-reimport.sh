#!/usr/bin/env bash
# plan-reimport.sh — update git-bug from an edited plans/*.md
# when: plan-review (or any manual edit) has modified a plans/*.md projection and
#   git-bug must be brought in sync; without this, plan-project.sh regeneration
#   silently reverts all review edits.
# usage: plan-reimport.sh [--dry-run] [--no-project] --file <plans/x.md>
#   --dry-run     print planned changes; no git-bug writes
#   --no-project  skip post-update plan-project.sh projection pass
#   --file        path to the plan .md (required); slug derived from basename
#
# Idempotency: running twice on the same input is a no-op (comments already
# contain the content; plan-project.sh output is identical).
#
# Handles both plan-create template format (## Phase N — Title) and
# plan-project.sh projection format (## Phase `phase-N` — [marker]).
#
# Trailing content after the last phase's closing "---" (e.g. "## Open
# Questions", "## Implementation History") round-trips too, via its own
# postamble comment (bug 94c176b part a). Plan-level frontmatter lines beyond
# Release:/Landed:/Type: (e.g. Spec:, Depends-on:) do NOT round-trip — they are
# file-only by design (bug 94c176b part b); dropping one is logged, not silent.
# portability: any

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
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"
readonly PLAN_BUG="$DIR/plan-bug.sh"
readonly PLAN_PROJECT="$DIR/plan-project.sh"
readonly LABELS="$DIR/plan-labels.sh"
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

die() {
    echo "plan-reimport: error: $*" >&2
    exit 1
}
log() { echo "plan-reimport: $*" >&2; }

# shellcheck source-path=SCRIPTDIR source=lib/plan-reimport-parse-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-reimport-parse-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-reimport-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-reimport-lib.sh"

dry_run=false
no_project=false
plan_file=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            dry_run=true
            shift
            ;;
        --no-project)
            no_project=true
            shift
            ;;
        --file)
            [[ $# -ge 2 ]] || die "--file requires an argument"
            plan_file="$2"
            shift 2
            ;;
        -h | --help)
            sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'
            exit 0
            ;;
        *) die "unknown argument: $1 (try --help)" ;;
    esac
done
[[ -n "$plan_file" ]] || die "--file is required"
[[ -f "$plan_file" ]] || die "file not found: $plan_file"

reimport_run
