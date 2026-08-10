# Actionable Bug Filing

> **Release:** patch
> **Landed:** 0.4.19

---

## Overview

Skills that open bugs (`plan-review`, `code-review`, `phase-implement`, `session-audit`) do so at the moment of highest context, then the context evaporates. Weeks later, `issue-fix-sweep` encounters a bug whose referenced code may or may not still exist and whose fix path is unclear — so it closes it stale. This plan stops that leak by requiring every `kind:bug` filing to answer three questions at creation time: **who** owns it, **how** it can be resolved, and **when** it should be addressed. If a skill cannot answer these questions, it cannot file the bug — the obligation to make that judgment stays with the filer while they still have context.

### Delivered vs. deferred

| Area | Before this plan | After this plan |
|---|---|---|
| `issue-create.sh` | Accepts `kind:bug` with only title + body | Requires `--owner`, `--resolution-path`, `--defer-horizon`; exits with error if any absent |
| `plan-review` design concerns | Filed as `design` bugs, often unresolvable | Workflow derives actionability fields; unresolvable concerns → Must-fix finding (plan blocked) |
| `code-review` + `markdown-review` out-of-scope findings | Filed via raw `git bug bug new` (code-review) or bare `/issue-create` (markdown-review) without structured metadata | Filed via `/issue-create` with required fields; unactionable findings noted in report only |
| `phase-implement` deferred findings | Filed via raw `git bug bug new` | Filed via `/issue-create` with required fields and suggested defaults |
| `session-audit` + `session-refine` deferred-work filings | Filed via `/issue-create` without actionability | Filed via `/issue-create` with required fields |
| `issue-triage` | Labels priority only | Also checks actionability compliance; flags non-compliant bugs `needs-actionability` |

### Unchanged behaviors

- `kind:plan` creation: no actionability fields required (plans have their own lifecycle)
- `--force-create` flag: still skips duplicate check; does NOT bypass actionability gate
- Existing open bugs: retroactively flagged by triage as `needs-actionability` but never auto-closed — human decision required
- `issue-fix` stale-close criterion: unchanged; richer bug bodies naturally inform better judgments

---

## Non-Goals

- No changes to Swift source files — this is a pure process plan
- No auto-close of existing non-compliant bugs — triage flags, humans decide
- No changes to `kind:plan` creation lifecycle
- No enforcement in `issue-review` (update/close path) — only the creation path is gated

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `plan-review.js` synthesis agent leaves actionability fields blank for some concerns | Med | JS workflow converts any concern with empty `owner`/`resolutionPath`/`deferHorizon` to a Must-fix finding deterministically — model cannot silently drop the obligation |
| `phase-implement` Step 9's suggested defaults are wrong for a given phase | Low | Defaults are documented and agent-overridable; they are starting points, not hard-coded values |
| `issue-triage` compliance sweep is slow on large bug stores | Low | Compliance check is pure body-grep + label scan — no LLM call; runs at JS-speed after enumeration |
| Existing callers that bypass `issue-create.sh` (e.g. direct `git bug bug new` in phase-implement Step 9) continue filing without actionability | High (currently) | Phase 4–5 update those callsites; `code-review` will flag any remaining raw `git bug bug new` calls as violations after this plan lands |

---

## Global Constraints

