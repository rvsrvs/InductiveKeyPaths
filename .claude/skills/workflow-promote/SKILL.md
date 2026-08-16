---
name: workflow-promote
description: This skill should be used when asked to promote a skill to a workflow, when a skill has become workflow-shaped or too "graphy", or when skill-review recommends promotion.
allowed-tools: [Read, Write, Edit, Bash, Skill]
metadata:
  tier: meta
  pack: meta
  invocation: explicit
---

# workflow-promote

Promote an existing skill whose body has become multi-agent orchestration into a
`.claude/workflows/*.js` workflow, using the **wrap** model: the skill survives as the
discoverable trigger; only its execution body moves into the workflow.

Promotion is triggered directly, or by `/meta:skill-review`'s graphy-ness finding.

## Confirm the candidate

Promote only a skill that is genuinely workflow-shaped — fan-out over independent items,
independent dimensions run sequentially in one agent brief, find → verify → synthesize, or
loop-until-dry. The judgment is `/meta:skill-review`'s (its graphy-ness check); re-confirm here
before transforming. A judgment/conversation skill, a single-pass skill, or a skill whose
value is its prose knowledge is **not** a candidate — leave it a skill.

Run the advisory decision-signal detector and quote its output in the assessment:

```bash
harness exec decision-signals.sh <skill-name>
```

The detector scans for the five decision signals of
`standards:coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.2 (durable state across
steps, explicit-branch dependence, repair-route-on-failure, human-review gate, audit-trail
need) and prints a `RECOMMENDATION` of `promote` / `extract` / `keep`. It is **advisory,
never blocking** (D3): weigh it, do not obey it. A `promote` recommendation with agent
fan-out corroborates workflow shape; an `extract` recommendation points at `/core:script-extract`
instead; a `keep` recommendation is a strong cue to leave the skill unchanged.

## Wrap procedure

1. Author the workflow. Invoke `/meta:workflow-create`, mapping the skill's sequential
   agent-briefs to parallel dimensions or pipeline stages and defining a schema per
   agent. Write it to `.claude/workflows/<skill-name>.js`.
2. Run `/meta:workflow-review` on the new script; fix findings before touching the skill.
3. Trim the skill body to the trigger wrapper (see below). Keep the frontmatter
   `description` (its SDO trigger) and every `references/` file unchanged.
4. Run `/meta:skill-review` on the trimmed skill.

The workflow owns orchestration; the skill owns discovery, the pre-flight gate, and
status handling. Never delete the skill — that would forfeit SDO discoverability.

## The trigger wrapper

The trimmed skill body keeps only what the workflow cannot: the worktree pre-flight gate,
any arg parsing, the `Workflow` tool invocation by name, and handling of the returned
status object. `plan-lifecycle:plan-implement` is the canonical shape.

See `references/wrap-recipe.md` for the before/after transform and the status-handling
pattern.

## References

- `references/wrap-recipe.md` — the skill-side transform: what is kept, what is replaced
  by the `Workflow` invocation, and the status-object handling pattern, with
  `plan-lifecycle:plan-implement` as the worked before/after.
