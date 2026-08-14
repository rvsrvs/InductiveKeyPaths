---
name: skill-review
description: This skill should be used when asked to review, audit, or check a skill for quality, SDO compliance, or conformance to skill-creator standards.
allowed-tools: [Agent, Bash, Skill]
portable: true
---

# skill-review

Review a skill against `references/criteria.md` **enforceable rules**. The same
`scripts/skill-signals.sh` signal gate and per-family rule files in `references/rules/`
underpin every review — neither restates the rules.

**Vocabulary (do not conflate):**

| Term | What it is | Where defined |
|---|---|---|
| **Quality dimensions** | Four **trade-offs** used when authoring: discoverability, usability, token efficiency, improvability | `skill-creator` |
| **Enforceable rules** | Threshold/conformance checks (structure, SDO, body style, body content, interface over examples, resource focus & altitude, workflow shape, complexity, verification-trigger reliability) | `references/criteria.md` (thin index); rule content: `references/rules/` |

This skill **gates rules**. It does not score the four dimensions; those are design judgment
in `skill-creator`. Calling a rule family a "dimension" blurs the trade-off language.

## Invocation

Run the signals script, then invoke the `skill-review` workflow:

1. Capture signals:

   ```bash
   SIGNALS=$(/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/skill-signals.sh" <name-or-path>)
   ```

2. Detect the active harness and dispatch the workflow:

   ```bash
   HARNESS_SCRIPT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/detect-agent-harness.sh"
   HARNESS=$( [[ -f "$HARNESS_SCRIPT" ]] && /opt/homebrew/bin/bash "$HARNESS_SCRIPT" --print || echo "claude" )
   ```

   | Host | Require | Invoke |
   |---|---|---|
   | `claude` | `.claude/workflows/skill-review.js` (project-scoped; see D5 spike in design doc) | Claude `Workflow` tool |
   | `grok` | `.grok/workflows/skill-review.rhai` | Grok `workflow` tool |

   Args: `{ target: '<skill name or SKILL.md path>', skillDir: '${CLAUDE_SKILL_DIR}' }`.

   Pass `skillDir: '${CLAUDE_SKILL_DIR}'` so the workflow resolves its own bundled scripts and
   references via `args.skillDir` rather than reconstructing the path via `git rev-parse`.
   This satisfies the workflow-args resolution rule (§17.8 of `coding-standards/references/workflow/
   01-WorkflowRouteDiscipline.md`).

The workflow fans each rule family out to its own agent (reading only its `references/rules/<key>.md`
file), then synthesizes. It returns `{verdict, findings}`. Report the verdict and render
`findings` as the recommendation table (columns: Priority, Item, Location).

## Post-review: Local graph

After reporting the verdict, refresh the skill's local invocation graph. Do **not** hand-roll
BFS / Mermaid / `mmdc` — use the scripts:

```bash
/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/refresh-graph.sh" <name-or-path>
```

`generate-focus-graph.sh` writes `.claude/skills/<SKILL>/graph.{mmd,md,png}` and re-checks
staleness (exits non-zero if still not CURRENT).

## Arguments

Pass a skill name or path: e.g. `code-review` or `.claude/skills/code-review/SKILL.md`.
If omitted, ask which skill to review.

## Review criteria

`references/criteria.md` is the **thin index** for every **enforceable rule family**: it
contains the two-vocabulary table, the signals key reference, and a navigation row per family
pointing to `references/rules/<key>.md`. Each agent reads only its own rule file; the workflow
injects the vocabulary preamble from `criteria.md` into each agent's prompt before dispatch.

Rule families live one file each under `references/rules/`:

| Rule family | File |
|---|---|
| Structure | `references/rules/structure.md` |
| Description (SDO) | `references/rules/sdo.md` |
| Body style | `references/rules/body-style.md` |
| Body content | `references/rules/body-content.md` |
| Interface over examples | `references/rules/interface.md` |
| Bundled-resource focus and altitude | `references/rules/resources.md` |
| Workflow shape (graphy-ness) | `references/rules/graphy-ness.md` |
| Complexity | `references/rules/complexity.md` |
| Verification-trigger reliability | `references/rules/verification-trigger.md` |
| Test coverage | `references/rules/test-coverage.md` |
| Plan-projection sync | `references/rules/plan-projection-sync.md` |

`scripts/skill-signals.sh` (Vale probe delegated to `scripts/vale-signals.sh`) supplies
deterministic signals the workflow consumes. The Complexity **rule** reports both directions a
skill can over-mechanize: graphy-ness recommends `/workflow-promote`, its dual scriptability
(`SCRIPTABILITY_RUN`) recommends `/script-extract`.

To change any rule threshold, edit the target file under `references/rules/`. Keep workflow
`RULE_FAMILIES` / `rules` lists in lockstep with the filenames in `references/rules/`
(verified by `scripts/check-rule-families-sync.sh`).

The **portability** rule (`references/portability.md`) enforces that portable skills
resolve own resources via `${CLAUDE_SKILL_DIR}` (markdown) or `BASH_SOURCE` (scripts)
rather than reconstructing a repo-root path. The classifier `scripts/check-portability.sh`
derives `SCOPE=portable|project` for any skill directory, workflow `.js`, or shared script.

The four **quality dimensions** (discoverability, usability, token efficiency, improvability)
remain in `skill-creator/references/quality-dimensions.md` as design trade-offs — not
restated as gates here.

The sibling `scripts/decision-signals.sh` is the advisory transform-direction detector this
skill owns: it scans a skill body for the five workflow-route signals of
`coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.2 and emits a
`RECOMMENDATION` of `promote` / `extract` / `keep`. It is consumed by `/workflow-promote`
and `/script-extract` (each quotes it to confirm its own candidate) rather than by the
review workflow above; it is advisory only and never blocks.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.

## Post-completion audit (optional)

After this skill completes, run:

```bash
AUDIT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/session-subagent-audit.sh"
if [[ -f "$AUDIT" ]]; then
  /opt/homebrew/bin/bash "$AUDIT" --since-minutes 90 --sidechains
fi
```

to audit spawned subagent contexts and surface scriptability candidates.
The `session-subagent-audit.sh` call degrades gracefully if the shared script is absent.
