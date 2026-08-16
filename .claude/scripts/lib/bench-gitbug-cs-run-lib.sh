#!/usr/bin/env bash
# bench-gitbug-cs-run-lib.sh — parallel and serial bench modes.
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
[[ -n "${_BENCH_GITBUG_CS_RUN_LIB_SOURCED:-}" ]] && return 0
_BENCH_GITBUG_CS_RUN_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "bench-gitbug-cs-run-lib.sh" || {
    unset _BENCH_GITBUG_CS_RUN_LIB_SOURCED
    return 1
}

bench_worker() {
    local w="$1" k=0 rc=0 line_file
    while ((k < OPS)); do
        k=$((k + 1))
        line_file="$(mktemp)"
        if tmo env GITBUG_CS_TRACE_FILE="$line_file" GITBUG_CS_TRACE=0 \
            /opt/homebrew/bin/bash -c "
          source '$HARNESS_LIB_GITBUG_STORE_LOCK'
          with_store_lock git bug bug show '$SAMPLE_ID' >/dev/null
        "; then
            if [[ -s "$line_file" ]]; then
                cat "$line_file" >>"$parallel_trace"
            fi
            rm -f "$line_file"
        else
            rc=$?
            rm -f "$line_file"
            if [[ "$rc" -eq 124 ]]; then
                echo timeout >"$status_dir/w${w}_op${k}"
            else
                echo lock_or_fail >"$status_dir/w${w}_op${k}"
            fi
            return "$rc"
        fi
    done
    echo ok >"$status_dir/w${w}_done"
    return 0
}

