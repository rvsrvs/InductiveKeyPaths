# Wrap Recipe — Skill Body to Trigger Wrapper

The skill-side half of promotion. Workflow authoring belongs to `/workflow-create`; this
covers only what changes in the skill once the workflow exists.

---

## What is kept versus replaced

| Skill element | Fate |
|---|---|
| Frontmatter `description` (SDO trigger) | **Keep** unchanged — it is why the skill stays discoverable |
| `references/` files | **Keep** — the workflow does not carry prose knowledge |
| Worktree pre-flight gate | **Keep** in the skill — the workflow runs after the gate passes |
| Arg parsing | **Keep** in the skill (a `scripts/` parser), passed into the workflow via `args` |
| The sequential agent-brief / dispatch body | **Replace** with a single `Workflow` invocation by name |
| Post-run reporting | **Keep** — driven by the returned status object |

## The trigger wrapper shape

The trimmed body has four parts, in order:

1. **Pre-flight** — run `enforce-worktree-branch.sh --preflight`; HALT on non-zero.
2. **Parse args** (if any) — a `scripts/parse-args.sh` call, `eval`-ed into shell vars.
3. **Invoke** — call the `Workflow` tool with `{name: '<skill-name>', args: {…}}`. Print
   the run ID so the user can `--resume`.
4. **Handle status** — branch on the workflow's returned `status` field and report.

## Status-object pattern

Design the workflow to return a discriminated object, and handle each case in the skill.
From `plan-implement`:

```text
DISCOVER_ERROR → report unreadable input; do not proceed.
AGENT_ERROR    → report which stage returned null; offer Retry / Abort.
STOPPED        → print findings; dispatch a Scout to diagnose; offer Fix / Override / Abort.
COMPLETE       → proceed to post-flight (push / PR / merge).
```

The skill, not the workflow, calls `AskUserQuestion` (User-question UX:
`coding-standards` → `references/context/03-UserQuestionUX.md` — options + Recommended + Other)
and the downstream skills
(`/git-push`, `/gh-pr-create`, …). The workflow only computes and returns state.

## Before and after

**Before** — the skill body is a multi-step dispatch: "for each item, spawn an agent to
review dimension X, then an agent to verify, then synthesize." Sequential prose the main
agent executes one call at a time.

**After** — that body is a `.claude/workflows/<name>.js` script running the dimensions
through `pipeline()`/`parallel()` with schemas, and the skill body is the four-part
wrapper above. Wall-clock drops from sum-of-stages to slowest-single-chain, and the
verdict is validated structured output instead of parsed prose.

`plan-implement` is the reference implementation: read
`.claude/skills/plan-implement/SKILL.md` (wrapper) alongside
`.claude/workflows/plan-implement.js` (orchestration) as a matched pair.
