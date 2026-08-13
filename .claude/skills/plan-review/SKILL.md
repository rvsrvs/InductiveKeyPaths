---
name: plan-review
description: This skill should be used when asked to review or evaluate a plan file before implementation begins.
---

# Review Plan

## Pre-flight — verify and rebase the worktree branch

Before anything else, run the branch-discipline gate with `--rebase` so the review runs on a
branch that is current with `origin/master`:

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

Non-zero → **HALT**. Do not resolve the plan target, launch the workflow, or touch any file.
Do not attempt to resolve it yourself.

---

## Step 0 — Plan-structure preflight

Before dimension fan-out, run the cheap structure grep. Non-zero is **Must fix** —
do not launch agents until it is clean:

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-plan-structure.sh" "$PLAN_ABS"
```

## Overview

Discoverable trigger for the `plan-review` orchestration — six evaluation dimensions in
parallel, an adversarial verify pass over every Must-fix, then a synthesized verdict. The
ground-truth prompts, schemas, and dedupe/verify/synthesize logic live in
`.claude/workflows/plan-review.js` (Grok: `.grok/workflows/plan-review.rhai`). On the Claude
host this skill executes that logic directly via foreground `Agent` tool calls (see
"Invoke the review" below) — never via the `Workflow` tool. On the Grok host it launches the
ported workflow. Either way, this skill then asks the user whether to apply fixes.

## Arguments

| Argument | Meaning |
|---|---|
| `<plan-slug>` | Plan to review. Omit to use the most-recent in-progress plan. |
| `--approve` | After review: auto-apply all Must-fix + Should-fix findings, commit the plan file, and import/reimport into git-bug + INDEX.md. Skips the consent gate. Must-fix items that cannot be auto-resolved halt and report rather than guess. |

Resolve `APPROVE=true` when `--approve` appears anywhere in the argument string; `APPROVE=false` otherwise.

## Target resolve

Resolve `PLAN`, `PLAN_FILE`, `PLAN_ABS`, `HARNESS`, and `WORKFLOW_PATH` by reading
`plans/INDEX.md` for the target plan slug. `HARNESS` is always
`.claude/workflows/plan-review.js`; `WORKFLOW_PATH` is its absolute path.

| Input form | Rule |
|---|---|
| `YYYY-MM-DD-<slug>` | Appends `.md` → `plans/<slug>.md` |
| Integer `N` | `plans/Plan<N>.md` (deprecated Dewey) |
| `N.M` | `plans/Plan<N>.<M>.md` (deprecated Dewey) |
| `*.md` filename | Used as-is |

If the argument is omitted, use the most recent un-landed plan in `plans/INDEX.md` (its last
`in-progress` row), regardless of naming scheme.

## Invoke the review

**Dual-dispatch (Claude vs Grok)** — contract: `.grok/workflows/README.md`.

```bash
HARNESS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/detect-agent-harness.sh" --print) \
  || { echo "Set AGENT_HARNESS=claude|grok"; exit 2; }
