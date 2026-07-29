#!/opt/homebrew/bin/bash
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

REPO="$(git rev-parse --show-toplevel)"

echo "== workflow parse gate (node --check over all workflows) =="
bash "$REPO/.claude/scripts/js-syntax-gate.sh" "$REPO"/.claude/workflows/*.js

# Static workflow parse checks for plan-implement.js's STOP-path contracts
# (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 3). These assert the
# route/state-transition CONTRACTS over the workflow source — not agent answer
# quality (route-verify D4) — as source assertions, honouring the bash-only
# mandate (route-verify D5: workflow .js gets NO JS runtime harness; the general
# logic/coverage suite is the deferred workflow-testing plan, bug f38d50b). Each
# check greps the parsed source for a required structural invariant.
PI="$REPO/.claude/workflows/plan-implement.js"

echo "== plan-implement.js STOP-path contracts =="

# Contract 1 (af2bd3c): Discover keys completion off the plan-file checklist,
# not the retired .claude/progress ledger. The completedPhases read must
# instruct the agent to treat a phase as complete when every "### Checklist"
# item is "[x]"; and no CODE path may access .claude/progress. Any surviving
# .claude/progress mention is permitted only as documentation — a `//` comment
# or agent-prose template-literal line saying the ledger is retired — never in
# an executable read/import/path-join.
if ! grep -qF '"### Checklist" is marked "[x]"' "$PI"; then
	echo "FAIL: Discover no longer keys completion off the plan-file checklist [x] marks" >&2
	exit 1
fi
# A .claude/progress reference is a code access unless its line is a `//` comment
# or an agent-prose template-literal line (leading whitespace then a backtick).
while IFS= read -r line; do
	if [[ "$line" == *".claude/progress"* ]]; then
		trimmed="${line#"${line%%[![:space:]]*}"}"
		if [[ "$trimmed" == //* || "$trimmed" == \`* ]]; then
			continue
		fi
		echo "FAIL: plan-implement.js accesses .claude/progress in a code position: $trimmed" >&2
		exit 1
	fi
done <"$PI"
echo "ok: Discover keys completion off the plan-file checklist; no code access to the retired .claude/progress ledger (af2bd3c repoint present)"

# Contract 2 (d9d2614): every STOPPED return in the phase loop carries the
# phase agent's final handoff message. Assert the handoff is captured and that
# the count of `handoff,` fields equals the count of STOPPED returns.
if ! grep -qE 'const handoff = String\(impl\)' "$PI"; then
	echo "FAIL: the phase agent's final handoff message is not captured (const handoff = String(impl))" >&2
	exit 1
fi
stopped_count="$(grep -c "status: 'STOPPED'" "$PI" || true)"
handoff_field_count="$(grep -cE '^\s*handoff,\s*$' "$PI" || true)"
if [[ "$stopped_count" -eq 0 || "$handoff_field_count" -ne "$stopped_count" ]]; then
	echo "FAIL: $handoff_field_count 'handoff' fields for $stopped_count STOPPED returns — every STOPPED branch must surface the captured handoff" >&2
	exit 1
fi
echo "ok: every STOPPED return surfaces the captured phase-agent handoff ($handoff_field_count/$stopped_count)"

# TODO(workflow-testing plan): general logic + coverage suites (pure route-helper
# unit tests, route-contract fixtures) go here — see the follow-on plan bug
# f38d50b. Until then this runner is the parse gate plus the static STOP-path
# contract checks above.
echo "== general logic/coverage suites: pending (tracked by the workflow-testing plan) =="
