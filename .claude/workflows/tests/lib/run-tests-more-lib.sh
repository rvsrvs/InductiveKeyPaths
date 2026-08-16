#!/usr/bin/env bash
# when: sourced by run-tests.sh for additional static workflow contracts
# usage: source lib/run-tests-more-lib.sh
# portability: any
# approved: yes
# Source-only. No set -e.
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
if [[ -n "${_RUN_TESTS_MORE_LIB_SOURCED:-}" ]]; then
    return 0
fi
_RUN_TESTS_MORE_LIB_SOURCED=1

run_tests_pr_actionability() {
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
}

run_tests_issue_triage() {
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
}

run_tests_issue_compliance() {
    IC="$REPO/.claude/workflows/issue-compliance-check.js"
    # The three compliance rules were evicted from both dialects into one bash decision site
    # (HarnessRefactoring step A1, Rec A) — assert them where they now live.
    ICE="$REPO/.claude/scripts/issue-compliance-eval.sh"

    echo "== issue-compliance-check compliance sweep contracts (2026-08-10-actionable-bug-filing Phase 7) =="

    # judge: issue_triage_compliance_flags_missing_owner
    # The compliance check must evaluate a bug body for a line starting with Owner:.
    # Logic lives in issue-compliance-eval.sh, called by both the JS and the Rhai port.
    if [[ ! -f "$ICE" ]]; then
    	echo "FAIL: issue_triage_compliance_flags_missing_owner — $ICE is missing — neither dialect can evaluate compliance deterministically" >&2
    	exit 1
    fi
    if ! grep -qF 'has_line "$BODY" "Owner:"' "$ICE"; then
    	echo "FAIL: issue_triage_compliance_flags_missing_owner — issue-compliance-eval.sh does not check for an Owner: body line — bugs lacking Owner: will not be flagged needs-actionability" >&2
    	exit 1
    fi
    echo "ok: issue_triage_compliance_flags_missing_owner — Owner: body-line check present in issue-compliance-eval.sh"

    # judge: issue_triage_compliance_flags_missing_horizon
    # The compliance check must test that a bug carries at least one horizon:<value> label.
    if ! grep -qF "horizon:" "$ICE"; then
    	echo "FAIL: issue_triage_compliance_flags_missing_horizon — issue-compliance-eval.sh does not check for horizon:* labels — bugs lacking horizon will not be flagged needs-actionability" >&2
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
}

run_tests_prc() {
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
}

run_tests_pending() {
    # TODO(workflow-testing plan): general logic + coverage suites (pure route-helper
    # unit tests, route-contract fixtures) go here — see the follow-on plan bug
    # f38d50b. Until then this runner is the parse gate plus the static STOP-path
    # contract checks above.
    echo "== general logic/coverage suites: pending (tracked by the workflow-testing plan) =="
}