```

Missing `.claude/workflows/plan-review.js` (claude) or `.grok/workflows/plan-review.rhai`
(grok) for the detected host → fail-closed (do not hand-roll prompts from memory when the
ground-truth file exists but is unreadable for some other reason).

### Claude host — foreground dispatch (default, HARD)

**Never invoke `.claude/workflows/plan-review.js` via the `Workflow` tool.** A
background-dispatched workflow cannot surface a permission prompt to the user — an agent
inside it that needs approval for a tool call stalls silently with no way to recover short of
killing the run. Foreground dispatch keeps every prompt visible and answerable, and gives the
user live progress instead of a single terminal report.

Read `.claude/workflows/plan-review.js` in full before every review — it is the single source
of truth for `VERIFY_PREAMBLE`, the `DIMENSIONS` array (prompts + schemas), and the
dedupe/verify/synthesize logic. Do not paraphrase or improvise around its prompts; substitute
only the plan file path (`PLAN_ABS`). Execute its logic directly using the `Agent` tool:

1. **Review** — dispatch one foreground `Agent` call per entry in `DIMENSIONS`, all in a
   single message (true parallel fan-out). Each prompt is `d.prompt + VERIFY_PREAMBLE` plus an
   instruction that the agent's final message must be ONLY `{"findings": [...]}` matching
   `FINDINGS_SCHEMA`. Report each dimension's findings as it returns, not only once all have
   returned.
2. **Dedupe** — collapse `Must fix` findings across dimensions by `(item, location)`, exactly
   as `keyOf` does in `plan-review.js`.
3. **Verify** — dispatch one foreground `Agent` call per surviving Must-fix, in parallel,
   mirroring the Verify-phase prompt/schema in `plan-review.js` verbatim (adversarially try to
   REFUTE against actual repo state). Apply the returned verdict exactly as the workflow does:
   refuted + `drop` removes the finding; refuted + a revised priority downgrades it; not
   refuted keeps it Must fix.
4. **Synthesize** — dedupe the adjusted findings across dimensions, assign a verdict
   (`Ready to implement` / `Needs fixes before implementation` / `Needs revision`), and extract
   design concerns. This can be one more foreground `Agent` call mirroring the synthesize
   prompt in `plan-review.js`, or done inline once every input is in hand. Then apply the
   actionability gate from `plan-review.js` verbatim: a design concern with an empty `owner`,
   `resolutionPath`, or `deferHorizon` is promoted to a Must-fix finding instead of being filed.

Narrate phase transitions as you go ("dispatching N dimension agents…", "review phase done, N
Must-fix found, verifying…", "synthesizing…") so progress is visible throughout, not only at
the end. The result you produce must have the same shape the workflow would have returned —
`{status: 'COMPLETE', verdict, findings, designConcerns, plan, planFile}` — so the rest of this
skill (report, dispatch, apply) proceeds identically regardless of dispatch mode.

### Grok host — workflow tool

Invoke the ported workflow: `{name: 'plan-review', args: {plan: PLAN, planFile: '…'}}`. Print
the workflow run ID after launch so the user can `--resume` if the session is interrupted.

## On completion

Either dispatch mode ends with a status object shaped `{status, verdict, findings,
designConcerns, plan, planFile}` — foreground dispatch on the Claude host produces it directly
(see "Invoke the review" above); the Grok host gets it from the workflow's return value.

### `DISCOVER_ERROR`

Plan path empty or unreadable. Confirm the plan identifier / that the file exists under
`plans/`. Do not proceed.

### `COMPLETE` — report, gate, dispatch

Follow `references/post-review-actions.md` (navigation index) in sequence:

1. **Report** — print verdict and findings table per `references/post-review-report.md`
2. **Dispatch** — evaluate `APPROVE` once (single decision point) per `references/post-review-dispatch.md`:
   - `APPROVE=true` → skip consent gate; dispatch `plan-review-complete.js` with `apply: true`
   - `APPROVE=false` → run consent gate; dispatch based on answer

**Dual-dispatch (Claude vs Grok), same rule as the review phase above (HARD):** on the Claude
host, execute `plan-review-complete.js`'s logic directly via foreground `Agent` tool calls —
never via the background `Workflow` tool. A backgrounded run cannot surface a permission
prompt; a denied tool call (an `Edit`, a `git commit`) then stalls the run silently with all
progress lost. See `references/post-review-dispatch.md` for the exact per-phase mapping.

Design-bug filing, Should-fix application, git-bug sync, and commit are all handled inside
`plan-review-complete.js`. See `references/design-concern-bug-filing.md` for bug-filing
protocol and lock discipline. See `references/post-review-sync.md` for git-bug sync,
new-plan detection, and additive INDEX.md update.

**Note:** Concerns with empty `owner`, `resolutionPath`, or `deferHorizon` are promoted to
Must-fix findings by the workflow (Phase 2 of `2026-08-10-actionable-bug-filing`) — they
never reach the bug-filing step. Only fully-populated concerns are filed as design bugs.

Invoke **`/learning-capture`** if the review reveals a project-wide rule gap not yet in
CLAUDE.md or learnings.md.

---

## Evaluation dimensions

`plan-review.js`'s `DIMENSIONS` array is ground truth for the exact prompts; this table is a
summary, not a substitute — re-read the file before every review rather than relying on this
list if the two ever disagree.

| # | Dimension | Verdict if gap found |
|---|---|---|
| 1 | Structure + Rule consistency | Must fix / Should fix |
| 2 | Phase gates + Exports phase | Must fix |
| 3 | Code examples | Must fix / Should fix |
| 4 | Interface consistency + Placeholder scan + Rich references | Must fix / Should fix |
| 5 | Traceability | Informational only (never Must fix / Should fix) |
| 6 | Pre-landed deliverables | Must fix (or clean — no other findings from this dimension) |

### Dimension 2 — Judge section check

For each phase block that is **not** Phase 0 (Housekeeping), Phase N-1 (Exports, Docs, CHANGELOG),
or Phase N (Commit & Tag): scan the phase block for a `### Judge` subsection. If the subsection
is absent, emit a Must-fix finding:

```text
MUST-FIX: Phase <N> — "<title>" has no ### Judge section.
Define at least one @Test or law-verify predicate, or split the phase.
```

Phases carrying the exemption note (`> Judge: exempt — …`) are treated as exempt and do not
trigger this check. Do not apply this check retroactively to plans already in progress or
committed before Phase 2 of `2026-08-09-judge-first-process-design` landed.

### Dimension 5 — Traceability

Check: does the plan include a section (or inline table) mapping each stated goal /
requirement to: (a) the phase(s) that address it, (b) at least one task per phase,
(c) how completion will be verified?

Verdict: Informational if section is absent or incomplete; clean (no finding) if present.
Does not produce Must fix or Should fix (informational only on first introduction).

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by
`.claude/skills/skill-review/scripts/refresh-graph.sh plan-review`.

## Post-completion audit (optional)

After this skill completes, run `session-subagent-audit.sh --since-minutes 90 --sidechains`
(from `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/`) to audit spawned subagent contexts and
surface scriptability candidates. The script degrades gracefully if absent.
