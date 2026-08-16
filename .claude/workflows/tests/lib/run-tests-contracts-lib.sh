#!/usr/bin/env bash
# when: sourced by run-tests.sh for additional static workflow contracts
# usage: source lib/run-tests-contracts-lib.sh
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
if [[ -n "${_RUN_TESTS_CONTRACTS_LIB_SOURCED:-}" ]]; then
    return 0
fi
_RUN_TESTS_CONTRACTS_LIB_SOURCED=1

run_tests_sa_sqescape() {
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
}

run_tests_pi_discover() {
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
}

run_tests_pr_prelanded() {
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
}

run_tests_issue_sweep() {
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
    run_tests_issue_sweep_priority_and_kind
}

run_tests_issue_sweep_priority_and_kind() {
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
}

run_tests_issue_fix() {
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
    run_tests_issue_fix_success_and_close
}

run_tests_issue_fix_success_and_close() {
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
}

