#!/usr/bin/env bash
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
# run-tests.sh — test entrypoint for the .claude/workflows/ subtree.
#
# SKELETON (git-bug f38d50b — the workflow-testing follow-on plan). Today this
# runner exercises the one workflow test that exists: the blocking parse gate
# (node --check) over every shipped workflow. The future plan fills in logic and
# coverage suites (pure route-helper unit tests, route-contract fixtures) — this
# file is their entrypoint so the wiring (git-commit / CI) does not move later.
#
# Usage: ./run-tests.sh
#   ./run-tests.sh --dry-run
#   ./run-tests.sh --fixture <dir>
#
# --dry-run prints the resolved tree and exits without invoking child suites.
# --fixture <dir> aims parse/meta gates at that tree only (no production
# workflow contracts). Default (no flags) is the live repo workflow path.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/run-tests-lib.sh
source "$SCRIPT_DIR/lib/run-tests-lib.sh"
# shellcheck source=lib/run-tests-contracts-lib.sh
source "$SCRIPT_DIR/lib/run-tests-contracts-lib.sh"
# shellcheck source=lib/run-tests-more-lib.sh
source "$SCRIPT_DIR/lib/run-tests-more-lib.sh"

usage() {
    cat <<'EOF'
Usage:
  ./run-tests.sh
  ./run-tests.sh --dry-run
  ./run-tests.sh --fixture <dir>
EOF
}

DRY_RUN=0
FIXTURE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --fixture)
            if [[ $# -lt 2 ]]; then
                echo "run-tests.sh: --fixture requires a directory" >&2
                usage >&2
                exit 1
            fi
            FIXTURE="$2"
            shift 2
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "run-tests.sh: unknown argument: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

if [[ -n "$FIXTURE" && ! -d "$FIXTURE" ]]; then
    echo "run-tests.sh: --fixture is not a directory: $FIXTURE" >&2
    usage >&2
    exit 1
fi

export REPO
REPO="$(git rev-parse --show-toplevel)"

if [[ "$DRY_RUN" -eq 1 ]]; then
    run_tests_dry_run "$FIXTURE"
    exit 0
fi

if [[ -n "$FIXTURE" ]]; then
    run_tests_fixture "$FIXTURE"
    exit 0
fi

run_tests_live
