#!/usr/bin/env bash
# when: you need to measure git-bug critical-section wait/hold times (p50/p95) and
#   detect same-process multi-op wedges so store-access scripts can keep each
#   with_store_lock to one short CLI; or run --parallel workers to stress serialization.
# usage: bench-gitbug-cs.sh [--iters N] [--multi M] [--timeout SECS] [--trace-file PATH]
#   | bench-gitbug-cs.sh --parallel [--workers N] [--ops K] [--timeout SECS] [--trace-file PATH]
# portability: any
# approved: yes
#
# Benchmarks the with_store_lock + git-bug CLI critical section on the live store:
#
#   1) single-op: N independent with_store_lock `git bug bug show <id>` (fresh
#      lock acquire/release each time) — reports wait_ms / hold_ms p50/p95
#   2) multi-same-process: one bash process runs M shows under ONE outer
#      with_store_lock (anti-pattern) with a per-op timeout — reports hang index
#   3) multi-fresh-process: M separate processes each do one locked show
#   4) --parallel: N workers × K single-op locked shows concurrently; reports
#      max/p95 wait+hold, timeout / lock-error / hang counts (hang must be 0)
#
# Prep (ref scan, pick id) is outside the lock. Result handling is outside the
# lock. Optional GITBUG_CS_TRACE_FILE captures every with_store_lock line.
#
# Exit: 0 when the bench completes with hang=0 (parallel) or always (serial);
# 2 if git-bug / store unavailable; 1 on bad args or parallel hang/timeout failure.
# Serial multi-same hang is diagnostic only (does not fail).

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
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK
# shellcheck source-path=SCRIPTDIR source=lib/bench-gitbug-cs-lib.sh
source "$DIR/lib/bench-gitbug-cs-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/bench-gitbug-cs-run-lib.sh
source "$DIR/lib/bench-gitbug-cs-run-lib.sh"

export PROG_NAME="bench-gitbug-cs"
export ITERS=20
export MULTI=10
export TIMEOUT_SECS=30
export TRACE_FILE=""
export PARALLEL=0
export WORKERS=4
export OPS=5

parse_rc=0
bench_parse_args "$@" || parse_rc=$?
if [[ "$parse_rc" -eq 2 ]]; then
    exit 0
fi
if [[ "$parse_rc" -ne 0 ]]; then
    exit 1
fi
bench_validate_ints || exit 1

command -v git-bug >/dev/null 2>&1 || command -v git >/dev/null 2>&1 || {
    echo "${PROG_NAME}: git/git-bug not available" >&2
    exit 2
}
git bug version >/dev/null 2>&1 || {
    echo "${PROG_NAME}: git bug version failed" >&2
    exit 2
}

export REPO
REPO="$(git rev-parse --show-toplevel 2>/dev/null || true)"
[[ -n "$REPO" ]] || {
    echo "${PROG_NAME}: not in a git repository" >&2
    exit 2
}

export SAMPLE_ID
bench_pick_sample || exit 2

if [[ -n "$TRACE_FILE" ]]; then
    : >"$TRACE_FILE"
    export GITBUG_CS_TRACE_FILE="$TRACE_FILE"
    export GITBUG_CS_TRACE=1
fi

echo "${PROG_NAME}: sample_id=${SAMPLE_ID:0:12}… iters=${ITERS} multi=${MULTI} timeout=${TIMEOUT_SECS}s parallel=${PARALLEL} workers=${WORKERS} ops=${OPS}"
echo "${PROG_NAME}: pattern = prep outside lock → flock → one CLI → unlock → handle result"

if [[ "$PARALLEL" -eq 1 ]]; then
    bench_run_parallel || exit 1
    exit 0
fi
bench_run_serial
exit 0
