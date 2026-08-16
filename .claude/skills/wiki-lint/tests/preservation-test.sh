#!/usr/bin/env bash
# Preservation fixture test for prune-lru.sh.
#
# Asserts the knowledge-preservation invariant (canonical in
# .claude/skills/wiki-standards/SKILL.md): prune demotes, it never deletes. After
# running prune-lru.sh over the fixture vault, the cold page must still exist on
# disk with its content and incoming [[links]] intact, and the script must have
# flagged it as a demote candidate rather than acting on it.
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

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIXTURE="$HERE/fixture"
PRUNE="$HERE/../scripts/prune-lru.sh"
COLD="$FIXTURE/Tech/Cold-Page.md"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# The script must invoke no `rm` — a structural guarantee, not just behavioral.
# Strip comments first (the header prose legitimately mentions the word), then
# look for rm as a command token: at a statement boundary (line start, ; | & or
# a shell keyword like then/do/else) followed by rm and a space or flag.
if sed 's/#.*$//' "$PRUNE" |
  grep -qE '(^|;|\||&|\bthen|\bdo|\belse|\{)[[:space:]]*rm([[:space:]]|-)'; then
  fail "prune-lru.sh invokes 'rm' — it must never delete"
fi

# Snapshot the cold page before pruning.
[ -f "$COLD" ] || fail "fixture cold page missing before prune"
before="$(cat "$COLD")"

# Run prune with a threshold that makes the fixture page cold (its only access
# is dated 2020, far past any sane cutoff).
out="$(/opt/homebrew/bin/bash "$PRUNE" --months 6 "$FIXTURE")"

# The cold page must be flagged as a demote candidate.
echo "$out" | grep -qE '^CANDIDATE'$'\t''Tech/Cold-Page'$'\t' ||
  fail "prune did not flag Tech/Cold-Page as a demote candidate"

# The file must still exist, byte-for-byte unchanged (prune only emits; it never
# edits — the skill performs the demotion by hand after confirmation).
[ -f "$COLD" ] || fail "cold page was deleted by prune (preservation violated)"
[ "$(cat "$COLD")" = "$before" ] || fail "cold page content was modified by prune"

# Its incoming [[link]] to the hub must still be present.
grep -q '\[\[Tech/Tech\]\]' "$COLD" ||
  fail "cold page lost its [[Tech/Tech]] incoming link"

# The hub and access log must also survive untouched.
[ -f "$FIXTURE/Tech/Tech.md" ] || fail "hub page was deleted"
[ -f "$FIXTURE/Reference/Access-Log.md" ] || fail "access log was deleted"

echo "PASS: prune demoted-only — cold page preserved on disk, links intact"
