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

- **Fast (default)** — run the signals script, then dispatch five parallel agents (one per
  rule-family group). Cheap; this is the mode the git-commit gate uses. The numbered steps
  below are intentional prose instructions for the agent, not a hidden orchestration candidate
  — each step delegates to a script or the `Agent` tool and contains LLM judgment; `--deep`
  is the promoted workflow form.
- **Deep (`--deep`)** — invoke the `skill-review` workflow, which fans each **rule family** out to
  its own agent and synthesizes. Use for a thorough audit, or when a graphy-ness finding
  recommends promotion.

## Fast mode (default)

1. Run the signals script and capture output:

   ```bash
   SIGNALS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" <name-or-path>)
   ```

2. Read the resolved `SKILL.md` content of the target skill.
3. For each group brief in `references/fast-briefs/`, read the file and construct the agent prompt as:
   `[brief content]\n\n---SIGNALS---\n[signals]\n---\n\n---TARGET SKILL---\n[target content]\n---`
4. Dispatch all five groups in parallel with the `Agent` tool (each agent has its criteria
   embedded in its brief — it does not reload `criteria.md`):

   | Group | Criteria covered | Brief |
   |---|---|---|
   | A | Structure + Description (SDO) | `references/fast-briefs/group-a-structure-sdo.md` |
   | B | Body style + Body content + Interface over examples | `references/fast-briefs/group-b-body.md` |
   | C | Bundled-resource focus and altitude | `references/fast-briefs/group-c-resources.md` |
   | D | Workflow shape + Complexity | `references/fast-briefs/group-d-workflow-complexity.md` |
   | E | Verification-trigger reliability | `references/fast-briefs/group-e-verification.md` |

5. Collect the five results. Merge findings by priority (Must fix first, Should fix,
   Informational); deduplicate any finding that appears in multiple groups at the same
   location. Emit the unified verdict (Ready / Needs fixes / Needs redesign) and
   recommendation table. Run `scripts/check-rule-families-sync.sh` and report any detected
   drift as an Informational finding.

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
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-review/scripts/refresh-graph.sh" <name-or-path>
```

`generate-focus-graph.sh` writes `.claude/skills/<SKILL>/graph.{mmd,md,png}` and re-checks
staleness (exits non-zero if still not CURRENT).

## Arguments

Pass a skill name or path: e.g. `code-review` or `.claude/skills/code-review/SKILL.md`. Append
`--deep` to run the fan-out workflow instead of the fast single-agent pass. If omitted, ask
which skill to review.

## Review criteria

`references/criteria.md` is the single source of truth for every **enforceable rule family**
(structure → SDO → body style → body content → interface over examples → resource focus &
altitude → workflow shape → complexity (graphy-ness + scriptability) → verification-trigger
reliability → verdict). Fast mode distributes families across five parallel groups
(`references/fast-briefs/`). Deep mode fans one agent per family (same list in
`.claude/workflows/skill-review.js` and `.grok/workflows/skill-review.rhai`).
`scripts/skill-signals.sh` (Vale probe delegated to `scripts/vale-signals.sh`) supplies the deterministic signals both modes consume. The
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

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
