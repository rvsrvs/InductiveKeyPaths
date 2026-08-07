---
name: skill-creator
description: This skill should be used when the user asks to "create a skill", "write a new skill", "update a skill", "improve a skill description", "audit skills for SDO compliance", or "check skill trigger conditions".
sources:
  - anthropics/skills (Apache-2.0)
  - obra/superpowers/writing-skills (SDO and failure-matching sections)
---

# Skill Creator

Skills are modular packages that extend Claude's capabilities by providing specialized knowledge, workflows, and tool integrations. This skill guides their creation and quality review.

## Anatomy of a Skill

```text
skill-name/
├── SKILL.md (required)
│   ├── YAML frontmatter  — name, description, sources (optional)
│   └── Markdown instructions
└── Bundled Resources (optional)
    ├── scripts/      — Executable code; deterministic, token-efficient
    ├── references/   — Docs loaded into context as needed
    └── assets/       — Files used in output (templates, images)
```

**Frontmatter fields:**

- `name:` (required) — the skill's identifier, matching its directory name
- `description:` (required) — triggering conditions only (see SDO Rule below)
- `allowed-tools:` (optional) — list of tools the skill is permitted to invoke
- `sources:` (optional) — attribution; a URL or citation for the canonical reference this skill was derived from

### Progressive Disclosure — Three Levels

| Level | Content | When loaded |
|---|---|---|
| Metadata | `name` + `description` (~100 words) | Always |
| SKILL.md body | Core workflow (\<5k words, target 1,500–2,000) | When skill triggers |
| Bundled resources | Unlimited | As needed by Claude |

Keep SKILL.md lean. Move detailed patterns, API references, and advanced techniques to `references/`.

---

## Quality dimensions (trade-offs)

When creating or improving a skill, weigh these **four design dimensions**. They pull against
each other: improving one often costs another. They are **judgment aids for authoring**, not
checklist gates and not the same thing as `skill-review` thresholds.

| Dimension | Question | Typical tension |
|---|---|---|
| **Discoverability** | Will the agent select this skill for the right user intents? | Richer triggers vs. description bloat and false positives |
| **Usability** | Can an agent follow the skill and complete the task correctly? | More guidance vs. noise and conflicting instructions |
| **Token efficiency** | How much context does each progressive-disclosure level cost? | Completeness vs. a lean body and deferred references |
| **Improvability** | Can the skill evolve without rewrites or mechanism stuck in prose? | Flexible prose vs. scripts/workflows that hard-code a path |

Examples of the trade-off (not rules):

- Extra trigger phrases raise **discoverability** but can spend **token efficiency** in always-loaded metadata and invite false activations.
- Worked examples raise **usability** but cost **token efficiency** and can freeze bad patterns, hurting **improvability**.
- Extracting steps to `scripts/` can raise **token efficiency** and **improvability** while reducing in-prose **usability** if the agent still needs judgment the script cannot encode.

**Enforceable rules** (structure, SDO form, body style, body content, resource focus & altitude,
workflow shape, complexity/scriptability) do **not** trade off. They are conformance checks in
`skill-review` → `references/criteria.md`. After drafting, run `/skill-review` against those
rules. Do not call the rule families "the four dimensions."

---

## The SDO Rule — Description Field is Triggering Conditions Only

**This is the most important quality rule.** When a `description:` field summarizes the skill's workflow, agents follow the description instead of reading the full SKILL.md body. A description that says "dispatches subagent per task with code review between tasks" caused an agent to do ONE review even though the skill clearly showed TWO stages. Changing the description to just the triggering condition fixed it.

**Rule:** `description:` = WHEN to use. Never HOW it works or WHAT it does.

```yaml
# BAD: workflow summary — agent skips SKILL.md and follows this instead
description: Use when executing plans — dispatches a subagent per task with code review between tasks.

# BAD: capability list in description
description: Use when writing Swift files. Checks style violations, migration constraints, and coding-standards compliance.

# GOOD: triggering conditions only
description: This skill should be used when asked to implement a single phase of a PlanN.md plan end-to-end.

# GOOD: concrete trigger phrases, no workflow
description: This skill should be used when the user says "create a hook", "add a PreToolUse hook", or mentions hook events.
```

