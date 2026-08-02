---
name: skill-review
description: This skill should be used when asked to review, audit, or check a skill for quality, SDO compliance, or conformance to skill-creator standards.
allowed-tools: [Agent, Bash, Skill]
---

# skill-review

Review a skill against `references/criteria.md` **enforceable rules**. Two modes share that
one criteria file and the same `scripts/skill-signals.sh` signal gate — neither restates the
rules.

**Vocabulary (do not conflate):**

| Term | What it is | Where defined |
|---|---|---|
| **Quality dimensions** | Four **trade-offs** used when authoring: discoverability, usability, token efficiency, improvability | `skill-creator` |
| **Enforceable rules** | Threshold/conformance checks (structure, SDO, body style, body content, interface over examples, resource focus & altitude, workflow shape, complexity, verification-trigger reliability) | `references/criteria.md` (this skill); deep lists: `check-rule-families-sync.sh` |

This skill **gates rules**. It does not score the four dimensions; those are design judgment
in `skill-creator`. Calling a rule family a "dimension" blurs the trade-off language.

- **Fast (default)** — dispatch ONE fresh-context agent that runs the signals script and
  applies every **rule family** in a single pass. Cheap; this is the mode the git-commit gate uses.
- **Deep (`--deep`)** — invoke the `skill-review` workflow, which fans each **rule family** out to
  its own agent and synthesizes. Use for a thorough audit, or when a graphy-ness finding
  recommends promotion.

## Fast mode (default)

Dispatch a fresh-context agent with the Agent tool — do not run the review inline. Load
`references/fast-agent-brief.md`, substitute the target skill name or `SKILL.md` path into the
placeholder, and pass that brief as the agent prompt.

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

After reporting the verdict, refresh the skill's local invocation graph. Do **not** hand-roll
BFS / Mermaid / `mmdc` — use the scripts:

```bash
REPO=$(git rev-parse --show-toplevel)
STALE=$(/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-graph/scripts/graph-stale.sh" <name-or-path>)
if [[ "$STALE" == "CURRENT" ]]; then
  echo "✅ Local graph is current — no refresh needed."
else
  /opt/homebrew/bin/bash "$REPO/.claude/skills/skill-graph/scripts/generate-focus-graph.sh" <name-or-path>
  echo "🔄 Local graph regenerated (was: $STALE)"
fi
```

`generate-focus-graph.sh` writes `.claude/skills/<SKILL>/graph.{mmd,md,png}` and re-checks
staleness (exits non-zero if still not CURRENT).

## Arguments

Pass a skill name or path: e.g. `git-push` or `.claude/skills/git-push/SKILL.md`. Append
`--deep` to run the fan-out workflow instead of the fast single-agent pass. If omitted, ask
which skill to review.

## Review criteria

`references/criteria.md` is the single source of truth for every **enforceable rule family**
(structure → SDO → body style → body content → interface over examples → resource focus &
altitude → workflow shape → complexity (graphy-ness + scriptability) → verification-trigger
reliability → verdict). Deep mode fans one agent per family (same list in
`.claude/workflows/skill-review.js` and `.grok/workflows/skill-review.rhai`).
`scripts/skill-signals.sh` supplies the deterministic signals both modes consume. The
Complexity **rule** reports both directions a skill can over-mechanize: graphy-ness recommends
`/workflow-promote`, its dual scriptability (`SCRIPTABILITY_RUN`) recommends `/script-extract`.
To change any rule threshold, edit `criteria.md` or the script only; keep workflow
`RULE_FAMILIES` / `rules` lists in lockstep with the section order in `criteria.md`
(verify with `scripts/check-rule-families-sync.sh`).

The four **quality dimensions** (discoverability, usability, token efficiency, improvability)
remain in `skill-creator` as design trade-offs — not restated as gates here.

The sibling `scripts/decision-signals.sh` is the advisory transform-direction detector this
skill owns: it scans a skill body for the five workflow-route signals of
`coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.2 and emits a
`RECOMMENDATION` of `promote` / `extract` / `keep`. It is consumed by `/workflow-promote`
and `/script-extract` (each quotes it to confirm its own candidate) rather than by the
review modes above; it is advisory only and never blocks.