bench_parallel_summarize() {
    local hang timeout_count lock_err done_n
    local waits=() holds=() line w h
    local w50=0 w95=0 h50=0 h95=0 wmax=0 hmax=0
    done_n="$(find "$status_dir" -name 'w*_done' 2>/dev/null | wc -l | tr -d ' ')"
    timeout_count="$(find "$status_dir" -type f -exec grep -l '^timeout$' {} \; 2>/dev/null | wc -l | tr -d ' ')"
    lock_err="$(find "$status_dir" -type f -exec grep -l '^lock_or_fail$' {} \; 2>/dev/null | wc -l | tr -d ' ')"
    hang=$((WORKERS - done_n - timeout_count))
    if ((hang < 0)); then hang=0; fi
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        w="$(printf '%s' "$line" | sed -n 's/.*"wait_ms":\([0-9]*\).*/\1/p')"
        h="$(printf '%s' "$line" | sed -n 's/.*"hold_ms":\([0-9]*\).*/\1/p')"
        waits+=("${w:-0}")
        holds+=("${h:-0}")
    done <"$parallel_trace"
    if ((${#waits[@]} > 0)); then
        w50="$(printf '%s\n' "${waits[@]}" | percentile 50)"
        w95="$(printf '%s\n' "${waits[@]}" | percentile 95)"
        h50="$(printf '%s\n' "${holds[@]}" | percentile 50)"
        h95="$(printf '%s\n' "${holds[@]}" | percentile 95)"
        wmax="$(printf '%s\n' "${waits[@]}" | awk 'BEGIN{m=0} {if($1+0>m)m=$1+0} END{print m}')"
        hmax="$(printf '%s\n' "${holds[@]}" | awk 'BEGIN{m=0} {if($1+0>m)m=$1+0} END{print m}')"
    fi
    echo "parallel summary: workers_ok=${done_n}/${WORKERS} samples=${#waits[@]}"
    echo "  wait_ms  p50=${w50} p95=${w95} max=${wmax}"
    echo "  hold_ms  p50=${h50} p95=${h95} max=${hmax}"
    echo "  timeout_count=${timeout_count} lock_error_count=${lock_err} hang_count=${hang}"
    if [[ -n "$TRACE_FILE" ]]; then
        echo "  trace file: $TRACE_FILE ($(wc -l <"$parallel_trace" | tr -d ' ') lines)"
    fi
    _bench_hang="$hang"
}

bench_run_parallel() {
    local work_dir pids=() w=0 pid
    echo
    echo "=== parallel (workers=${WORKERS} ops=${OPS}): concurrent single-op locked shows ==="
    work_dir="$(mktemp -d)"
    status_dir="$work_dir/status"
    mkdir -p "$status_dir"
    parallel_trace="${TRACE_FILE:-$work_dir/trace.jsonl}"
    : >"$parallel_trace"
    while ((w < WORKERS)); do
        w=$((w + 1))
        bench_worker "$w" &
        pids+=("$!")
    done
    for pid in "${pids[@]}"; do
        wait "$pid" || true
    done
    bench_parallel_summarize
    rm -rf "$work_dir"
    if ((_bench_hang > 0)); then
        echo "${PROG_NAME}: FAIL hang_count=${_bench_hang} (must be 0)" >&2
        return 1
    fi
    echo "${PROG_NAME}: parallel PASS (hang=0)"
    return 0
}

bench_run_serial() {
    local waits=() holds=() oks=0 fails=0 i=0 w h r
    echo
    echo "=== single-op (N=${ITERS}): one with_store_lock per git bug bug show ==="
    while ((i < ITERS)); do
        i=$((i + 1))
        # shellcheck disable=SC2207
        read -r w h r <<<"$(run_one_show)"
        waits+=("$w")
        holds+=("$h")
        if [[ "$r" -eq 0 ]]; then
            oks=$((oks + 1))
        else
            fails=$((fails + 1))
        fi
        printf '  [%02d] wait_ms=%s hold_ms=%s rc=%s\n' "$i" "$w" "$h" "$r"
    done
    echo "single-op summary: ok=${oks} fail=${fails}"
    echo "  wait_ms  p50=$(printf '%s\n' "${waits[@]}" | percentile 50) p95=$(printf '%s\n' "${waits[@]}" | percentile 95)"
    echo "  hold_ms  p50=$(printf '%s\n' "${holds[@]}" | percentile 50) p95=$(printf '%s\n' "${holds[@]}" | percentile 95)   ← CLI duration under flock (target: low seconds)"
    bench_run_multi_same
    bench_run_multi_fresh
    echo
    echo "=== interpretation ==="
    echo "• hold_ms is time inside flock for one CLI — if large, git-bug itself is slow (cache rebuild?)."
    echo "• wait_ms is time blocked on plan-bug-store.lock — other worktrees/agents holding CS."
    echo "• Prefer multi-fresh-process over multi-same-process for campaigns."
    echo "• Enable always-on sampling: GITBUG_CS_TRACE=1 or GITBUG_CS_TRACE_FILE=…/gitbug-cs.jsonl"
    if [[ -n "$TRACE_FILE" ]]; then
        echo "• trace file: $TRACE_FILE ($(wc -l <"$TRACE_FILE" | tr -d ' ') lines)"
    fi
}

_multi_same() {
    local j=0
    while ((j < MULTI)); do
        j=$((j + 1))
        if ! tmo git bug bug show "$SAMPLE_ID" >/dev/null 2>&1; then
            echo "HANG_OR_FAIL at op=${j}" >&2
            return 1
        fi
        echo "ok op=${j}" >&2
    done
    return 0
}

bench_run_multi_same() {
    local t0 t1 same_rc same_ms
    echo
    echo "=== multi-same-process (M=${MULTI}): ONE with_store_lock wrapping M shows (anti-pattern) ==="
    t0="${EPOCHREALTIME}"
    if with_store_lock _multi_same; then
        same_rc=0
    else
        same_rc=$?
    fi
    t1="${EPOCHREALTIME}"
    same_ms="$(_gitbug_cs_ms "$t0" "$t1")"
    if [[ "$same_rc" -eq 0 ]]; then
        echo "multi-same-process: completed M=${MULTI} in ${same_ms}ms (no hang under timeout=${TIMEOUT_SECS}s)"
    else
        echo "multi-same-process: FAILED/HUNG rc=${same_rc} after ${same_ms}ms (timeout=${TIMEOUT_SECS}s) — avoid this pattern"
    fi
}

bench_run_multi_fresh() {
    local fresh_ok=0 fresh_fail=0 j=0 t0 t1 fresh_ms
    echo
    echo "=== multi-fresh-process (M=${MULTI}): M processes × one locked show each ==="
    t0="${EPOCHREALTIME}"
    while ((j < MULTI)); do
        j=$((j + 1))
        if tmo /opt/homebrew/bin/bash -c "
    source '$HARNESS_LIB_GITBUG_STORE_LOCK'
    with_store_lock git bug bug show '$SAMPLE_ID' >/dev/null
  "; then
            fresh_ok=$((fresh_ok + 1))
            printf '  [%02d] ok\n' "$j"
        else
            fresh_fail=$((fresh_fail + 1))
            printf '  [%02d] FAIL rc=?\n' "$j"
        fi
    done
    t1="${EPOCHREALTIME}"
    fresh_ms="$(_gitbug_cs_ms "$t0" "$t1")"
    echo "multi-fresh-process: ok=${fresh_ok} fail=${fresh_fail} total_ms=${fresh_ms}"
}