Additional SDO constraints:

- **Third person**: Use "This skill should be used when…" not "Use when…"
- **No nuance clauses**: "Do NOT use when X" reopens negotiation. Express real exceptions as conditionals keyed to observable predicates, or just remove them.
- **Character budget**: Keep descriptions under 500 characters. Only metadata loads into every conversation.

See `references/sdo.md` for the full SDO examples and `references/failure-type-matching.md` for the failure-type matching table.

---

## Skill Creation Process

### Step 1 — Understand with Examples

Gather concrete examples of how the skill will be used:

- "What functionality should this skill support?"
- "What would a user say to trigger this skill?"

Skip only when usage patterns are already fully clear.

### Step 2 — Plan Reusable Contents

For each example, identify what scripts, references, and assets would help:

- Code rewritten repeatedly → `scripts/`
- Documentation Claude needs to reference → `references/`
- Templates/files used in output → `assets/`

### Step 3 — Create Structure

```bash
mkdir -p .claude/skills/skill-name/{references,scripts,assets}
touch .claude/skills/skill-name/SKILL.md
```

Skills belong in the **project-local** `.claude/skills/` directory, not in `~/.claude/skills/`. Project-local skills are under version control, auditable, and evolvable with the codebase.

### Step 4 — Write SKILL.md

**Workflow-shape pre-check (before writing any body steps):**

Enumerate the steps you plan to include. Apply this gate before writing any step content:

| Signal | Threshold | Action |
|---|---|---|
| Sequential steps, all pure mechanism (no LLM judgment at any step) | ≥ 3 | Invoke `/script-extract` — the agent adds no value at each step |
| Sequential steps, any step requires LLM judgment | ≥ 3 | Invoke `/workflow-promote` — mechanism steps call scripts; judgment steps reason; mixing both in one workflow is correct |
| Fan-out over ≥ 3 independent items | Any count | Invoke `/workflow-promote` |

A sequential gate chain of ≥ 3 steps costs N × (full skill load) in agent context every invocation. A workflow dispatches a minimal-context subagent per step and eliminates that cost. Invoke `/workflow-promote` or `/script-extract` (per the table above) before writing any body content; do not proceed with skill authoring until the workflow-shape check clears.

---

**Description (frontmatter):** Apply the SDO rule. Triggering conditions only. Third person. No workflow summary. No nuance clauses. Under 500 characters.

**Body writing style:** Imperative/infinitive form — verb-first instructions, not second person.

```markdown
# Correct (imperative)
To create a hook, define the event type.
Validate settings before use.

# Incorrect (second person)
You should create a hook by defining the event type.
You must validate settings.
```

**Body content:** Core concepts, essential workflow steps, quick-reference tables, and pointers to `references/`. Keep the body under 2,000 words. Move detailed content to `references/`.

**Prefer interface over examples:** An expressive `description:` and clear parameter/field naming guide a newer model better than embedded usage-example blocks that must be maintained in lockstep. Keep an example only when it conveys non-redundant structure the interface cannot express. This is a preference signal, not a ban — see `coding-standards` → `references/context/01-ContextEngineering.md` §18.6.

### Step 5 — Validate

Two passes before finalising. Do not merge them into one "quality score."

**A. Design dimensions (trade-offs)** — re-read the four dimensions above. State which
trade-offs were accepted (e.g. "lean body over exhaustive examples"). No checklist boxes;
this is judgment.

**B. Enforceable rules (conformance)** — these are binary/threshold checks. Full thresholds
and severity live in `skill-review` → `references/criteria.md`; run `/skill-review` for the
gate. Quick author checklist:

**Structure:**

- [ ] `SKILL.md` exists with valid YAML frontmatter (`name`, `description`)
- [ ] All referenced files exist; every bundled resource is referenced in SKILL.md