- No Swift source changes — constraints below inherited by repo but not exercised
- `-warnings-as-errors` on all targets
- No `Combine`
- No force unwraps
- Bash-5 only (`#!/opt/homebrew/bin/bash`)
- Workflow scripts: JS harness only

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Hard gate vs. soft convention | Skills file bugs at high-context moments; without enforcement the fields won't be supplied | Soft (skill-level convention only); hard gate at `issue-create.sh`; hybrid (warn + triage flag) | Hard gate at `issue-create.sh` — the filer has the most context right now; forcing the answer there is the only option that doesn't produce stale metadata |
| D2 | Unresolvable `plan-review` concern: promote to Must-fix vs. ask user vs. drop | Workflow runs headless and cannot always determine actionability from plan text | Ask user inline (blocks headless runs); drop concern (loses signal); promote to Must-fix (forces author to answer) | Promote to Must-fix: "Design concern cannot be actionably filed — clarify owner, resolution path, and horizon before the plan can proceed." Plan cannot be approved until the author resolves it. |
| D3 | Storage format for actionability fields | Need filterable horizon, rich-text owner and path | All labels; body lines only; hybrid (horizon as label, owner+path in body) | Hybrid: `horizon:<value>` as a git-bug label (filterable by triage and sweep); `Owner:` and `Resolution:` as structured lines in the bug body (prose-capable, grep-able) |
| D4 | `defer-horizon` vocabulary | Needs to cover the range from "next morning" to "never, but acknowledged" | Free text; fixed enum; free text with recommended values | Fixed enum: `next-session \| next-plan \| next-minor \| next-major \| open`. `open` = explicitly no deadline — not forgotten, not stale by default |

### D1 — Hard gate at `issue-create.sh`

The fundamental problem is that context is richest at the moment of filing and decays rapidly. A soft convention (skill prose only) will be skipped under time pressure — exactly when the most bugs are filed. A hard gate at the script layer makes compliance unavoidable: the filer must supply the fields or the script exits with an instructive error message. The cost is friction; the benefit is that every filed bug is immediately actionable. For the rare case where the filer genuinely cannot answer (e.g., a design concern with no obvious owner), the correct outcome is _don't file the bug_ — note it in the review output as an informational observation instead.

### D2 — Promote unresolvable concerns to Must-fix

`plan-review.js` runs headless inside a workflow. Asking the user interactively would block all headless runs. Dropping concerns silently loses signal. Promoting to Must-fix forces the plan author to resolve the ambiguity before the plan can be approved — this is the right assignment of responsibility. The author knows the plan's context; the workflow does not.

### D3 — Hybrid storage

`horizon:<value>` as a label enables `plan-bug-enumerate.sh` and `issue-triage.js` to filter or group bugs by horizon without parsing body text. `Owner:` and `Resolution:` as structured body lines support prose that wouldn't fit in a label (e.g., "Resolution: Scope-out of Plan foo Phase 3; address as Phase 2 of the follow-on bar plan"). Body lines are grep-able from shell and readable by `issue-fix` agents.

### D4 — Fixed enum for `defer-horizon`

Free text would make the triage compliance check a regex match — fragile and hard to validate. A fixed enum allows exact label comparison. `open` as a valid value is deliberate: it acknowledges that some well-understood design debts have no deadline. `issue-fix` should not treat `horizon:open` bugs as implicitly stale; the body's `Resolution:` line provides the context needed to assess whether the bug is still relevant.

---

## Architectural Notes

This plan introduces no new architectural constraints on the Swift library. All changes are to `.claude/` skill files, workflow scripts, and the `issue-create.sh` script. The hard gate is a new invariant on the bug creation path, not on the Swift codebase.

The actionability fields form a structured contract:

```text
Owner: <person | role | plan-slug>
Resolution: <how to fix — prose, skill to invoke, or plan to create>
```

plus label `horizon:next-session|next-plan|next-minor|next-major|open`.

