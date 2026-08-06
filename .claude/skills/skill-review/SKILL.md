---
name: skill-review
description: This skill should be used when asked to review, audit, or check a skill for quality, SDO compliance, or conformance to skill-creator standards.
allowed-tools: [Agent, Bash, Skill]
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
   SIGNALS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" <name-or-path>)
   ```

2. Detect the active harness and dispatch the workflow:

   ```bash
   HARNESS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/detect-agent-harness.sh" --print)
   ```

   | Host | Require | Invoke |
   |---|---|---|
   | `claude` | `.claude/workflows/skill-review.js` | Claude `Workflow` tool |
   | `grok` | `.grok/workflows/skill-review.rhai` | Grok `workflow` tool |

   Args: `{ target: '<skill name or SKILL.md path>' }`.

The workflow fans each rule family out to its own agent (reading only its `references/rules/<key>.md`
file), then synthesizes. It returns `{verdict, findings}`. Report the verdict and render
`findings` as the recommendation table (columns: Priority, Item, Location).

## Regression screen (covered skills)

After the rule-family workflow reports its verdict, run a low-N regression screen
when the staged diff includes a `SKILL.md` that belongs to a skill with an existing
`skill-optimize` corpus directory.

**Trigger condition:** `corpus/<skill-name>/` exists under `.claude/skills/skill-optimize/`.
If no corpus directory exists for the skill, mark the Regression screen row as
`skip (no corpus)` and continue — the screen never blocks.

**When triggered:**

1. Identify `<skill-name>` from the path of the staged `SKILL.md`.
2. Locate the staged (candidate) `SKILL.md` path — the file being reviewed.
3. Read the last recorded baseline pass-rate from `corpus/<skill-name>/ledger.md`
   (the `pass_rate` column of the most recently appended row). If the ledger has
   no rows, treat baseline as `0.0` and skip the comparison.
4. Run `score.sh` at N=1:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/skills/skill-optimize/scripts/score.sh" \
     <skill-name> <candidate-SKILL.md-path> 1
   ```

5. Read `pass_rate` from the resulting `candidates/round-1/score.json`.
6. Compare: if `pass_rate` (round 1) is strictly below the ledger baseline, emit a
   **WARN** — do not block or fail the review. The warn message must include the delta:

   ```text
   REGRESSION WARN: <skill-name> pass-rate dropped from <baseline> to <round-1-rate> (delta: <delta>)
   ```

7. Record the screen result in the recommendation table under a **Regression screen** row
   (see table format below).

**This step is warn-not-block.** Consistent with the "commit is ground truth, review warns"
precedent: a regression warn is advisory and does not change the `Must-fix` / `No violations`
verdict from the rule-family workflow.

**Recommendation table Regression screen row:**

| Priority | Item | Location | Regression screen |
|---|---|---|---|
| (as reported by workflow) | ... | ... | `pass` \| `warn(<delta>)` \| `skip (no corpus)` |

The three values for the Regression screen column:

- `pass` — N=1 pass-rate meets or exceeds the ledger baseline.
- `warn(<delta>)` — N=1 pass-rate is below baseline by `<delta>` (e.g. `warn(-0.2)`).
- `skip (no corpus)` — no corpus directory found; screen not run.

---

## Post-review: Local graph

After reporting the verdict, refresh the skill's local invocation graph. Do **not** hand-roll
BFS / Mermaid / `mmdc` — use the scripts:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-review/scripts/refresh-graph.sh" <name-or-path>
```

`refresh-graph.sh` delegates to `.claude/skills/skill-graph/scripts/generate-focus-graph.sh`,
which writes `.claude/skills/<SKILL>/graph.{mmd,md,png}` and re-checks staleness (exits
non-zero if still not CURRENT).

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

`scripts/skill-signals.sh` (Vale probe delegated to `scripts/vale-signals.sh`) supplies
deterministic signals the workflow consumes. The Complexity **rule** reports both directions a
skill can over-mechanize: graphy-ness recommends `/workflow-promote`, its dual scriptability
(`SCRIPTABILITY_RUN`) recommends `/script-extract`.

To change any rule threshold, edit the target file under `references/rules/`. Keep workflow
`RULE_FAMILIES` / `rules` lists in lockstep with the filenames in `references/rules/`
(verified by `scripts/check-rule-families-sync.sh`).

The four **quality dimensions** (discoverability, usability, token efficiency, improvability)
remain in `skill-creator` as design trade-offs — not restated as gates here.

The sibling `scripts/decision-signals.sh` is the advisory transform-direction detector this
skill owns: it scans a skill body for the five workflow-route signals of
`coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.2 and emits a
`RECOMMENDATION` of `promote` / `extract` / `keep`. It is consumed by `/workflow-promote`
and `/script-extract` (each quotes it to confirm its own candidate) rather than by the
review workflow above; it is advisory only and never blocks.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
