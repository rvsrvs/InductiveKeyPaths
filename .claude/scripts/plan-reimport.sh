#!/opt/homebrew/bin/bash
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

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"
readonly PLAN_BUG="$DIR/plan-bug.sh"
readonly PLAN_PROJECT="$DIR/plan-project.sh"
readonly LABELS="$DIR/plan-labels.sh"
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091
source "$DIR/lib/gitbug-store-lock.sh"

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