This contract is checked at creation time by `issue-create.sh` and at triage time by `issue-triage.js`.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| `issue-create.sh` hard gate | 1 | Add `--owner`, `--resolution-path`, `--defer-horizon` flags; add validation block | Call `issue-create.sh --kind bug --title T` without flags → non-zero exit + instructive error |
| `plan-review` unresolvable concern → Must-fix | 2 | Extend `SYNTH_SCHEMA.designConcerns`; add JS promotion logic; update synthesis agent prompt | Run `plan-review` on a plan with a deliberately vague design concern; verify Must-fix finding appears |
| `plan-review` skill files concerns with actionability | 3 | Update `post-review-actions.md` §3 to pass all three fields | Inspect a newly filed design-concern bug; confirm `Owner:`, `Resolution:`, `horizon:*` label present |
| `code-review` + `markdown-review` out-of-scope filings use `/issue-create` | 4 | Replace raw `git bug` calls in `code-review/SKILL.md`; update `agent-brief.md` and `markdown-review/SKILL.md` | Inspect a filed out-of-scope bug; confirm actionability fields present |
| `phase-implement` deferred findings use `/issue-create` | 5 | Replace Step 9 raw `git bug` calls with `/issue-create`; document suggested defaults | Inspect a filed deferred finding; confirm actionability fields present |
| `session-audit` + `session-refine` filings use actionability | 6 | Update both SKILL.md deferred-work / LANG_GATE filing sections | Inspect a session-audit-filed bug; confirm actionability fields present |
| `issue-triage` flags non-compliant bugs | 7 | Add compliance sweep to `issue-triage.js`; add `needs-actionability` label path | Run triage on a store with old-style bugs; confirm `needs-actionability` label appears |

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree |
| 1 | `issue-create.sh` hard gate | Script validates `--owner`, `--resolution-path`, `--defer-horizon`; SKILL.md updated |
| 2 | `plan-review.js` workflow | `designConcerns` schema gains actionability fields; unresolvable → Must-fix |
| 3 | `plan-review` skill | `post-review-actions.md` updated to pass actionability fields to `/issue-create` |
| 4 | `code-review` + `markdown-review` skills | Out-of-scope filing switched to `/issue-create` with required fields |
| 5 | `phase-implement` skill | Step 9 switched to `/issue-create`; defaults documented |
| 6 | `session-audit` + `session-refine` skills | Deferred-work filing updated to require actionability fields |
| 7 | `issue-triage` compliance sweep | `needs-actionability` flagging for non-compliant existing bugs |
| 8 | Exports, Docs, CHANGELOG | Public API, DocC, Vision.md corrections, skills, CHANGELOG |
| 9 | Commit & Tag | Plan commit; release kind recorded; **version tag at land** |

---

## Phase 0 — Housekeeping

### Goal

Leave a clean tree before Phase 1.

### Prerequisites

