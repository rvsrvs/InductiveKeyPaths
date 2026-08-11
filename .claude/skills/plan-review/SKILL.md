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

## Overview

Discoverable trigger for the `plan-review` workflow. The orchestration —
five evaluation dimensions in parallel, an adversarial verify pass over every
Must-fix, then a synthesized verdict — lives in `.claude/workflows/plan-review.js`
(Grok: `.grok/workflows/plan-review.rhai`). This skill launches the workflow, then asks the user whether to apply fixes.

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

## Invoke the workflow

**Dual-dispatch (Claude vs Grok)** — contract: `.grok/workflows/README.md`.

```bash
HARNESS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/detect-agent-harness.sh" --print) \
  || { echo "Set AGENT_HARNESS=claude|grok"; exit 2; }
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/plan-review.js` | Claude `Workflow` tool: `Workflow({name: 'plan-review', args: {plan: PLAN, planFile: '…'}})` |
| `grok` | `.grok/workflows/plan-review.rhai` | Grok `workflow` tool: `{name: 'plan-review', args: {plan: PLAN, planFile: '…'}}` |

Missing file for host → fail-closed (do not hand-roll subagents when a port exists).

Print the workflow run ID after launch so the user can `--resume` if the session is
interrupted.

## On workflow completion

The workflow returns a status object with `status`, `verdict`, `findings`, and
`designConcerns`.

### `DISCOVER_ERROR`

Plan path empty or unreadable. Confirm the plan identifier / that the file exists under
`plans/`. Do not proceed.

### `COMPLETE` — report, gate, dispatch

Follow `references/post-review-actions.md` (navigation index) in sequence:

1. **Report** — print verdict and findings table per `references/post-review-report.md`
2. **Dispatch** — evaluate `APPROVE` once (single decision point) per `references/post-review-dispatch.md`:
   - `APPROVE=true` → skip consent gate; dispatch `plan-review-complete.js` with `apply: true`
   - `APPROVE=false` → run consent gate; dispatch based on answer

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

The `plan-review.js` workflow runs five dimensions in parallel.

| # | Dimension | Verdict if gap found |
|---|---|---|
| 1 | Structure + Rule consistency | Must fix / Should fix |
| 2 | Phase gates + Exports phase | Must fix |
| 3 | Code examples | Must fix / Should fix |
| 4 | Interface consistency + Placeholder scan + Rich references | Must fix / Should fix |
| 5 | Traceability | Informational only (never Must fix / Should fix) |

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