**Description (SDO):**

- [ ] Third person ("This skill should be used when…")
- [ ] Triggering conditions only — no workflow summary, no capability list
- [ ] No nuance clauses ("Do NOT use when…")
- [ ] Under 500 characters

**Body style & content:**

- [ ] Imperative/infinitive form throughout
- [ ] Under 2,000 words (3,000 max); detailed content in `references/`, not SKILL.md
- [ ] Repeatable-process: any step that must run identically every invocation is in a script or CLI call, not prose (see **Repeatable-process principle** in `CLAUDE.md`)

**Workflow shape** — the pre-check in Step 4 must have cleared before reaching this step. Run `/skill-review` to confirm: graphy-ness (fan-out or sequential gate chain → `workflow-promote`) and scriptability (deterministic mechanism run → `script-extract`) are enforced there, not here.

**Resource focus and complexity** — covered by `/skill-review` (single-concern resources, decomposition cues).

**Agent-dispatch judgment audit:** For each step that calls Agent or Workflow:

1. State the task in one sentence.
2. Ask: could the output be predicted exactly from fixed inputs without reasoning?
   - **YES (deterministic)** → replace with a script call or brew CLI invocation.
   - **NO (judgment)** → keep; confirm judgment keywords appear in the task description.

Invariant: "If you can write a unit test for the return value, write a script instead."

### Step 6 — Iterate

Use the skill on real tasks, notice struggles, improve. Common fixes (map each to a
dimension when possible):

- Strengthen trigger phrases in description (**discoverability**)
- Move long sections from SKILL.md to `references/` (**token efficiency**, **improvability**)
- Remove nuance clauses; restructure as conditionals instead (**usability**, SDO rule)
- Re-run `/skill-review` after material edits (**enforceable rules**)

---

## Authoring a Verification-Type Skill

When the skill being created is a **verification-type skill** — one that runs a check the project
keeps re-running by hand — decide its placement deliberately and confirm it is not already covered.

**Taxonomy placement lens.** Choose the skill's deployment pattern (standalone / embedded /
chained / PR-wide) before writing it, picking the narrowest pattern that fits. Do not restate the
patterns here — see `coding-standards` → `references/context/02-VerificationLoops.md` §19.1.

**`/verify`-first anti-proliferation nudge.** Before authoring a new verification skill, confirm the
built-in `/verify` (or an existing review skill) does not already cover the check. Prefer reusing
the built-in over writing another skill, mirroring the anti-proliferation intent of
`context-review`.

**Loop-creation checklist.** Once a new loop is warranted, work these five steps:

1. Identify the most frequent manual follow-up that keeps being re-run.
2. Try the built-in `/verify` first — write a new skill only if it does not cover the check.
3. Write the check procedure in plain English.
4. Implement it via this skill (`skill-creator`) or a hand-authored `SKILL.md`.
5. Invoke and iterate, then consider chaining it into an existing sequence.

See `coding-standards` → `references/context/02-VerificationLoops.md` for the deployment-pattern taxonomy
and the escalation signal that says a manual check has earned a permanent home.

---

## SDO Audit — Evaluating Existing Skills

To audit a set of existing skills for SDO compliance:

1. Extract all `description:` fields with `grep -rn "^description:" .claude/skills/*/SKILL.md`
2. For each description, check: does it describe WHEN to trigger, or HOW/WHAT the skill does?
3. Flag violations: workflow summaries, capability lists, nuance clauses, missing third person
4. Rewrite flagged descriptions to triggering conditions only

See `references/failure-type-matching.md` for the failure-type matching table, which governs how to fix body content as well as descriptions.

---

## Additional Resources

- **`references/sdo.md`** — Full SDO examples and character budget guidance
- **`references/failure-type-matching.md`** — The failure-type/guidance-form matching table
- **`skill-review`** → `references/criteria.md` — Enforceable rule families and thresholds (not the four quality dimensions)

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.

## Post-completion audit (optional)

After this skill's workflow completes, run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
