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
# when: during /session-audit Step 2 to extract per-invocation elapsed times for
#       .claude/ script calls from the session transcript; surfaces unexpectedly slow
#       scripts so the analysis agent can flag them as candidates for optimisation
# usage: session-timing-audit.sh [--transcript <session.jsonl>]
# approved: no
#
# Parses the Claude Code session JSONL: matches each Bash tool_use (assistant message)
# with its tool_result (user message) by id, computes elapsed seconds from the timestamp
# delta, and reports all .claude/(scripts|skills/*/scripts)/*.sh invocations sorted by
# elapsed time descending.
#
# Output:
#   SCRIPT_INVOCATIONS=<n>          # total .claude/ script calls found
#   <table of script | elapsed>     # sorted by elapsed descending
#   SLOW_SCRIPTS=none               # or a list of scripts exceeding their threshold
#
# Exit codes:
#   0 — normal (table emitted; SLOW_SCRIPTS may be populated), or no transcript supplied
#   1 — argument error or the supplied transcript is missing
#
# `--transcript` is OPTIONAL. Without it the script says so on stdout and exits 0, because
# "is a transcript available?" is a question about the inputs and belongs here rather than in
# the caller: the session-audit workflow used to answer it in JavaScript and substitute an
# `echo`, which is a second implementation of this file's own contract (A5).

usage() {
    echo "Usage: session-timing-audit.sh [--transcript <session.jsonl>]" >&2
    exit 1
}

TRANSCRIPT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --transcript)
            TRANSCRIPT="${2:?--transcript requires a value}"
            shift 2
            ;;
        -h | --help) usage ;;
        *)
            echo "Error: unknown argument: $1" >&2
            usage
            ;;
    esac
done

[[ -n "$TRANSCRIPT" ]] || {
    echo "SCRIPT_INVOCATIONS=0"
    echo "(timing not available — transcript not supplied)"
    echo "SLOW_SCRIPTS=none"
    exit 0
}
[[ -f "$TRANSCRIPT" ]] || {
    echo "Error: transcript not found: $TRANSCRIPT" >&2
    exit 1
}

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# ---------------------------------------------------------------------------
# Pass 1 — collect tool_result timestamps keyed by tool_use_id
# Format: tool_use_id<TAB>timestamp  (neither field contains tabs)
# ---------------------------------------------------------------------------
jq -r '
  select(.type == "user") |
  .timestamp as $ts |
  (.message.content // [])[] |
  select(.type == "tool_result") |
  [.tool_use_id, $ts] | @tsv
' "$TRANSCRIPT" 2>/dev/null >"$WORK/results.tsv" || true
# 2>/dev/null: transcript contains non-assistant/user entries (queue-operation, attachment,
# etc.) that lack .message.content; jq emits null-property warnings for those — suppressed
# intentionally. || true: guards against non-zero exit on empty input under set -e.

# ---------------------------------------------------------------------------
# Pass 2 — collect Bash tool_use entries for .claude/ script invocations
# Only emit entries whose command path matches .claude/(scripts|skills/*/scripts)/*.sh
# Format: JSON lines {id, ts, cmd}
# ---------------------------------------------------------------------------
jq -c '
  select(.type == "assistant") |
  .timestamp as $ts |
  (.message.content // [])[] |
  select(
    .type == "tool_use" and
    .name == "Bash" and
    (.input.command | test("\\.claude/(scripts|skills/[^/]+/scripts)/[^[:space:]]+\\.sh"))
  ) |
  {id, ts: $ts, cmd: .input.command}
' "$TRANSCRIPT" 2>/dev/null >"$WORK/uses.jsonl" || true # see note above

# ---------------------------------------------------------------------------
# Build associative array: tool_use_id -> result_timestamp
# ---------------------------------------------------------------------------
declare -A result_ts
while IFS=$'\t' read -r _id _ts; do
    [[ -n "$_id" ]] && result_ts["$_id"]="$_ts"
done <"$WORK/results.tsv"

# ---------------------------------------------------------------------------
# Join uses with results, compute elapsed, write timing.tsv
# Sort file format: elapsed_sec<TAB>script_name<TAB>script_path
# Use date -j -f (macOS) to convert ISO 8601 to epoch seconds
# ---------------------------------------------------------------------------
: >"$WORK/timing.tsv"
while IFS=$'\t' read -r _id _ts _cmd; do
    rts="${result_ts[$_id]:-}"
    [[ -z "$rts" ]] && continue

    # Strip milliseconds and trailing Z before date parsing
    t1_str="${_ts%%[.Z]*}"
    t2_str="${rts%%[.Z]*}"

    t1=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$t1_str" "+%s" 2>/dev/null) || continue
    t2=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$t2_str" "+%s" 2>/dev/null) || continue
    elapsed=$((t2 - t1))
    [[ $elapsed -lt 0 ]] && elapsed=0

    # Extract the first .claude/ script path from the command
    # @tsv may escape tabs in cmd as \t; grep still finds .claude/ since it contains no tabs
    script_path=$(printf '%s' "$_cmd" | grep -oE '\.claude/(scripts|skills/[^/]+/scripts)/[^[:space:]"'"'"'\\]+\.sh' | head -1)
    [[ -z "$script_path" ]] && continue
    script_name=$(basename "$script_path")

    printf '%d\t%s\t%s\n' "$elapsed" "$script_name" "$script_path" >>"$WORK/timing.tsv"
done < <(jq -r '
  [.id, .ts, (.cmd // "")] | @tsv
' "$WORK/uses.jsonl" 2>/dev/null || true)

# ---------------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------------
total=$(wc -l <"$WORK/timing.tsv" | tr -d ' ')
if [[ "$total" -eq 0 ]]; then
    echo "SCRIPT_INVOCATIONS=0"
    echo "No .claude/ script invocations with timing data found in transcript."
    exit 0
fi

echo "SCRIPT_INVOCATIONS=$total"
echo ""
printf '%-55s %8s\n' "Script" "Elapsed"
printf '%s\n' "$(printf '%.0s-' {1..64})"
sort -k1 -rn "$WORK/timing.tsv" | while IFS=$'\t' read -r elapsed script_name _path; do
    printf '%-55s %7ds\n' "$script_name" "$elapsed"
done
echo ""

# ---------------------------------------------------------------------------
# Flag scripts exceeding their expected threshold
# Build-class scripts (run a compiler or linter over the whole tree) get 90s;
# markdown/link-check scripts get 30s; all others get 15s.
# ---------------------------------------------------------------------------
SLOW_FOUND=0
while IFS=$'\t' read -r elapsed script_name _path; do
    case "$script_name" in
        cli-preflight.sh) threshold=90 ;;
        markdown-gate.sh | run-linters.sh | check-doc-links.sh) threshold=30 ;;
        *) threshold=15 ;;
    esac
    if [[ $elapsed -gt $threshold ]]; then
        if [[ $SLOW_FOUND -eq 0 ]]; then
            echo "SLOW_SCRIPTS (exceeded expected threshold):"
            printf '  %-52s %7s  %s\n' "Script" "Elapsed" "Threshold"
            printf '  %s\n' "$(printf '%.0s-' {1..70})"
        fi
        printf '  %-52s %6ds  %ds\n' "$script_name" "$elapsed" "$threshold"
        SLOW_FOUND=$((SLOW_FOUND + 1))
    fi
done < <(sort -k1 -rn "$WORK/timing.tsv")

if [[ $SLOW_FOUND -eq 0 ]]; then
    echo "SLOW_SCRIPTS=none (all within expected thresholds)"
fi
