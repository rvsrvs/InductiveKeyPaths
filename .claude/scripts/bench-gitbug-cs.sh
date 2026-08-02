#!/opt/homebrew/bin/bash
# when: you need to measure git-bug critical-section wait/hold times (p50/p95) and
#   detect same-process multi-op wedges so store-access scripts can keep each
#   with_store_lock to one short CLI.
# usage: bench-gitbug-cs.sh [--iters N] [--multi M] [--timeout SECS] [--trace-file PATH]
# approved: yes
#
# Benchmarks the with_store_lock + git-bug CLI critical section on the live store:
#
#   1) single-op: N independent with_store_lock `git bug bug show <id>` (fresh
#      lock acquire/release each time) — reports wait_ms / hold_ms p50/p95
#   2) multi-same-process: one bash process runs M shows under ONE outer
#      with_store_lock (anti-pattern) with a per-op timeout — reports hang index
#   3) multi-fresh-process: M separate processes each do one locked show
#
# Prep (ref scan, pick id) is outside the lock. Result handling is outside the
# lock. Optional GITBUG_CS_TRACE_FILE captures every with_store_lock line.
#
# Exit: 0 always when the bench completes; 2 if git-bug / store unavailable;
# 1 on bad args. A same-process hang is reported but does not fail the bench
# (it is diagnostic signal).

set -euo pipefail

readonly PROG_NAME="bench-gitbug-cs"
ITERS=20
MULTI=10
TIMEOUT_SECS=30
TRACE_FILE=""

usage() {
	cat <<'EOF' >&2
usage: bench-gitbug-cs.sh [--iters N] [--multi M] [--timeout SECS] [--trace-file PATH]

Measure with_store_lock wait/hold for git bug bug show (p50/p95) and probe
same-process multi-op hang vs fresh-process multi-op.
EOF
}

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
		TRACE_FILE="${2:?}"
		shift 2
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
[[ "$MULTI" =~ ^[1-9][0-9]*$ ]] || {
	echo "${PROG_NAME}: --multi must be a positive integer" >&2
	exit 1
}

command -v git-bug >/dev/null 2>&1 || command -v git >/dev/null 2>&1 || {
	echo "${PROG_NAME}: git/git-bug not available" >&2
	exit 2
}
git bug version >/dev/null 2>&1 || {
	echo "${PROG_NAME}: git bug version failed" >&2
	exit 2
}

REPO="$(git rev-parse --show-toplevel 2>/dev/null || true)"
[[ -n "$REPO" ]] || {
	echo "${PROG_NAME}: not in a git repository" >&2
	exit 2
}
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/gitbug-store-lock.sh disable=SC1091
source "$DIR/lib/gitbug-store-lock.sh"

# --- prep outside lock: pick a bug id from refs ---
SAMPLE_ID=""
while IFS= read -r ref; do
	[[ -n "$ref" ]] || continue
	SAMPLE_ID="${ref##*/}"
	break
done < <(git for-each-ref --format='%(refname)' refs/bugs 2>/dev/null)

[[ -n "$SAMPLE_ID" ]] || {
	echo "${PROG_NAME}: no refs/bugs/* — empty store, cannot bench show" >&2
	exit 2
}

if [[ -n "$TRACE_FILE" ]]; then
	: >"$TRACE_FILE"
	export GITBUG_CS_TRACE_FILE="$TRACE_FILE"
	export GITBUG_CS_TRACE=1
fi

echo "${PROG_NAME}: sample_id=${SAMPLE_ID:0:12}… iters=${ITERS} multi=${MULTI} timeout=${TIMEOUT_SECS}s"
echo "${PROG_NAME}: pattern = prep outside lock → flock → one CLI → unlock → handle result"

# --- helpers ---
percentile() {
	# stdin: one integer per line; args: p (0-100). prints floor percentile.
	local p="$1"
	awk -v p="$p" '
    NF { a[++n] = $1 + 0 }
    END {
      if (n < 1) { print 0; exit }
      # sort ascending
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

# Run one locked show; print "wait hold rc" from CS trace on stderr capture.
# We re-enable trace to a temp line file for aggregation even if user omitted --trace-file.
run_one_show() {
	local line_file wait_ms hold_ms rc
	line_file="$(mktemp)"
	# Force file trace for this invocation
	GITBUG_CS_TRACE_FILE="$line_file" GITBUG_CS_TRACE=0 \
		with_store_lock git bug bug show "$SAMPLE_ID" >/dev/null 2>&1 && rc=0 || rc=$?
	# Parse last jsonl line if present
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

# --- 1) single-op series ---
echo
echo "=== single-op (N=${ITERS}): one with_store_lock per git bug bug show ==="
waits=()
holds=()
oks=0
fails=0
i=0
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

w50="$(printf '%s\n' "${waits[@]}" | percentile 50)"
w95="$(printf '%s\n' "${waits[@]}" | percentile 95)"
h50="$(printf '%s\n' "${holds[@]}" | percentile 50)"
h95="$(printf '%s\n' "${holds[@]}" | percentile 95)"
echo "single-op summary: ok=${oks} fail=${fails}"
echo "  wait_ms  p50=${w50} p95=${w95}"
echo "  hold_ms  p50=${h50} p95=${h95}   ← CLI duration under flock (target: low seconds)"

# --- 2) multi same-process under ONE outer lock (anti-pattern probe) ---
echo
echo "=== multi-same-process (M=${MULTI}): ONE with_store_lock wrapping M shows (anti-pattern) ==="
# shellcheck disable=SC2329
_multi_same() {
	local j=0
	while ((j < MULTI)); do
		j=$((j + 1))
		# nested: lock already held by outer with_store_lock — call git bug directly
		if ! tmo git bug bug show "$SAMPLE_ID" >/dev/null 2>&1; then
			echo "HANG_OR_FAIL at op=${j}" >&2
			return 1
		fi
		echo "ok op=${j}" >&2
	done
	return 0
}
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

# --- 3) multi fresh-process ---
echo
echo "=== multi-fresh-process (M=${MULTI}): M processes × one locked show each ==="
fresh_ok=0
fresh_fail=0
j=0
t0="${EPOCHREALTIME}"
while ((j < MULTI)); do
	j=$((j + 1))
	if tmo /opt/homebrew/bin/bash -c "
    source '$DIR/lib/gitbug-store-lock.sh'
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

echo
echo "=== interpretation ==="
echo "• hold_ms is time inside flock for one CLI — if large, git-bug itself is slow (cache rebuild?)."
echo "• wait_ms is time blocked on plan-bug-store.lock — other worktrees/agents holding CS."
echo "• Prefer multi-fresh-process over multi-same-process for campaigns."
echo "• Enable always-on sampling: GITBUG_CS_TRACE=1 or GITBUG_CS_TRACE_FILE=…/gitbug-cs.jsonl"
if [[ -n "$TRACE_FILE" ]]; then
	echo "• trace file: $TRACE_FILE ($(wc -l <"$TRACE_FILE" | tr -d ' ') lines)"
fi

exit 0
