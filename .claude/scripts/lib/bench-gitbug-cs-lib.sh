#!/usr/bin/env bash
# bench-gitbug-cs-lib.sh — helpers for bench-gitbug-cs.sh.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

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
[[ -n "${_BENCH_GITBUG_CS_LIB_SOURCED:-}" ]] && return 0
_BENCH_GITBUG_CS_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "bench-gitbug-cs-lib.sh" || {
    unset _BENCH_GITBUG_CS_LIB_SOURCED
    return 1
}

percentile() {
    local p="$1"
    awk -v p="$p" '
    NF { a[++n] = $1 + 0 }
    END {
      if (n < 1) { print 0; exit }
      for (i = 1; i <= n; i++)
        for (j = i + 1; j <= n; j++)
          if (a[j] < a[i]) { t = a[i]; a[i] = a[j]; a[j] = t }
      idx = int((p / 100) * (n - 1)) + 1
      if (idx < 1) idx = 1
      if (idx > n) idx = n
      print a[idx]
    }'
}

tmo() {
    if command -v timeout >/dev/null 2>&1; then
        timeout "$TIMEOUT_SECS" "$@"
    elif command -v gtimeout >/dev/null 2>&1; then
        gtimeout "$TIMEOUT_SECS" "$@"
    else
        "$@"
    fi
}

run_one_show() {
    local line_file wait_ms hold_ms rc
    line_file="$(mktemp)"
    GITBUG_CS_TRACE_FILE="$line_file" GITBUG_CS_TRACE=0 \
        with_store_lock git bug bug show "$SAMPLE_ID" >/dev/null 2>&1 && rc=0 || rc=$?
    if [[ -s "$line_file" ]]; then
        wait_ms="$(sed -n 's/.*"wait_ms":\([0-9]*\).*/\1/p' "$line_file" | tail -1)"
        hold_ms="$(sed -n 's/.*"hold_ms":\([0-9]*\).*/\1/p' "$line_file" | tail -1)"
    else
        wait_ms=0
        hold_ms=0
    fi
    rm -f "$line_file"
    printf '%s %s %s\n' "${wait_ms:-0}" "${hold_ms:-0}" "$rc"
}

bench_usage() {
    cat <<'EOF' >&2
usage: bench-gitbug-cs.sh [--iters N] [--multi M] [--timeout SECS] [--trace-file PATH]
       bench-gitbug-cs.sh --parallel [--workers N] [--ops K] [--timeout SECS] [--trace-file PATH]

Measure with_store_lock wait/hold for git bug bug show (p50/p95) and probe
same-process multi-op hang vs fresh-process multi-op.

--parallel runs N workers × K concurrent single-op locked shows; reports hang /
timeout / lock-error counts (green only when hang=0).
EOF
}

bench_parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --iters)
                ITERS="${2:?}"
                shift 2
                ;;
            --multi)
                MULTI="${2:?}"
                shift 2
                ;;
            --timeout)
                TIMEOUT_SECS="${2:?}"
                shift 2
                ;;
            --trace-file)
                export TRACE_FILE="${2:?}"
                shift 2
                ;;
            --parallel)
                export PARALLEL=1
                shift
                ;;
            --workers)
                WORKERS="${2:?}"
                shift 2
                ;;
            --ops)
                OPS="${2:?}"
                shift 2
                ;;
            -h | --help)
                bench_usage
                return 2
                ;;
            *)
                echo "${PROG_NAME}: unknown argument: $1" >&2
                bench_usage
                return 1
                ;;
        esac
    done
}

bench_validate_ints() {
    [[ "$ITERS" =~ ^[1-9][0-9]*$ ]] || {
        echo "${PROG_NAME}: --iters must be a positive integer" >&2
        return 1
    }
    [[ "$MULTI" =~ ^[1-9][0-9]*$ ]] || {
        echo "${PROG_NAME}: --multi must be a positive integer" >&2
        return 1
    }
    [[ "$WORKERS" =~ ^[1-9][0-9]*$ ]] || {
        echo "${PROG_NAME}: --workers must be a positive integer" >&2
        return 1
    }
    [[ "$OPS" =~ ^[1-9][0-9]*$ ]] || {
        echo "${PROG_NAME}: --ops must be a positive integer" >&2
        return 1
    }
}

bench_pick_sample() {
    SAMPLE_ID=""
    while IFS= read -r ref; do
        [[ -n "$ref" ]] || continue
        SAMPLE_ID="${ref##*/}"
        break
    done < <(git for-each-ref --format='%(refname)' refs/bugs 2>/dev/null)
    [[ -n "$SAMPLE_ID" ]] || {
        echo "${PROG_NAME}: no refs/bugs/* — empty store, cannot bench show" >&2
        return 1
    }
}
