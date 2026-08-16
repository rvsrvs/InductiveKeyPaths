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
# learning-capture: append a one-line lesson to .claude/learnings.md.
#
# Deterministic per the repeatable-process principle: this script owns the
# entry format, recurrence detection, and the escalate signal. Judgment about
# WHAT is worth capturing lives in the skill prose, not here.
#
# Usage: capture.sh "<lesson>" [tag]
#   <lesson> — a single action-oriented sentence (imperative preferred)
#   tag      — optional category: build | api | test | process | design | tooling
#
# Exit codes:
#   0  new lesson captured (appended)
#   2  recurrence detected — escalate to CLAUDE.md and prune (nothing appended)
#   1  usage / argument error

lesson="${1:-}"
tag="${2:-general}"

if [[ -z "$lesson" ]]; then
  echo "usage: capture.sh \"<lesson>\" [tag]" >&2
  exit 1
fi

root="$(git rev-parse --show-toplevel)"
file="$root/.claude/learnings.md"

# Seed the file with a header if it does not yet exist.
if [[ ! -f "$file" ]]; then
  cat > "$file" <<'EOF'
# Learnings

Action-oriented one-liners captured with `/learning-capture`. Read this at the
start of implementation work. When a lesson recurs it is escalated to a hard
rule in CLAUDE.md and pruned from here — this file stays small on purpose.

Format: `- YYYY-MM-DD [tag] lesson`

## Lessons

EOF
fi

# Normalize for comparison: lowercase, collapse non-alphanumerics to single
# spaces, trim. Two lessons that differ only in punctuation or case are "equal".
normalize() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' \
    | sed -E 's/[^a-z0-9]+/ /g; s/^ +//; s/ +$//'
}

norm_new="$(normalize "$lesson")"

# Scan existing lessons for a normalized match (a recurrence).
while IFS= read -r line; do
  [[ "$line" == "- "* ]] || continue
  existing="$(printf '%s' "$line" | sed -E 's/^- [0-9]{4}-[0-9]{2}-[0-9]{2} \[[^]]*\] //')"
  if [[ "$(normalize "$existing")" == "$norm_new" ]]; then
    echo "RECURRENCE: this lesson is already recorded:"
    echo "  $line"
    echo "Escalate it to a hard rule in CLAUDE.md, then delete the line above from learnings.md."
    exit 2
  fi
done < "$file"

entry="- $(date +%F) [$tag] $lesson"
printf '%s\n' "$entry" >> "$file"
echo "CAPTURED: $entry"