No prerequisite (first plan in this slot's queue).

> Judge: exempt — housekeeping phase has no testable unit.

### Steps

1. Run the branch preflight: `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`
2. Confirm working tree is clean.

### Checklist

- [x] Working tree clean after commit
- [x] No annotated release tag created in this phase

---

## Phase 1 — `issue-create.sh` hard gate

### Goal

Make `issue-create.sh` reject any `kind:bug` filing that does not supply `--owner`, `--resolution-path`, and `--defer-horizon`.

### Interfaces

- **Consumes:** `issue-create.sh` current arg-parsing block (lines 59–121)
- **Produces:** Three new required flags parsed and validated; `Owner:` + `Resolution:` prepended to bug body; `horizon:<value>` label added; `issue-create` SKILL.md updated

### Prerequisites

Phase 0 checklist all `[x]`.

### Judge

- `issue_create_rejects_missing_owner` — call `issue-create.sh --kind bug --title T --resolution-path R --defer-horizon next-plan` (no `--owner`) → exit non-zero with message containing "owner"
- `issue_create_rejects_missing_resolution_path` — analogous missing `--resolution-path`
- `issue_create_rejects_missing_defer_horizon` — analogous missing `--defer-horizon`
- `issue_create_rejects_invalid_horizon` — `--defer-horizon someday` → exit non-zero with message listing valid values
- `issue_create_body_contains_owner_line` — successful call → bug body contains `Owner:` line
- `issue_create_body_contains_resolution_line` — successful call → bug body contains `Resolution:` line

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. Add three new arg-parse cases to the `while [[ $# -gt 0 ]]` block in `issue-create.sh`:
   - `--owner TEXT` → `OWNER="$2"`
   - `--resolution-path TEXT` → `RESOLUTION_PATH="$2"`
   - `--defer-horizon VALUE` → `DEFER_HORIZON="$2"` (validate against enum below)

2. Add validation in the `bug)` case, after the existing `--priority` validation:

   ```bash
   [[ -n "$OWNER" ]] || die "kind:bug requires --owner (who is responsible for resolution)"
   [[ -n "$RESOLUTION_PATH" ]] || die "kind:bug requires --resolution-path (how this gets fixed)"
   [[ -n "$DEFER_HORIZON" ]] || die "kind:bug requires --defer-horizon (next-session|next-plan|next-minor|next-major|open)"
   case "$DEFER_HORIZON" in
       next-session|next-plan|next-minor|next-major|open) ;;
       *) die "--defer-horizon '$DEFER_HORIZON' is not valid. Must be one of: next-session next-plan next-minor next-major open" ;;
   esac
   ```

3. Prepend `Owner:` and `Resolution:` to the bug body before passing to `file-bug.sh`:

   ```bash
   BODY="Owner: ${OWNER}\nResolution: ${RESOLUTION_PATH}\n\n${BODY:-$TITLE}"
   ```

4. Add `horizon:${DEFER_HORIZON}` to `LABELS_EXTRA` before building `file_bug_args`.

5. Update the `# usage:` comment at the top of `issue-create.sh` to document the three new required flags.

6. Update `issue-create/SKILL.md`:
   - Add `--owner`, `--resolution-path`, `--defer-horizon` to the flag table
   - Add a "Actionability fields" section documenting the three fields and `defer-horizon` enum values
   - Update the `usage:` example

### Checklist

- [x] `issue-create.sh` exits non-zero without any of the three required flags
- [x] Error message for each missing flag names the missing flag by name
- [x] `--defer-horizon invalid-value` exits non-zero with the valid-values list
- [x] Successful call produces bug body with `Owner:` line
- [x] Successful call produces bug body with `Resolution:` line
- [x] Successful call produces `horizon:<value>` label on the bug
- [x] `issue-create` SKILL.md updated with new flag table and enum values
- [x] `--force-create` still works (skips dedup; does not skip actionability)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — `plan-review.js` workflow

### Goal

Extend the `designConcerns` schema to carry actionability fields, and deterministically promote unresolvable concerns to Must-fix findings in the JS workflow layer.

### Interfaces

- **Consumes:** `SYNTH_SCHEMA.designConcerns` (items have `{item, rationale}`)
- **Produces:** Items gain `{owner, resolutionPath, deferHorizon}` (required); JS post-processing converts zero-value fields to Must-fix findings; synthesis agent prompt updated

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- `plan_review_promotes_empty_owner_to_must_fix` — workflow's JS post-process step: a `designConcern` with `owner: ""` is converted to a Must-fix finding whose text includes "cannot be actionably filed"
- `plan_review_concern_with_full_actionability_passes_through` — concern with all three fields populated is returned in `designConcerns` unchanged (not promoted to Must-fix)

> These must fail (RED) before implementation; pass (GREEN) after.

### Steps

1. Extend `SYNTH_SCHEMA.designConcerns.items` in `plan-review.js`:

   ```js
   properties: {
     item: { type: 'string' },
     rationale: { type: 'string' },
     owner: { type: 'string' },
     resolutionPath: { type: 'string' },
     deferHorizon: { type: 'string', enum: ['next-session', 'next-plan', 'next-minor', 'next-major', 'open', ''] },
   },
   required: ['item', 'rationale', 'owner', 'resolutionPath', 'deferHorizon'],
   ```

2. Update the synthesis agent prompt to require actionability for each `designConcern`:

   ```text
   For each design concern, also supply:
   - owner: who is responsible (person, role, or plan slug); empty string if genuinely unknown
   - resolutionPath: how this gets fixed (prose, e.g. "file a follow-on plan for X"); empty string if unknown
   - deferHorizon: one of next-session|next-plan|next-minor|next-major|open|'' (empty if unknown)
   If any of these cannot be determined from the plan context, leave them as empty strings — the
   workflow will promote that concern to a Must-fix finding requiring author clarification.
   ```

3. After the synthesis agent returns, add a JS post-processing step before building the final result. For each concern where `owner === '' || resolutionPath === '' || deferHorizon === ''`:
   - Remove it from `designConcerns`
   - Inject a Must-fix finding into `findings`:

     ```js
     {
       priority: 'Must fix',
       item: `Design concern "${concern.item}" cannot be actionably filed — supply owner, resolution path, and defer horizon before this plan can proceed.`,
       location: 'plan-review: actionability gate',
     }
     ```

   - If any such promotion happens, set `verdict` to `'Needs fixes before implementation'` (override any clean verdict).

### Checklist

- [x] `SYNTH_SCHEMA.designConcerns` items require `owner`, `resolutionPath`, `deferHorizon`
- [x] Synthesis agent prompt asks for actionability fields with empty-string fallback
- [x] JS post-processing promotes empty-field concerns to Must-fix
- [x] Verdict overridden to `Needs fixes before implementation` when any promotion occurs
- [x] Fully-populated concerns pass through to `designConcerns` unchanged
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — `plan-review` skill

### Goal

Update `post-review-actions.md` so that every `/issue-create` call for a `designConcern` passes the three required actionability fields from the concern object returned by the workflow.

### Interfaces

- **Consumes:** `designConcerns` array from `plan-review.js` (each item now has `owner`, `resolutionPath`, `deferHorizon`)
- **Produces:** Updated `post-review-actions.md` §3 with explicit flag usage; updated `plan-review/SKILL.md` §On workflow completion step 2

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- `plan_review_skill_filing_template_contains_owner_flag` — grep `post-review-actions.md` for `--owner` → match found
- `plan_review_skill_filing_template_contains_resolution_flag` — grep for `--resolution-path` → match found
- `plan_review_skill_filing_template_contains_horizon_flag` — grep for `--defer-horizon` → match found

> These must fail (RED) before the edit; pass (GREEN) after.

### Steps

1. In `post-review-actions.md` §3, replace the current `/issue-create` prose with an explicit invocation template:

   ```text
   For each `designConcern` entry (those with all three actionability fields populated), invoke:
   /opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
     --kind bug \
     --title "<concern.item>" \
     --body "<concern.rationale>" \
     --label design \
     --owner "<concern.owner>" \
     --resolution-path "<concern.resolutionPath>" \
     --defer-horizon "<concern.deferHorizon>" \
     --force-create
   ```

   Note: by Phase 2, unresolvable concerns have been promoted to Must-fix findings; only fully-populated concerns reach this step. `--force-create` is appropriate here (caller context is novel).

2. Update `plan-review/SKILL.md` §On workflow completion step 2 to reference the new template in `post-review-actions.md` and note that concerns with empty fields are now Must-fix findings (not filed as bugs).

### Checklist

- [x] `post-review-actions.md` §3 shows explicit invocation template with all three flags
- [x] `plan-review/SKILL.md` §2 updated to note Must-fix promotion for unresolvable concerns
- [x] `--force-create` used in the template (appropriate for automated pipeline calls)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — `code-review` + `markdown-review` skills

### Goal

Replace raw `git bug bug new` calls in `code-review`'s out-of-scope filing path with `/issue-create`, require the review agent to supply actionability fields per finding, and apply the same update to `markdown-review`. Findings without actionability appear in the OUT-OF-SCOPE report section but are not filed as bugs.

### Interfaces

- **Consumes:** `code-review/SKILL.md` "Out-of-scope findings" section; `code-review/references/agent-brief.md` OUT-OF-SCOPE section; `markdown-review/SKILL.md` out-of-scope paragraph
- **Produces:** Updated `code-review/SKILL.md` and `agent-brief.md` with `/issue-create` template and actionability fields; updated `markdown-review/SKILL.md` with the same requirement

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- `code_review_skill_no_raw_git_bug_new` — grep `code-review/SKILL.md` for `git bug bug new` → no match
- `code_review_agent_brief_out_of_scope_has_owner_field` — grep `agent-brief.md` for `Owner:` in OUT-OF-SCOPE context → match found
- `markdown_review_skill_has_owner_flag` — grep `markdown-review/SKILL.md` for `--owner` → match found

> These must fail (RED) before the edit; pass (GREEN) after.

### Steps

1. In `code-review/SKILL.md`, replace the "Out-of-scope findings" section's `git bug bug new` block with:

   ```text
   After receiving all agent reports, file each out-of-scope finding that has full actionability via
   `/issue-create`. For findings where owner, resolution path, or horizon cannot be determined,
   include them in the review report's OUT-OF-SCOPE section as informational notes only — do not file.

   /opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
     --kind bug \
     --title "<SHORT TITLE>" \
     --body "Noticed during code review.\n\nFile: <file:line>\nIssue: <description>" \
     --label out-of-scope \
     --owner "<OWNER>" \
     --resolution-path "<HOW TO FIX>" \
     --defer-horizon "<HORIZON>" \
     --force-create
   ```

2. Update `code-review/references/agent-brief.md` OUT-OF-SCOPE section to include three new required fields per finding:

   ```text
   OUT-OF-SCOPE:
   FILE: Sources/Foo.swift:42
   ISSUE: <description>
   REASON: <why it should eventually be fixed>
   OWNER: <person | role | plan slug>
   RESOLUTION: <how to fix — prose>
   HORIZON: next-session|next-plan|next-minor|next-major|open|unknown
   ```

   Add: "If OWNER, RESOLUTION, or HORIZON is 'unknown', the orchestrating agent includes the finding in the report but does NOT file it as a bug."

3. In `markdown-review/SKILL.md`, update the out-of-scope paragraph to require actionability fields before filing via `/issue-create`, using the same "unknown → report only, don't file" rule.

### Checklist

- [x] `code-review/SKILL.md` has no `git bug bug new` calls
- [x] `code-review/SKILL.md` uses `/issue-create` template with all three required flags
- [x] `agent-brief.md` OUT-OF-SCOPE format includes OWNER, RESOLUTION, HORIZON fields
- [x] `agent-brief.md` documents the "unknown → report only, don't file" rule
- [x] `markdown-review/SKILL.md` out-of-scope paragraph updated to require actionability fields
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — `phase-implement` skill

### Goal

Replace Step 9's raw `git bug bug new` calls with `/issue-create`, and document suggested defaults for the three required fields.

### Interfaces

- **Consumes:** `phase-implement/SKILL.md` Step 9 "File deferred findings"
- **Produces:** Step 9 updated to use `/issue-create` with required fields and suggested defaults

### Prerequisites

Phase 4 checklist all `[x]`.

### Judge

- `phase_implement_step9_no_raw_git_bug_new` — grep `phase-implement/SKILL.md` for `git bug bug new` → no match (or only in comments)
- `phase_implement_step9_has_issue_create_call` — grep for `issue-create.sh` → match found in Step 9

> These must fail (RED) before the edit; pass (GREEN) after.

### Steps

1. In `phase-implement/SKILL.md` Step 9 "File deferred findings", replace the two `git bug bug new` + `git bug bug label new` blocks with:

   ```bash
   /opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
     --kind bug \
     --title "<SHORT TITLE>" \
     --body "Noticed during Plan $PLAN Phase $PHASE.\n\nFile: <file:line>\nIssue: <description>" \
     --label out-of-scope \
     --owner "<PLAN_SLUG>" \
     --resolution-path "Scope-out of $PLAN Phase $PHASE; address in a follow-on phase or plan" \
     --defer-horizon next-plan \
     --force-create
   ```

   Document suggested defaults explicitly:
   - `--owner`: the current plan slug (e.g. `2026-08-10-actionable-bug-filing`)
   - `--resolution-path`: "Scope-out of [plan] Phase [N]; address in follow-on phase or plan"
   - `--defer-horizon`: `next-plan` (for out-of-scope) or `next-session` (for quick fixes)

2. Apply the same update to the "deliberate scope decision" `deferred` bug filing block.

### Checklist

- [x] Step 9 has no raw `git bug bug new` calls
- [x] Step 9 uses `/issue-create` for both out-of-scope and deferred findings
- [x] Suggested defaults are documented inline
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — `session-audit` + `session-refine` skills

### Goal

Update `session-audit/SKILL.md` and `session-refine/SKILL.md` deferred-work filing sections to require actionability fields.

### Interfaces

- **Consumes:** `session-audit/SKILL.md` "Before closing the audit" paragraph; `session-refine/SKILL.md` `LANG_GATE` `/issue-create` invocation
- **Produces:** Both files updated with `/issue-create` template and suggested defaults for session-end context

### Prerequisites

Phase 5 checklist all `[x]`.

### Judge

- `session_audit_skill_has_actionability_template` — grep `session-audit/SKILL.md` for `--defer-horizon` → match found
- `session_refine_skill_has_actionability_template` — grep `session-refine/SKILL.md` for `--defer-horizon` → match found

> Must fail (RED) before edit; pass (GREEN) after.

### Steps

1. In `session-audit/SKILL.md`, locate the "Before closing the audit" paragraph that mentions `/issue-create` and `/learning-capture`. Update to:

   ```text
   Before closing the audit, run a deferred-work sweep: check whether any regression,
   out-of-scope issue, or non-obvious lesson surfaced without a corresponding `/issue-create`
   or `/learning-capture`. File them now if so, using the required actionability fields:

   /opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
     --kind bug \
     --title "<SHORT TITLE>" \
     --body "<what was noticed, where, why deferred>" \
     --owner "maintainer" \
     --resolution-path "<specific action: run /issue-fix, create plan for X, etc.>" \
     --defer-horizon next-session \
     --force-create

   Suggested defaults: --owner maintainer, --defer-horizon next-session. Override when the
   resolution path clearly belongs to a future plan (use next-plan) or is explicitly open-ended (use open).
   ```

2. In `session-refine/SKILL.md`, locate the `LANG_GATE` row's `/issue-create` invocation and update it to pass the three required flags. Suggested defaults: `--owner maintainer`, `--resolution-path "Extend language-gate hook: <description>"`, `--defer-horizon next-session`.

### Checklist

- [x] `session-audit/SKILL.md` deferred-work section uses `/issue-create` template with all three flags
- [x] Suggested defaults documented: `owner=maintainer`, `horizon=next-session`
- [x] `session-refine/SKILL.md` `LANG_GATE` path updated to pass all three required flags
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — `issue-triage` compliance sweep

### Goal

Add a compliance sweep to `issue-triage.js` that flags existing `kind:bug` entries lacking actionability fields with a `needs-actionability` label, and reports them separately.

### Interfaces

- **Consumes:** `issue-triage.js` current workflow; `plan-bug-enumerate.sh` output
- **Produces:** Updated workflow with compliance check; new `needs-actionability` label applied to non-compliant bugs via `git bug bug label new`; compliance section in triage report

### Prerequisites

Phase 6 checklist all `[x]`.

### Judge

- `issue_triage_compliance_flags_missing_owner` — given a bug whose body lacks `Owner:`, after triage run, bug carries `needs-actionability` label
- `issue_triage_compliance_flags_missing_horizon` — given a bug with no `horizon:*` label, bug carries `needs-actionability` label after triage
- `issue_triage_compliance_skips_compliant_bug` — given a bug with `Owner:`, `Resolution:`, and `horizon:next-plan`, triage does NOT add `needs-actionability`

> Must fail (RED) before edit; pass (GREEN) after.

### Steps

1. After the priority-labeling phase in `issue-triage.js`, add a compliance-sweep phase (pure JS, no LLM):

   For each enumerated open bug:
   - Read its body via `git bug bug show --format json <id>` (or equivalent)
   - Check: body contains line matching `/^Owner:/m` AND body contains `/^Resolution:/m` AND bug carries at least one `horizon:*` label
   - Non-compliant → add label `needs-actionability` via `git bug bug label new <id> needs-actionability`
   - Compliant OR already has `needs-actionability` → skip

2. Add a "Actionability Compliance" section to the triage report:

   ```text
   Actionability Compliance: N bugs flagged `needs-actionability` (missing Owner/Resolution/Horizon).
   These are NOT auto-closed. Run /issue-review on each to add fields or close manually.
   ```

   If zero non-compliant bugs, omit this section.

3. Update `issue-triage/SKILL.md` to document the new compliance sweep and `needs-actionability` label.

### Checklist

- [x] `issue-triage.js` compliance sweep runs after priority labeling
- [x] Non-compliant bugs carry `needs-actionability` label after a triage run
- [x] Compliant bugs not affected
- [x] Triage report includes compliance section (when non-compliant bugs exist)
- [x] `issue-triage/SKILL.md` documents `needs-actionability` label
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 8 — Exports, Docs, CHANGELOG

### Goal

Finalise documentation, add CHANGELOG entries, and run context-review.

### Prerequisites

Phase 7 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. No new Swift public API — skip symbol documentation step.
2. Fix any Vision.md inconsistencies introduced by this plan.
3. Run `/context-review`; resolve all Must-fix items before proceeding.
4. Add a CHANGELOG entry for each phase completed in this plan.

### Checklist

- [x] Vision.md reflects current state (no stale references)
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entries added for all phases
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 9 — Commit & Tag

### Goal

Create the plan-final commit on the feature branch.

### Prerequisites

Phase 8 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit:

   ```text
   Plan 2026-08-10-actionable-bug-filing · Phase 9 — Commit & Tag

   Require --owner, --resolution-path, --defer-horizon on every kind:bug filing.
   plan-review.js promotes unresolvable concerns to Must-fix findings.
   code-review, phase-implement, session-audit all updated to use /issue-create
   with actionability fields. issue-triage flags non-compliant legacy bugs.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Implementation History

- `17f5e489` Plan 2026-08-10-actionable-bug-filing · Phase 0 — Housekeeping
- `860c49de` Plan 2026-08-10-actionable-bug-filing · Phase 1 · Judge — RED
- `5426eb49` Plan 2026-08-10-actionable-bug-filing · Phase 1 · GREEN
- `02c390f1` Plan 2026-08-10-actionable-bug-filing · Phase 1 — issue-create.sh hard gate
- `0d7123f7` Plan 2026-08-10-actionable-bug-filing · Phase 2 · Judge — RED
- `16e9b3c9` Plan 2026-08-10-actionable-bug-filing · Phase 2 — plan-review.js workflow
- `70c52040` Plan 2026-08-10-actionable-bug-filing · Phase 3 — plan-review skill
- `05405059` Plan 2026-08-10-actionable-bug-filing · Phase 4 — code-review + markdown-review skills
- `e10c092d` Plan 2026-08-10-actionable-bug-filing · Phase 4 — post-flight checklist and CHANGELOG
- `6620e611` Plan 2026-08-10-actionable-bug-filing · Phase 5 — phase-implement skill
- `ec236d3c` Plan 2026-08-10-actionable-bug-filing · Phase 6 — session-audit + session-refine skills
- `1b587895` Plan 2026-08-10-actionable-bug-filing · Phase 7 · Judge — RED
- `29ffe788` Plan 2026-08-10-actionable-bug-filing · Phase 7 — issue-triage compliance sweep
- `4df5fe59` Plan 2026-08-10-actionable-bug-filing · Phase 7 — workflow-review fixes
- `d9b9bd38` Plan 2026-08-10-actionable-bug-filing · Phase 8 — Exports, Docs, CHANGELOG
- `c710ee02` Plan 2026-08-10-actionable-bug-filing · Phase 9 — Commit & Tag
