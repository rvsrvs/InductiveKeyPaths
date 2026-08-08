---
name: verify
description: This skill should be used when a phase has been committed or files have been changed and a multi-dimensional review verdict is needed before proceeding.
allowed-tools: [Agent, Bash, Skill, Read]
---

# verify

Diamond orchestrator — fans out three review dimensions in parallel, synthesises a tiered verdict, fixes Should-fix items inline, and files git-bugs for Informational findings.

## Arguments

```text
/verify [--effort low|full] [--phase PLAN-PHASE] [--branch [BASE_REF]]
```

- `--effort low|full` — passed through to `code-review` (default: `low`)
- `--phase PLAN-PHASE` — e.g. `--phase 2.12/2`; enables the phase-review dimension and scopes the diff context to that phase's commit
- `--branch [BASE_REF]` — review all files changed in `BASE_REF..HEAD` (default base: `origin/master`). Use this when files are already pushed and nothing is staged — the standard post-push PR review context.

## Hard-stop conditions

Stop immediately and report an error — do not run any review dimension — when:

1. `scripts/get-verify-files.sh` exits with code 1 (no staged files, no `--phase` commit, and no `--branch` diff to inspect).
2. `--phase` is supplied and `scripts/check-plan-exists.sh <PLAN-PHASE>` prints `MISSING`.

Hard-stop message for condition 2: "Plan file plans/Plan<N>.md not found. Check the --phase argument."

## Pre-flight

- Run `/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-wiki-health.sh"` — exits 0 if wiki worktree absent (not an error); fails if wiki branch is wrong or worktree is empty

## Steps

0. Determine context.

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   PHASE_ARG="${PHASE_ARG:-}"
   BRANCH_ARG="${BRANCH_ARG:-}"   # set to BASE_REF value when --branch is supplied
   # Get files to review (exits 1 with error message if context is insufficient):
   FILES=$(/opt/homebrew/bin/bash "$REPO/.claude/skills/verify/scripts/get-verify-files.sh" \
     ${PHASE_ARG:+--phase "$PHASE_ARG"} \
     ${BRANCH_ARG:+--branch "$BRANCH_ARG"})
   # If --phase supplied, verify plan exists:
   if [[ -n "$PHASE_ARG" ]]; then
     PLAN_STATUS=$(/opt/homebrew/bin/bash "$REPO/.claude/skills/verify/scripts/check-plan-exists.sh" "$PHASE_ARG")
     if [[ "$PLAN_STATUS" == "MISSING" ]]; then
       echo "Plan file plans/Plan<N>.md not found. Check the --phase argument."
       exit 1
     fi
   fi
   ```

   Parse PLAN and PHASE_NUM from `--phase` when supplied (e.g. `2.12/2` → PLAN=`2.12`, PHASE_NUM=`2`).

   When `--branch` is supplied without a base ref, `BRANCH_ARG` is `origin/master`. When supplied with a ref (e.g. `--branch origin/main`), `BRANCH_ARG` is that ref.

1. Fan out three review dimensions in parallel.

   Dispatch all applicable dimensions simultaneously using the `parallel-agents` skill or equivalent. Do not wait for one dimension to complete before starting another.

   **Dimension A — code-review**

   Invoke `/code-review --effort <effort>` on the files identified in Step 0.

   **Dimension B — vision-consistency-review**

   Invoke `/vision-consistency-review` on the files identified in Step 0.

   **Dimension C — phase-review** (conditional)

   - When `--phase` is supplied: invoke `/phase-review <PLAN-PHASE>`.
   - When `--phase` is absent: skip this dimension. Note explicitly in the report: "Dimension C (phase-review) skipped — no --phase argument supplied."

   Do not skip silently — the report must always state whether Dimension C ran or was skipped and why.

2. Classify all findings.

   Collect every finding from all dimensions that ran. For each finding, assign a tier:

   | Tier | Criteria | Action |
   |---|---|---|
   | Must-fix | Blocking violation — incorrect code, missing artifact, test failure, migration constraint breach | Add to blocking list; verdict is NO-GO |
   | Should-fix | Clear improvement the reviewer flagged as non-blocking | Fix inline immediately (Step 3) |
   | Informational | Out-of-scope notice, style suggestion, or deferred observation | File a git-bug (Step 4); verdict unaffected |

   Deduplicate across dimensions: if the same file and same issue appear in two or more dimensions, treat them as one finding. Record which dimensions flagged it.

3. Fix Should-fix items inline.

   For each Should-fix finding:
   - Apply the fix to the affected file(s).
   - Re-invoke the affected standalone skill (e.g. `/code-review` or `/vision-consistency-review`) on the changed file to confirm the fix resolves the finding.
   - If the re-invoke returns clean: mark the item resolved.
   - If the re-invoke returns a new violation: escalate to Must-fix and add to the blocking list.

   **Fail-closed with a retry budget.** The fix → re-review loop for a single finding carries a
   bounded retry budget of **3** attempts. If a finding is still unresolved after the third
   fix → re-review cycle, do not keep retrying and do not soft-pass it: escalate the finding to
   Must-fix (verdict NO-GO) and record "retry budget exhausted" in its blocking entry. An
   exhausted loop terminates in an explicit blocking verdict, never a fabricated success — see
   `coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.3–17.4.

4. File Informational findings as bugs.

   For each Informational finding, invoke `/issue-create` with:
   - Title: short description of the finding
   - Body: file and line, description, noticed during Plan M Phase N

   No Informational finding may be silently dropped.

5. Return the verdict.

   After all Should-fix items are resolved (or escalated):

   - **GO** — no Must-fix items remain in the blocking list.
   - **NO-GO** — one or more Must-fix items remain.

   Report format:

   ```text
   VERDICT: GO | NO-GO

   DIMENSIONS RUN: code-review, vision-consistency-review[, phase-review]
   DIMENSION C: ran | skipped (no --phase supplied)

   MUST-FIX: <count>
   <list each with file, rule, and fix if known>

   SHOULD-FIX (resolved): <count>
   <list each with file and the fix applied>

   INFORMATIONAL (git-bugs filed): <count>
   <list each with bug ID>
   ```

   If all counts are zero: "No findings — all dimensions clean."

## Post-completion audit (optional)

After this skill completes, run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
