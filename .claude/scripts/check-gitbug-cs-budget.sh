#!/usr/bin/env bash
# when: you need to gate git-bug critical-section wait/hold p95 budgets (on-demand,
#   PR checklist, or after CS changes) against CS JSONL or a short bench run.
# usage: check-gitbug-cs-budget.sh [--jsonl PATH] [--iters N] [--skip-bench]
# portability: any
# approved: yes
#
# Enforces hold/wait p95 ceilings for with_store_lock critical sections
# (Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit, Phase 2).
#
# Defaults (env-overridable; := does not clobber inherited env):
#   GITBUG_CS_HOLD_P95_MAX_MS=500   # p95=98ms measured; 500ms = 5× headroom
#   GITBUG_CS_WAIT_P95_MAX_MS=200   # 200ms correct for single-user/low-contention baseline
#
# Modes:
#   --jsonl PATH   — score existing CS JSONL (from GITBUG_CS_TRACE_FILE)
#   (default)      — run bench-gitbug-cs.sh with --trace-file temp, then score
#   --skip-bench   — require --jsonl; fail if missing
#
# Exit: 0 budgets ok; 1 breach or bad args; 2 git-bug/store unavailable (bench path).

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

readonly PROG_NAME="check-gitbug-cs-budget"
: "${GITBUG_CS_HOLD_P95_MAX_MS:=500}" # p95=98ms measured; 500ms = 5× headroom
: "${GITBUG_CS_WAIT_P95_MAX_MS:=200}" # 200ms correct for single-user/low-contention baseline

JSONL=""
ITERS=10
SKIP_BENCH=0

usage() {
    cat <<'EOF' >&2
usage: check-gitbug-cs-budget.sh [--jsonl PATH] [--iters N] [--skip-bench]

Gate CS hold_ms/wait_ms p95 against GITBUG_CS_HOLD_P95_MAX_MS /
GITBUG_CS_WAIT_P95_MAX_MS (defaults 500 / 200). On-demand + PR checklist —
not mandatory on every git-commit (design bug 8dff2fd).
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
    --jsonl)
        JSONL="${2:?}"
        shift 2
        ;;
    --iters)
        ITERS="${2:?}"
        shift 2
        ;;
    --skip-bench)
        SKIP_BENCH=1
        shift
        ;;
    -h | --help)
        usage
        exit 0
        ;;
    *)
        echo "${PROG_NAME}: unknown argument: $1" >&2
        usage
        exit 1
        ;;
    esac
done

[[ "$ITERS" =~ ^[1-9][0-9]*$ ]] || {
    echo "${PROG_NAME}: --iters must be a positive integer" >&2
    exit 1
}
[[ "$GITBUG_CS_HOLD_P95_MAX_MS" =~ ^[0-9]+$ ]] || {
    echo "${PROG_NAME}: GITBUG_CS_HOLD_P95_MAX_MS must be a non-negative integer" >&2
    exit 1
}
[[ "$GITBUG_CS_WAIT_P95_MAX_MS" =~ ^[0-9]+$ ]] || {
    echo "${PROG_NAME}: GITBUG_CS_WAIT_P95_MAX_MS must be a non-negative integer" >&2
    exit 1
}

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BENCH="$DIR/bench-gitbug-cs.sh"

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

extract_field() {
    local field="$1" file="$2"
    # JSONL: "wait_ms":N  or "hold_ms":N
    sed -n "s/.*\"${field}\":\\([0-9][0-9]*\\).*/\\1/p" "$file"
}

score_jsonl() {
    local file="$1"
    [[ -f "$file" ]] || {
        echo "${PROG_NAME}: JSONL not found: $file" >&2
        return 1
    }
    local n
    n="$(wc -l <"$file" | tr -d ' ')"
    [[ "$n" -ge 1 ]] || {
        echo "${PROG_NAME}: empty JSONL: $file" >&2
        return 1
    }

    local waits holds w95 h95
    waits="$(extract_field wait_ms "$file")"
    holds="$(extract_field hold_ms "$file")"
    [[ -n "$waits" && -n "$holds" ]] || {
        echo "${PROG_NAME}: no wait_ms/hold_ms fields in $file" >&2
        return 1
    }

    w95="$(printf '%s\n' "$waits" | percentile 95)"
    h95="$(printf '%s\n' "$holds" | percentile 95)"

    echo "${PROG_NAME}: samples=${n} wait_ms p95=${w95} (max ${GITBUG_CS_WAIT_P95_MAX_MS}) hold_ms p95=${h95} (max ${GITBUG_CS_HOLD_P95_MAX_MS})"

    local rc=0
    if ((w95 > GITBUG_CS_WAIT_P95_MAX_MS)); then
        echo "${PROG_NAME}: FAIL wait_ms p95 ${w95} > ${GITBUG_CS_WAIT_P95_MAX_MS}" >&2
        rc=1
    fi
    if ((h95 > GITBUG_CS_HOLD_P95_MAX_MS)); then
        echo "${PROG_NAME}: FAIL hold_ms p95 ${h95} > ${GITBUG_CS_HOLD_P95_MAX_MS}" >&2
        rc=1
    fi
    if [[ "$rc" -eq 0 ]]; then
        echo "${PROG_NAME}: PASS budgets"
    fi
    return "$rc"
}

if [[ -n "$JSONL" ]]; then
    score_jsonl "$JSONL"
    exit $?
fi

if [[ "$SKIP_BENCH" -eq 1 ]]; then
    echo "${PROG_NAME}: --skip-bench requires --jsonl PATH" >&2
    exit 1
fi

[[ -x "$BENCH" || -f "$BENCH" ]] || {
    echo "${PROG_NAME}: bench not found at $BENCH" >&2
    exit 2
}

tmp="$(mktemp)"
# shellcheck disable=SC2064 # expand $tmp now for EXIT cleanup
trap 'rm -f "$tmp"' EXIT

# Optional warm-up via bench (surfaces store unavailability as exit 2).
if ! /opt/homebrew/bin/bash "$BENCH" --iters 1 --multi 1 >/dev/null 2>&1; then
    echo "${PROG_NAME}: bench smoke failed (git-bug/store unavailable?)" >&2
    exit 2
fi

# Sample N single-op locked shows into JSONL for p95 scoring.
# (bench's own --trace-file path is not used: run_one_show uses a private temp line.)
# shellcheck source=lib/gitbug-store-lock.sh disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK
SAMPLE_ID=""
while IFS= read -r ref; do
    [[ -n "$ref" ]] || continue
    SAMPLE_ID="${ref##*/}"
    break
done < <(git for-each-ref --format='%(refname)' refs/bugs 2>/dev/null)
[[ -n "$SAMPLE_ID" ]] || {
    echo "${PROG_NAME}: no refs/bugs/* for CS sampling" >&2
    exit 2
}
: >"$tmp"
export GITBUG_CS_TRACE_FILE="$tmp"
i=0
while ((i < ITERS)); do
    i=$((i + 1))
    with_store_lock git bug bug show "$SAMPLE_ID" >/dev/null 2>&1 || true
done

score_jsonl "$tmp"
exit $?
