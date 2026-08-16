#!/usr/bin/env bash
# when: you are deciding whether a skill should stay a skill, be promoted to a workflow, or have
#   mechanism extracted into a script, and want the five objective decision signals rather than a
#   judgement call; also run directly to inspect one skill's signal values.
# usage: decision-signals.sh <skill-name-or-path>
# portability: any
# approved: yes
# Emit the five advisory decision signals for one skill and a promote|extract|keep
# recommendation. Advisory only (D3): prints matched signals + a recommendation and
# exits 0 — it never blocks a build or a commit, mirroring skill-signals.sh.
#
# The signal set is the "when-it-fits" cue from
# coding-standards/references/workflow/01-WorkflowRouteDiscipline.md §17.2:
#   1. durable state across steps
#   2. explicit-branch dependence
#   3. repair-route-on-failure
#   4. human-review gate
#   5. audit-trail need
#
# A signal-rich skill leans toward promote/extract; a signal-poor skill leans toward
# keep. Direction between promote and extract follows the graphy-vs-deterministic split:
# agent fan-out present -> promote (workflow); otherwise -> extract (script).
#
# Argument: a bare skill name or a path to the skill directory or its SKILL.md.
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

arg=${1:?Usage: decision-signals.sh SKILL_NAME|PATH}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="${SCRIPT_DIR}/../skills"

# Derive the skill directory from a name or a path.
arg=${arg%/}                          # drop any trailing slash
[[ "$arg" == *.md ]] && arg=${arg%/*} # drop a trailing /SKILL.md filename
SKILL=${arg##*/}                      # remaining basename is the skill name
SKILL_DIR="${SKILLS_DIR}/$SKILL"
SKILL_MD="$SKILL_DIR/SKILL.md"

if [[ ! -f "$SKILL_MD" ]]; then
	echo "ERROR=SKILL.md not found for '$SKILL' at $SKILL_MD" >&2
	exit 1
fi

echo "SKILL=$SKILL"

# --- Body with fenced code blocks removed, to cut false positives in prose checks ---
fm_end=$(awk 'NR>1 && /^---[[:space:]]*$/ {print NR; exit}' "$SKILL_MD")
if [[ -n "${fm_end:-}" ]]; then
	body=$(sed -n "$((fm_end + 1)),\$p" "$SKILL_MD")
else
	body=$(cat "$SKILL_MD")
fi
body_nocode=$(printf '%s\n' "$body" | awk '/^```/{f=!f; next} !f')

# A prose signal fires when its phrase set matches the code-stripped body.
signal_hit() {
	printf '%s\n' "$body_nocode" | grep -qiE "$1"
}

signals=()

# 1. Durable state across steps — values carried from one step into a later one.
if signal_hit 'carr(y|ies|ied)|persist|durable state|across (steps|phases)|from (an? )?earlier (step|result)|resume(d|s)? (run|without)|reconstruct'; then
	signals+=("durable-state-across-steps")
fi

# 2. Explicit-branch dependence — a later step runs or is skipped on an earlier result.
if signal_hit 'skip(ped|s)? (this |the )?(step|phase)|based on (an? )?earlier|depending on the (result|outcome)|if .* (then|else)|route(s)? (to|the)|branch(es)? (on|to)'; then
	signals+=("explicit-branch-dependence")
fi

# 3. Repair-route-on-failure — a failed step routes to retry/repair, not a halt.
if signal_hit 'retr(y|ies|ied)|repair|on failure|fix .* then (re-?run|continue)|re-?run once|loop back|until (it )?(passes|succeeds|clean)'; then
	signals+=("repair-route-on-failure")
fi

# 4. Human-review gate — the flow pauses for a human verdict at a fixed point.
if signal_hit 'human(-| )review|await instructions|pause (for|before)|ask the user|user consent|consent gate|wait for (the )?(next )?instruction|HITL'; then
	signals+=("human-review-gate")
fi

# 5. Audit-trail need — the flow records what happened for resume/inspection.
if signal_hit 'audit trail|ledger|record (the|each|a) (phase|entry|completion)|durable (trace|record)|for later (resume|inspection)|log (the|each)'; then
	signals+=("audit-trail-need")
fi

echo "SIGNAL_COUNT=${#signals[@]}"
if [[ ${#signals[@]} -gt 0 ]]; then
	echo "SIGNALS=$(
		IFS=,
		echo "${signals[*]}"
	)"
else
	echo "SIGNALS="
fi

# --- Graphy-ness: does the body dispatch agents / fan out? -------------------
agent_hits=$(printf '%s\n' "$body" | grep -ciE 'agent tool|dispatch|sub-?agent|fresh-context agent|parallel-agents|for-each|fan-?out' || true)
echo "AGENT_DISPATCH_HITS=$agent_hits"

# --- Recommendation (advisory, D3) ------------------------------------------
# Two-or-more signals means the step-flow is deterministic enough to justify a
# transform; direction follows the graphy-vs-deterministic split (promote when the
# work fans out over agents, extract when it is single-threaded mechanism). One or
# zero signals: keep — the simpler form is better (see §17.6 When Not To Use).
if [[ ${#signals[@]} -ge 2 ]]; then
	if [[ "$agent_hits" -gt 0 ]]; then
		rec="promote"
	else
		rec="extract"
	fi
else
	rec="keep"
fi
echo "RECOMMENDATION=$rec"
