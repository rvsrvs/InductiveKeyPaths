---
name: skill-review
description: This skill should be used when asked to review, audit, or check a skill for quality, SDO compliance, or conformance to skill-creator standards.
allowed-tools: [Agent, Bash, Skill]
---

# skill-review

Review a skill against `references/criteria.md`. Two modes share that one criteria file and
the same `scripts/skill-signals.sh` signal gate — neither restates the rules:

- **Fast (default)** — dispatch ONE fresh-context agent that runs the signals script and
  applies every dimension in a single pass. Cheap; this is the mode the git-commit gate uses.
- **Deep (`--deep`)** — invoke the `skill-review` workflow, which fans each dimension out to
  its own agent and synthesizes. Use for a thorough audit, or when a graphy-ness finding
  recommends promotion.

## Fast mode (default)

Dispatch a fresh-context agent with the Agent tool — do not run the review inline:

> You are an independent skill reviewer. Assume nothing about the skill's quality until you
> have read it. Run `git rev-parse --show-toplevel` to establish `ROOT`.
>
> Read `<ROOT>/.claude/skills/skill-review/references/criteria.md` and follow it exactly
> against the target below: run the signals script, load the standard references, read the
> target and every one of its bundled resources, apply every dimension, and end with the
> verdict and recommendation table.
>
> Target skill: [pass the resolved skill name or `SKILL.md` path].

Report the agent's verdict and recommendation table.

## Deep mode (--deep)

When invoked with `--deep`, resolve the target to a skill name or `SKILL.md` path, then
**dual-dispatch** the `skill-review` workflow (contract: `.grok/workflows/README.md`):

```bash
HARNESS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/detect-agent-harness.sh" --print)
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/skill-review.js` | Claude `Workflow` tool |
| `grok` | `.grok/workflows/skill-review.rhai` | Grok `workflow` tool |

Args: `{ target: '<skill name or SKILL.md path>' }`.

The workflow returns `{verdict, findings}`. Report the verdict and render `findings` as the
recommendation table (columns: Priority, Item, Location).

## Post-review: Local graph

After reporting the verdict, refresh the skill's local invocation graph. Pass the same
name-or-path argument this skill received to `graph-stale.sh` — it derives the skill name
itself and prints `MISSING`, `STALE:<reason>`, or `CURRENT`:

```bash
REPO=$(git rev-parse --show-toplevel)
bash "$REPO/.claude/skills/skill-graph/scripts/graph-stale.sh" <name-or-path>
```

If the result is `MISSING` or begins with `STALE`, invoke the `skill-graph` skill with
`--focus <SKILL> --output .claude/skills/<SKILL>/graph.md`, then report
`🔄 Local graph regenerated (was: <status>)`. If it is `CURRENT`, report
`✅ Local graph is current — no refresh needed.`

## Arguments

Pass a skill name or path: e.g. `git-push` or `.claude/skills/git-push/SKILL.md`. Append
`--deep` to run the fan-out workflow instead of the fast single-agent pass. If omitted, ask
which skill to review.

## Review criteria

`references/criteria.md` is the single source of truth for every dimension (structure → SDO
→ body style → body content → resource focus & altitude → workflow shape → complexity
(graphy-ness + scriptability) → verdict), and `scripts/skill-signals.sh` supplies the
deterministic signals both modes consume. The Complexity dimension reports both directions a
skill can over-mechanize: graphy-ness recommends `/workflow-promote`, its dual scriptability
(`SCRIPTABILITY_RUN`) recommends `/script-extract`. To change any criterion, edit
`criteria.md` or the script only.

The sibling `scripts/decision-signals.sh` is the advisory transform-direction detector this
skill owns: it scans a skill body for the five workflow-route signals of
`coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.2 and emits a
`RECOMMENDATION` of `promote` / `extract` / `keep`. It is consumed by `/workflow-promote`
and `/script-extract` (each quotes it to confirm its own candidate) rather than by the
review modes above; it is advisory only and never blocks.
