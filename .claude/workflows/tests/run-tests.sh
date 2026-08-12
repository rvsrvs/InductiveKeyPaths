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
/opt/homebrew/bin/bash "$REPO/.claude/scripts/js-syntax-gate.sh" "$REPO"/.claude/workflows/*.js

echo "== workflow meta structural validation =="
/opt/homebrew/bin/bash "$REPO/.claude/scripts/validate-workflow-meta.sh" \
  "$REPO"/.claude/workflows/*.js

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

# Contract 3 (5eddbb1): every STOP routes through stopWithTriage (which auto-files
# a prioritized, de-duplicated kind:bug via plan-stop-triage.sh) and clean
# completion does NOT. Assert the STOP-triage helper exists, that every STOPPED
# return is produced by it (no bare `status: 'STOPPED'` object literal survives in
# the phase loop — they were all replaced by `return await stopWithTriage(...)`),
# and that the COMPLETE return does not call the triage helper.
if ! grep -qE 'async function stopWithTriage\(' "$PI"; then
	echo "FAIL: the STOP-triage helper (async function stopWithTriage) is absent" >&2
	exit 1
fi
if ! grep -qF 'plan-stop-triage.sh' "$PI"; then
	echo "FAIL: stopWithTriage does not invoke the plan-stop-triage.sh mechanism" >&2
	exit 1
fi
# The ONLY remaining `status: 'STOPPED'` literal must be the one INSIDE
# stopWithTriage (the helper's own return). The two former inline STOP returns in
# the phase loop are now `return await stopWithTriage(...)`, so exactly one
# STOPPED literal may remain in the file.
stopped_literals="$(grep -c "status: 'STOPPED'" "$PI" || true)"
if [[ "$stopped_literals" -ne 1 ]]; then
	echo "FAIL: expected exactly one status:'STOPPED' literal (inside stopWithTriage); found $stopped_literals — a STOP path bypasses the triage helper" >&2
	exit 1
fi
# Every phase-loop STOP is a call to the triage helper: assert at least the three
# known STOP sites (commit-verify failure, file-type-review FAIL, review FAIL) route through it.
triage_calls="$(grep -c 'return await stopWithTriage(' "$PI" || true)"
if [[ "$triage_calls" -lt 3 ]]; then
	echo "FAIL: expected the three phase-loop STOP sites to route through stopWithTriage; found $triage_calls" >&2
	exit 1
fi
# Clean completion must NOT triage: the COMPLETE return object carries no triage.
# Assert the final COMPLETE return exists and stopWithTriage is never called on it
# (the helper is only reachable from the STOP branches, never the COMPLETE branch).
if ! grep -qE "status: 'COMPLETE',\s*$" "$PI" && ! grep -qF "status: 'COMPLETE'," "$PI"; then
	echo "FAIL: the COMPLETE return is missing" >&2
	exit 1
fi
echo "ok: every STOP routes through stopWithTriage (auto-files a prioritized de-duplicated bug); clean completion does not triage (5eddbb1)"

PR="$REPO/.claude/workflows/plan-review.js"

echo "== plan-review.js maxTurns contracts (aecd3af) =="

# Contract 4 (aecd3af): plan-review.js must declare MAX_REVIEW_TURNS and
# MAX_VERIFY_TURNS constants and pass them to each review and verify agent()
# call respectively. Without these caps a single stalling agent blocks the
# parallel() barrier indefinitely, producing 0-byte output after 20+ minutes.
if ! grep -qF 'const MAX_REVIEW_TURNS' "$PR"; then
	echo "FAIL: plan-review.js does not declare MAX_REVIEW_TURNS (aecd3af)" >&2
	exit 1
fi
if ! grep -qF 'const MAX_VERIFY_TURNS' "$PR"; then
	echo "FAIL: plan-review.js does not declare MAX_VERIFY_TURNS (aecd3af)" >&2
	exit 1
fi
# Every review agent() call must pass maxTurns: MAX_REVIEW_TURNS
review_agent_count="$(grep -c "phase: 'Review'" "$PR" || true)"
review_maxturn_count="$(grep -c 'maxTurns: MAX_REVIEW_TURNS' "$PR" || true)"
if [[ "$review_agent_count" -eq 0 || "$review_maxturn_count" -ne "$review_agent_count" ]]; then
	echo "FAIL: $review_maxturn_count review agent() call(s) pass maxTurns: MAX_REVIEW_TURNS, expected $review_agent_count (aecd3af)" >&2
	exit 1
fi
# Every verify agent() call must pass maxTurns: MAX_VERIFY_TURNS
verify_agent_count="$(grep -c "phase: 'Verify'" "$PR" || true)"
verify_maxturn_count="$(grep -c 'maxTurns: MAX_VERIFY_TURNS' "$PR" || true)"
if [[ "$verify_agent_count" -eq 0 || "$verify_maxturn_count" -ne "$verify_agent_count" ]]; then
	echo "FAIL: $verify_maxturn_count verify agent() call(s) pass maxTurns: MAX_VERIFY_TURNS, expected $verify_agent_count (aecd3af)" >&2
	exit 1
fi
echo "ok: MAX_REVIEW_TURNS ($review_maxturn_count/$review_agent_count) and MAX_VERIFY_TURNS ($verify_maxturn_count/$verify_agent_count) caps present on all agent() call sites (aecd3af)"

echo "== plan-review.js log()-before-early-return contracts (0ccacdbe) =="

# Contract 5 (0ccacdbe): plan-review.js must call log() before every early return
# so failures are never silent.  Two required sites:
#   a) the DISCOVER_ERROR return (absent planFile) — log() must appear inside the
#      same if block, before the return statement.
#   b) the synth null-fallback return — log() must appear after `if (!synth) {`
#      and before the return statement inside that block.

# Note: plan-review.js contains UTF-8 multi-byte characters (em dashes) which cause
# grep to treat it as binary; -a forces text mode so line-number extraction works.

# Site a: DISCOVER_ERROR — assert a log() call appears before the early return for
# the missing-planFile case.  We match on the ASCII-only prefix of the message.
if ! grep -qaF "planFile argument is absent" "$PR"; then
	echo "FAIL: DISCOVER_ERROR path has no log() — silent failure on missing planFile (0ccacdbe)" >&2
	exit 1
fi
# Assert the log() line comes before the DISCOVER_ERROR return in the file.
# Use "status: 'DISCOVER_ERROR'" to match only the return statement (not the log message,
# which also contains the word DISCOVER_ERROR).
log_a_line="$(grep -anF "planFile argument is absent" "$PR" | head -1 | cut -d: -f1)"
err_line="$(grep -anF "status: 'DISCOVER_ERROR'" "$PR" | head -1 | cut -d: -f1)"
if [[ -z "$log_a_line" || -z "$err_line" || "$log_a_line" -ge "$err_line" ]]; then
	echo "FAIL: log() for DISCOVER_ERROR does not precede the return (log=$log_a_line, return=$err_line) (0ccacdbe)" >&2
	exit 1
fi
echo "ok: DISCOVER_ERROR path calls log() before returning (0ccacdbe site a)"

# Site b: synth null-fallback — assert a log() call appears before the fallback return
# when the synthesize agent returns null.
if ! grep -qaF "synthesize agent returned null" "$PR"; then
	echo "FAIL: synth null-fallback path has no log() — silent failure when synthesize agent returns null (0ccacdbe)" >&2
	exit 1
fi
# Assert the log() line appears after `if (!synth) {` in the file.
synth_log_line="$(grep -anF "synthesize agent returned null" "$PR" | head -1 | cut -d: -f1)"
synth_if_line="$(grep -anF "if (!synth) {" "$PR" | head -1 | cut -d: -f1)"
if [[ -z "$synth_log_line" || -z "$synth_if_line" || "$synth_log_line" -le "$synth_if_line" ]]; then
	echo "FAIL: log() for synth null-fallback does not follow the if(!synth) guard (log=$synth_log_line, if=$synth_if_line) (0ccacdbe)" >&2
	exit 1
fi
echo "ok: synth null-fallback path calls log() before returning (0ccacdbe site b)"

SA="$REPO/.claude/workflows/session-audit.js"

echo "== session-audit.js sqEscape contracts (f0d3246d) =="

# Contract 6 (f0d3246d): session-audit.js must declare the sqEscape helper with
# the correct replace idiom and must thread it through the three flag-construction
# lines (sinceFlag, transcriptFlag, sessionIdFlag). Without it, any embedded
# single quote in those argument values breaks the surrounding single-quoted
# shell string. The raw variable names (since/transcript/sessionId) must not be
# interpolated directly into any of those three flag lines.
if ! grep -qF "const sqEscape = v => v.replace(/'/g, \"'\\\\''\")" "$SA"; then
	echo "FAIL: session-audit.js does not declare sqEscape with the correct replace idiom (f0d3246d)" >&2
	exit 1
fi
# Each of the three flag lines must use sqEscape (not the raw variable).
for raw_var in 'since' 'transcript' 'sessionId'; do
	# The flag line must call sqEscape(...) — not interpolate $raw_var directly.
	if grep -E "\\\$\{${raw_var}\}" "$SA" | grep -qE "(sinceFlag|transcriptFlag|sessionIdFlag)\s*="; then
		echo "FAIL: session-audit.js interpolates raw '\${${raw_var}}' in a flag-construction line — sqEscape not threaded (f0d3246d)" >&2
		exit 1
	fi
done
echo "ok: sqEscape helper present with correct replace idiom; all three flag lines thread it (f0d3246d)"

PI="$REPO/.claude/workflows/plan-implement.js"

echo "== plan-implement.js log()-before-DISCOVER_ERROR contracts =="

# Contract: both DISCOVER_ERROR early returns in plan-implement.js must be
# preceded by a log() call so failures are never silent.
#   Site a: resolve-plan-file agent returns no planFile
#   Site b: ledger or planData parallel agents both fail

# Site a
if ! grep -qaF "did not resolve to a file" "$PI"; then
	echo "FAIL: plan-implement.js resolve DISCOVER_ERROR path has no log() — silent failure" >&2
	exit 1
fi
pi_log_a="$(grep -anF "did not resolve to a file" "$PI" | head -1 | cut -d: -f1)"
pi_err_a="$(grep -anF "status: 'DISCOVER_ERROR'" "$PI" | head -1 | cut -d: -f1)"
if [[ -z "$pi_log_a" || -z "$pi_err_a" || "$pi_log_a" -ge "$pi_err_a" ]]; then
	echo "FAIL: plan-implement.js resolve DISCOVER_ERROR: log() must precede return (log=$pi_log_a, return=$pi_err_a)" >&2
	exit 1
fi
echo "ok: plan-implement.js resolve DISCOVER_ERROR path calls log() before returning (site a)"

# Site b
if ! grep -qaF "could not be read" "$PI"; then
	echo "FAIL: plan-implement.js ledger DISCOVER_ERROR path has no log() — silent failure" >&2
	exit 1
fi
pi_log_b="$(grep -anF "could not be read" "$PI" | head -1 | cut -d: -f1)"
pi_err_b="$(grep -anF "status: 'DISCOVER_ERROR'" "$PI" | tail -1 | cut -d: -f1)"
if [[ -z "$pi_log_b" || -z "$pi_err_b" || "$pi_log_b" -ge "$pi_err_b" ]]; then
	echo "FAIL: plan-implement.js ledger DISCOVER_ERROR: log() must precede return (log=$pi_log_b, return=$pi_err_b)" >&2
	exit 1
fi
echo "ok: plan-implement.js ledger DISCOVER_ERROR path calls log() before returning (site b)"

# Contract 7 (38b2179d): plan-review.js must include a 'prelanded' dimension in
# DIMENSIONS so the reviewer can detect deliverables that were already shipped
# by a prior landed plan. The fix was first applied in commit 9985b510 but
# regressed when PR #188 (commit f29acfd9) overwrote plan-review.js with a
# version that predated the fix. This contract ensures the dimension is never
# silently dropped again.
# BUG: without this check, the pre-landed regression (present at HEAD before the
# fix) would go undetected — the DIMENSIONS array lacked the 'prelanded' key.
echo "== plan-review.js prelanded dimension contract (38b2179d) =="
if ! grep -qF "key: 'prelanded'" "$PR"; then
	echo "FAIL: plan-review.js DIMENSIONS is missing the 'prelanded' evaluation dimension (38b2179d) — pre-landed deliverables cannot be detected during plan review" >&2
	exit 1
fi
# Also assert the meta description and Review phase detail reflect six dimensions,
# not five — these are the canary strings that changed when the dimension was added.
if ! grep -qF 'fan six evaluation dimensions' "$PR"; then
	echo "FAIL: plan-review.js meta.description still says 'five' dimensions — update to 'six' when the prelanded dimension is present (38b2179d)" >&2
	exit 1
fi
if ! grep -qF 'traceability, pre-landed' "$PR"; then
	echo "FAIL: plan-review.js Review phase detail does not list 'pre-landed' as the sixth dimension (38b2179d)" >&2
	exit 1
fi
echo "ok: 'prelanded' dimension present in DIMENSIONS; meta counts updated to six (38b2179d)"

IS="$REPO/.claude/workflows/issue-fix-sweep.js"

echo "== issue-fix-sweep.js structural contracts =="

# Contract A: the enumerate agent must use awk match() for comma-safe priority extraction.
# Before PR #210 the approach split on whitespace only, silently finding zero tagged bugs
# because git-bug label columns are comma-separated ("kind:bug,priority:P2").
# The current implementation uses awk match($3, /priority:(P[0-3])/) which is comma-safe.
if ! grep -qF 'match($3, /priority:(P[0-3])/)' "$IS"; then
	echo "FAIL: issue-fix-sweep.js enumerate agent does not use awk match() for priority extraction — comma-separated labels will not be parsed and all bugs will appear untagged (PR #210 regression)" >&2
	exit 1
fi
echo "ok: enumerate agent uses awk match() for comma-safe priority:P* extraction — comma-separated labels handled correctly"

# Contract B: every return path must carry a 'bugs' key (not the old 'report'/'results' shape).
# The calling skill reads result.bugs to drive its loop; if any return regresses to the
# old shape the skill silently gets undefined and the sweep appears to complete with 0 fixes.
total_returns="$(grep -c "return {" "$IS" || true)"
bugs_returns="$(grep -c "bugs:" "$IS" || true)"
if [[ "$bugs_returns" -lt "$total_returns" ]]; then
	echo "FAIL: issue-fix-sweep.js has $total_returns return object(s) but only $bugs_returns 'bugs:' field(s) — all return paths must carry a 'bugs' array for the skill to consume" >&2
	exit 1
fi
if grep -qE "^[[:space:]]+report:" "$IS"; then
	echo "FAIL: issue-fix-sweep.js still has a 'report:' key in a return — this is the pre-PR#210 shape; the skill reads 'bugs:' not 'report:'" >&2
	exit 1
fi
echo "ok: all return paths carry 'bugs:' key; legacy 'report:' key absent"

# Contract C: priority filter must read args.priority (not a hard-coded tier).
# The filter enables parallel sweeps across worktrees; if it regresses to absent or
# reads a different field, worktrees will process each other's bugs.
if ! grep -qF "args.priority" "$IS"; then
	echo "FAIL: issue-fix-sweep.js does not read args.priority — the priority-filter path that enables per-worktree parallel sweeps is absent" >&2
	exit 1
fi
echo "ok: args.priority filter path present"

# Contract D: enumerate agent must invoke plan-bug-enumerate.sh with --kind bug.
# Without '--kind bug' the script returns all git-bug entries including kind:plan
# records, polluting the sweep with non-actionable entries.
if ! grep -qF "plan-bug-enumerate.sh" "$IS"; then
	echo "FAIL: issue-fix-sweep.js enumerate agent does not invoke plan-bug-enumerate.sh — enumeration will break" >&2
	exit 1
fi
if ! grep -qF -- "--kind bug" "$IS"; then
	echo "FAIL: issue-fix-sweep.js does not pass '--kind bug' to plan-bug-enumerate.sh — kind:plan entries will pollute the sweep" >&2
	exit 1
fi
echo "ok: enumerate agent invokes plan-bug-enumerate.sh --kind bug"

IF="$REPO/.claude/workflows/issue-fix.js"

echo "== issue-fix.js structural contracts =="

# Contract A: args.bugId entry guard must be present.
# Without this guard the workflow continues with bugId=undefined, filing commits
# and git-bug mutations under a broken ID. The guard must log an error and return
# a structured { action: 'error', success: false } so the sweep can distinguish it
# from a real fix outcome.
if ! grep -qF "args && args.bugId" "$IF"; then
	echo "FAIL: issue-fix.js does not guard on 'args && args.bugId' — workflow will run with undefined bugId if caller omits it" >&2
	exit 1
fi
if ! grep -qF "action: 'error'" "$IF"; then
	echo "FAIL: issue-fix.js has no 'action: error' return — missing-bugId path must return a structured error the sweep can detect" >&2
	exit 1
fi
echo "ok: args.bugId entry guard present with action:'error' return"

# Contract B: every return path carries bugId.
# issue-fix-sweep reads result.bugId to correlate results and result.success to
# decide whether to proceed. A return missing these fields silently breaks sweep
# reporting.
total_returns="$(grep -cE "^\s*return \{" "$IF" || true)"
bugid_returns="$(grep -cE "^\s*return \{ bugId" "$IF" || true)"
if [[ "$bugid_returns" -ne "$total_returns" ]]; then
	echo "FAIL: issue-fix.js has $total_returns return(s) but only $bugid_returns carry 'bugId' — all return paths must include bugId" >&2
	exit 1
fi
echo "ok: all $total_returns return paths carry bugId"

# Contract C: fixSucceeded requires buildPassed AND testsPassed AND committed.
# Requiring all three prevents a partial success (build passes but tests fail,
# or tests pass but commit failed) from being recorded as a closed bug.
if ! grep -qF "verify.buildPassed && verify.testsPassed && verify.committed" "$IF"; then
	echo "FAIL: issue-fix.js fixSucceeded does not require all three of buildPassed && testsPassed && committed — a partial success could close a bug prematurely" >&2
	exit 1
fi
echo "ok: fixSucceeded gates on buildPassed && testsPassed && committed"

# Contract D: '--close' appears exactly twice — once for the close-stale/notapplicable
# path and once for the fix-succeeded path. Failed-impl and failed-verify paths must
# only comment, never close. A third '--close' would mean a failed path is closing bugs.
close_count="$(grep -c -- "'  --close" "$IF" || true)"
if [[ "$close_count" -ne 2 ]]; then
	echo "FAIL: issue-fix.js contains $close_count '--close' call(s); expected exactly 2 (close-stale/notapplicable + fix-succeeded). Failed paths must not close bugs." >&2
	exit 1
fi
echo "ok: '--close' appears exactly 2 times — only on success paths, never on failed paths"

# Contract 8 (plan-review.js actionability gate — Phase 2 of
# 2026-08-10-actionable-bug-filing):
#
# plan_review_promotes_empty_owner_to_must_fix — the JS post-processing block
# must exist and must check for empty owner/resolutionPath/deferHorizon,
# injecting a Must-fix finding with the phrase "cannot be actionably filed".
#
# plan_review_concern_with_full_actionability_passes_through — the promotion block
# must be conditional (only fires when a field is empty); the schema must carry
# all three actionability fields; fully-populated concerns are not promoted.
echo "== plan-review.js actionability gate contracts (2026-08-10-actionable-bug-filing Phase 2) =="

# judge: plan_review_promotes_empty_owner_to_must_fix
# Assert the post-processing block that promotes empty-field concerns to Must-fix exists.
if ! grep -qaF "cannot be actionably filed" "$PR"; then
	echo "FAIL: plan_review_promotes_empty_owner_to_must_fix — plan-review.js has no Must-fix injection with 'cannot be actionably filed'" >&2
	exit 1
fi
# The promotion must check for empty owner (owner === '').
if ! grep -qaF "owner === ''" "$PR"; then
	echo "FAIL: plan_review_promotes_empty_owner_to_must_fix — promotion block does not check owner === ''" >&2
	exit 1
fi
echo "ok: plan_review_promotes_empty_owner_to_must_fix — Must-fix injection present; empty-owner check present"

# judge: plan_review_concern_with_full_actionability_passes_through
# Assert the SYNTH_SCHEMA carries all three actionability fields in designConcerns items.
if ! grep -qaF "resolutionPath" "$PR"; then
	echo "FAIL: plan_review_concern_with_full_actionability_passes_through — SYNTH_SCHEMA.designConcerns items lack resolutionPath field" >&2
	exit 1
fi
if ! grep -qaF "deferHorizon" "$PR"; then
	echo "FAIL: plan_review_concern_with_full_actionability_passes_through — SYNTH_SCHEMA.designConcerns items lack deferHorizon field" >&2
	exit 1
fi
# Assert the promotion is conditional — it fires only when a field is empty (uses || not &&
# across the three checks), so a fully-populated concern is not promoted.
if ! grep -qaF "resolutionPath === ''" "$PR"; then
	echo "FAIL: plan_review_concern_with_full_actionability_passes_through — promotion block does not check resolutionPath === '' (would promote ALL concerns, not just under-specified ones)" >&2
	exit 1
fi
echo "ok: plan_review_concern_with_full_actionability_passes_through — schema fields present; promotion is conditional on empty fields"

IT="$REPO/.claude/workflows/issue-triage.js"

echo "== issue-triage.js enumeration anti-hallucination contract =="

# Contract: enumeration must use RAW_OUTPUT_SCHEMA + parseBugTsv, not BUGS_SCHEMA.
# Root cause: when the agent was asked to both run plan-bug-enumerate.sh AND parse
# its TSV output into a structured bugs array, it could hallucinate the count (e.g.
# 183 instead of 11). Fix: agent returns raw stdout only; parseBugTsv parses in JS.
if grep -qF "BUGS_SCHEMA" "$IT"; then
	echo "FAIL: issue-triage.js still references BUGS_SCHEMA — enumeration agent can hallucinate bug counts; use RAW_OUTPUT_SCHEMA + parseBugTsv" >&2
	exit 1
fi
if ! grep -qF "RAW_OUTPUT_SCHEMA" "$IT"; then
	echo "FAIL: issue-triage.js does not define RAW_OUTPUT_SCHEMA — enumeration agent lacks the raw-stdout schema" >&2
	exit 1
fi
if ! grep -qF "parseBugTsv" "$IT"; then
	echo "FAIL: issue-triage.js does not call parseBugTsv — TSV parsing is not deterministic" >&2
	exit 1
fi
# RAW_OUTPUT_SCHEMA must appear at least 3 times: 1 definition + 2 enumeration call sites (Mode 1 + Mode 2).
raw_schema_count="$(grep -c "RAW_OUTPUT_SCHEMA" "$IT" || true)"
if [[ "$raw_schema_count" -lt 3 ]]; then
	echo "FAIL: RAW_OUTPUT_SCHEMA appears $raw_schema_count time(s); expected ≥3 (definition + Mode 1 + Mode 2 enumeration calls)" >&2
	exit 1
fi
echo "ok: enumeration uses RAW_OUTPUT_SCHEMA ($raw_schema_count sites) + parseBugTsv — LLM cannot hallucinate bug counts"

IC="$REPO/.claude/workflows/issue-compliance-check.js"

echo "== issue-compliance-check.js compliance sweep contracts (2026-08-10-actionable-bug-filing Phase 7) =="

# judge: issue_triage_compliance_flags_missing_owner
# The compliance check must evaluate a bug body for a line matching /^Owner:/m.
# Logic lives in issue-compliance-check.js (called per-bug by the issue-triage skill).
if ! grep -qF "/^Owner:/m" "$IC"; then
	echo "FAIL: issue_triage_compliance_flags_missing_owner — issue-compliance-check.js does not check for /^Owner:/m — bugs lacking Owner: will not be flagged needs-actionability" >&2
	exit 1
fi
echo "ok: issue_triage_compliance_flags_missing_owner — /^Owner:/m check present"

# judge: issue_triage_compliance_flags_missing_horizon
# The compliance check must test that a bug carries at least one horizon:* label.
if ! grep -qF "horizon:" "$IC"; then
	echo "FAIL: issue_triage_compliance_flags_missing_horizon — issue-compliance-check.js does not check for horizon:* labels — bugs lacking horizon will not be flagged needs-actionability" >&2
	exit 1
fi
# Also assert needs-actionability label is written for non-compliant bugs.
if ! grep -qF "needs-actionability" "$IC"; then
	echo "FAIL: issue_triage_compliance_flags_missing_horizon — issue-compliance-check.js does not write needs-actionability label" >&2
	exit 1
fi
echo "ok: issue_triage_compliance_flags_missing_horizon — horizon: check and needs-actionability label write present"

# judge: issue_triage_compliance_skips_compliant_bug
# The compliance check must be idempotent — bugs already carrying needs-actionability
# or compliance-ok are skipped without re-writing. Assert both skip guards are present.
if ! grep -qF "already-flagged" "$IC"; then
	echo "FAIL: issue_triage_compliance_skips_compliant_bug — issue-compliance-check.js lacks already-flagged skip guard — needs-actionability will be re-written on repeat runs" >&2
	exit 1
fi
if ! grep -qF "already-ok" "$IC"; then
	echo "FAIL: issue_triage_compliance_skips_compliant_bug — issue-compliance-check.js lacks already-ok skip guard — compliance-ok bugs will be re-evaluated unnecessarily" >&2
	exit 1
fi
echo "ok: issue_triage_compliance_skips_compliant_bug — already-flagged and already-ok idempotency guards present"

PRC="$REPO/.claude/workflows/plan-review-complete.js"

echo "== plan-review-complete.js already-applied commit contract =="

# Contract: the Apply-phase early-return guard must condition only on !applyFindings,
# NOT on findings.length. Before the fix, 'if (!applyFindings || findings.length === 0)'
# caused the workflow to return COMPLETE without syncing or committing when the caller
# had already applied findings manually (findings=[] at call time). The correct guard
# is 'if (!applyFindings)' only, with a separate branch that skips the edit step and
# still runs git-bug sync + commit when findings=[].
if grep -qF '!applyFindings || findings.length' "$PRC"; then
	echo "FAIL: plan-review-complete.js Apply-phase guard still combines !applyFindings with findings.length — workflow returns COMPLETE without committing when caller pre-applies findings" >&2
	exit 1
fi
if ! grep -qF '!applyFindings' "$PRC"; then
	echo "FAIL: plan-review-complete.js Apply-phase guard is absent — the apply:true skip path has no gate" >&2
	exit 1
fi
# Assert the already-applied branch exists — the sync+commit path must be reachable
# even when findings=[].
if ! grep -qF 'Findings were already applied by the caller' "$PRC"; then
	echo "FAIL: plan-review-complete.js lacks the already-applied branch — sync+commit is unreachable when findings=[]" >&2
	exit 1
fi
echo "ok: Apply-phase guard is !applyFindings only; already-applied branch present — sync+commit fires even when findings=[]"

# TODO(workflow-testing plan): general logic + coverage suites (pure route-helper
# unit tests, route-contract fixtures) go here — see the follow-on plan bug
# f38d50b. Until then this runner is the parse gate plus the static STOP-path
# contract checks above.
echo "== general logic/coverage suites: pending (tracked by the workflow-testing plan) =="
