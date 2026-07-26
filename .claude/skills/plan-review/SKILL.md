---
name: plan-review
description: This skill should be used when asked to review or evaluate a PlanN.md plan before implementation begins.
---

# Review Plan

Discoverable trigger for the `plan-review` workflow. The orchestration —
four evaluation dimensions in parallel, an adversarial verify pass over every
Must-fix, then a synthesized verdict — lives in `.claude/workflows/plan-review.js`.
This skill runs the pre-flight gate, resolves the plan file, launches the workflow,
and reports its result.

## Pre-flight — verify the worktree branch

Before resolving args or launching the workflow, run the branch-discipline gate.
Plan review is read-only and the target plan is often an uncommitted draft, so run
`--preflight` WITHOUT `--rebase` (a rebase would abort on the dirty tree):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight
```

If it exits non-zero, **HALT immediately and await instructions** — do not resolve args,
launch the workflow, or read any file. A non-zero exit means the tree is detached or on the
wrong branch. Do not switch branches or resolve it yourself. (In the primary clone the gate
reports N/A and passes.)

## Resolve the plan file

Pass a Dewey-decimal plan identifier or file name. Resolve it, then build the absolute path:

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(bash "$REPO/.claude/scripts/parse-plan-id.sh" <arg>)"   # sets PLAN and PLAN_FILE
echo "$REPO/plans/$PLAN_FILE"                                    # absolute plan path
```

| You type | Resolves to |
|---|---|
| `2` | `Plan2.md` |
| `2.1` | `Plan2.1.md` |
| `Plan2.1.md` | `Plan2.1.md` (pass through) |

If the argument is omitted, use the highest-numbered `plans/PlanN.md` not yet tagged.

## Invoke the workflow

Launch by name through the `Workflow` tool, passing the plan id and the absolute plan path:

```text
Workflow({name: 'plan-review', args: {plan: PLAN, planFile: '<REPO>/plans/<PLAN_FILE>'}})
```

Print the workflow run ID after launch so the user can `--resume` if the session is
interrupted.

## On workflow completion

The workflow returns a status object with `status`, `verdict`, `findings`, and
`designConcerns`.

### `DISCOVER_ERROR`

The plan path was empty or unreadable. Ask the user to confirm the plan identifier and that
`plans/PlanN.md` exists. Do not proceed.

### `COMPLETE`

Report the result to the user:

1. Print the **Verdict** — one of `Ready to implement`, `Needs fixes before implementation`
   (list the Must-fix items), or `Needs revision`.
2. Print the **recommendation table** from `findings`, grouped by priority:

   | Priority | Item | Location |
   |---|---|---|

   Omit any priority level with no rows. If `findings` is empty, write
   "No findings — plan conforms to all requirements."
3. For each entry in `designConcerns`, invoke `/log-bug` to file it as a `design` bug —
   these are structural observations for future planning, not Must-fix items for the current
   plan. The workflow only computes them; this skill files them.
