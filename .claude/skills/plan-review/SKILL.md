---
name: plan-review
description: This skill should be used when asked to review or evaluate a PlanN.md plan before implementation begins.
allowed-tools: [Agent]
---

# Review Plan

Dispatch plan review to a fresh-context agent — do not run the review inline.

## Dispatch

Dispatch four agents in parallel — this implements the `parallel-agents` pattern applied to multi-dimensional plan evaluation. Each agent checks a distinct set of evaluation dimensions against the resolved plan file. Read Steps 2–7 of this SKILL.md first — you will embed the relevant criteria and reference file paths directly in each agent's prompt. Do not ask agents to read this SKILL.md.

### Agent A — Structural conformance + Rule consistency (Steps 2 and 7)

> You are an independent plan reviewer. Assume nothing about conformance until verified. Do not edit any files.
>
> Read:
>
> 1. `.claude/skills/plan-create/SKILL.md` — note project-specific naming rules and conventions
> 2. `.claude/skills/plan-create/references/plan-template.md` — exact required section structure
> 3. `[PLAN_FILE]`
>
> Check every required section below against the target plan. Mark each: Present | Missing | Deviation (with note).
>
> | Section | Required |
> |---|---|
> | Version target + depends-on header | Yes |
> | Overview paragraph | Yes |
> | Delivered vs. deferred table (domain-specific rows) | Yes |
> | Phases at a Glance table | Yes |
> | Global Constraints section | Yes |
> | Architectural Notes (≥1 section) | Yes |
> | Phase 0 — Housekeeping (if prior plan has trailing changes) | Conditional |
> | Each phase: Goal / Interfaces / Prerequisites / Steps / Checklist | Yes |
> | Second-to-last phase titled "Exports, Docs, CHANGELOG" | Yes |
> | Last phase titled "Commit & Tag" | Yes |
> | Annotated tag version matches versioning scheme in `.claude/PROJECT.md` | Yes |
>
> Also flag any naming or convention violations per the plan-create skill (Step 7 criteria).
>
> Return findings as: `Priority | Item | Location`

### Agent B — Phase gates + Exports phase (Steps 3 and 4)

> You are an independent plan reviewer. Assume nothing about conformance until verified. Do not edit any files.
>
> Read:
>
> 1. `.claude/skills/plan-create/references/phase-gate.md` — project-specific tool names for each gate category
> 2. `[PLAN_FILE]`
>
> Apply Step 3 criteria: for every code-writing phase, verify the checklist has one item from each of the five gate categories (fast diagnostics, full build, format, lint, code-review). Phases touching only docs omit categories 1–2.
> Apply Step 4 criteria: verify the Exports/Docs/CHANGELOG phase checklist includes ALL of the following:
>
> - All new public symbols have documentation comments
> - Key reference documents listed in CLAUDE.md's overview table updated to reflect current API
> - New skills created (invoked `skill-creator`); CLAUDE.md updated if needed
> - `/context-review` run; all Must-fix items resolved
> - Stale skill references removed from CLAUDE.md
> - CHANGELOG entries verified for all prior phases; missing entries added
> - Any overall-progress tables in CHANGELOG.md updated
> - Format / lint / code-review gate items
>
> Return findings as: `Priority | Item | Location`

### Agent C — Code examples (Step 5)

> You are an independent plan reviewer. Assume nothing about code quality until verified. Do not edit any files.
>
> Read:
>
> 1. `.claude/skills/coding-standards/SKILL.md` — prohibited patterns and naming rules
> 2. `[PLAN_FILE]`
>
> Apply Step 5 criteria to every code block in Architectural Notes and Steps sections: temporal comments, compilability stubs, identifier validity, naming conventions, prohibited constructs.
>
> Return findings as: `Priority | Item | Location`

### Agent D — Interface consistency + Placeholder scan (Step 6)

> You are an independent plan reviewer. Assume nothing about completeness until verified. Do not edit any files.
>
> Read:
>
> 1. `[PLAN_FILE]`
>
> Apply Step 6 criteria:
> — Placeholder scan: flag TBD, TODO, "implement later", vague handlers ("add appropriate error handling"), and references to any type, protocol, function, or operator not defined in any phase of this plan.
> — Interface consistency: verify every Consumes entry names something produced by an earlier phase; verify every Produces entry is created in that phase's Steps.
>
> Return findings as: `Priority | Item | Location`

### Verdict synthesis

After all four agents return, merge their findings. Deduplicate any finding flagged by more than one agent (keep the highest-priority instance). Produce a single verdict and recommendation table per the format in Step 8.

Report the consolidated verdict to the user.

After reporting the verdict, file any structural concerns that cannot be fixed by editing the current plan (e.g. gaps in the overall plan sequence, design decisions that will complicate future plans) as `design` bugs via `/log-bug`. These are observations for future planning, not Must-fix items for the current plan.

---

## Arguments

Pass a Dewey-decimal plan identifier or file name. Run the shared resolver:

```bash
bash .claude/scripts/parse-plan-id.sh <arg>
# e.g. bash .claude/scripts/parse-plan-id.sh 2.1
# outputs: PLAN=2.1  PLAN_FILE=Plan2.1.md
```

| You type | Resolves to |
|---|---|
| `2` | `Plan2.md` |
| `2.1` | `Plan2.1.md` |
| `Plan2.1.md` | `Plan2.1.md` (pass through) |

If omitted, look for the highest-numbered `PlanN.md` file in the repository root that has not yet been tagged.

## Step 1 — Review evaluation criteria

Read Steps 2–7 of this SKILL.md before dispatching agents. They define the specific checks, tables, and required lists you will embed in each agent's prompt. The dispatched agents receive only the criteria and file paths relevant to their dimension — they do not read this SKILL.md.

The resolved `[PLAN_FILE]` path goes into every agent prompt.

## Step 2 — Evaluate structural conformance

Check every required section against the template. Mark each as **Present**, **Missing**,
or **Deviation** with a note.

| Section | Required by template | Status |
|---|---|---|
| Version target + depends-on header | Yes | |
| Overview paragraph | Yes | |
| Delivered vs. deferred table (domain-specific rows) | Yes | |
| Phases at a Glance table | Yes | |
| Global Constraints section | Yes | |
| Architectural Notes (≥1 section) | Yes | |
| Phase 0 — Housekeeping (if prior plan has trailing changes) | Conditional | |
| Each phase: Goal / Interfaces / Prerequisites / Steps / Checklist | Yes | |
| Second-to-last phase titled "Exports, Docs, CHANGELOG" | Yes | |
| Last phase titled "Commit & Tag" | Yes | |
| Annotated tag version matches versioning scheme in `.claude/PROJECT.md` | Yes | |

## Step 3 — Evaluate every phase checklist

First, read the project's `plan-create:references:phase-gate` reference to learn what
specific tool names this project uses for each gate category.

For every phase that writes code, verify the checklist includes one item from each
of these five categories (the exact wording comes from the project's phase-gate reference):

1. **Fast diagnostics** — a lightweight in-editor check before the full build
2. **Full build** — authoritative compilation with warnings-as-errors
3. **Format** — auto-formatter run and reformatted files staged
4. **Lint** — linter run with zero violations
5. **Code review** — `code-review` skill (low effort) run; violations fixed

Phases that only touch docs/markdown omit categories 1 and 2 but must include 3–5.
The Housekeeping phase (Phase 0) is exempt from the gate entirely.

Flag every phase that is missing any gate category.

## Step 4 — Evaluate the Exports/Docs/CHANGELOG phase checklist

The Exports phase checklist must include ALL of:

- All new public symbols have documentation comments
- Key reference documents listed in CLAUDE.md's overview table updated to reflect current API (no stale type or namespace names)
- New skills created (invoked `skill-creator`); CLAUDE.md updated if needed
- `/context-review` run; all Must-fix items resolved (CLAUDE.md ≤ 100 lines, no duplicated skill procedures; all skill descriptions WHEN-only, third person, ≤ 500 chars)
- Stale skill references removed from CLAUDE.md
- CHANGELOG entries verified for all prior phases; missing entries added
- Any overall-progress tables in CHANGELOG.md updated
- Format / lint / code-review gate items

## Step 5 — Evaluate code examples

For every code block in Architectural Notes and Steps sections:

**Temporal comments**: Flag any comment that references a phase number, task name,
plan number, or issue number (e.g. `// TODO: Phase 2`, `// FIXME: Phase 3`,
`// added for Plan 2`). These belong in the plan prose, not the code.

**Compilability stubs**: If a code example has structural issues that would prevent
compilation (calling a method before it is defined, using `fatalError` where a value
is expected, etc.), flag it and suggest a compilable stub.

**Identifier validity**: Flag identifiers that use characters illegal in the target
language (e.g. `?` in Swift identifiers). Suggest a compliant alternative.

**Naming conventions**: Read the project's `plan-create` skill for project-specific
naming rules. Flag any code example that violates them.

**Prohibited constructs**: Read the project's `coding-standards` skill for prohibited
patterns. Flag any code example that contains them.

## Step 6 — Placeholder scan and interface consistency

**Placeholder scan:** Flag any step that contains:

- "TBD", "TODO", "implement later", or "fill in details"
- "Add appropriate error handling" / "add validation" / "handle edge cases" without showing code
- "Write tests for the above" without actual test code
- "Similar to Phase N" without repeating the code
- A reference to a type, protocol, function, or operator not defined in any phase of this plan

**Interface consistency:** For every phase that has an `Interfaces` block:

- Verify each "Consumes" entry names a type/protocol/operator actually produced by an earlier phase's "Produces"
- Verify each "Produces" entry is created in that phase's Steps (not left to a future phase)
- Flag any name mismatch between what one phase produces and what a later phase claims to consume

Mark placeholder violations as **Must fix**. Mark interface mismatches as **Must fix**.

## Step 7 — Evaluate plan-create skill rule consistency

Check that the plan does not violate the project-specific naming rules in the
`plan-create` skill. Flag any rules the skill needs updating to reflect intentional
deviations established by this plan (mark as Informational).

## Step 8 — Produce verdict and recommendation table

Always end with:

### Verdict

One of:

- **Ready to implement** — no Must-fix items found
- **Needs fixes before implementation** — N Must-fix items (list them)
- **Needs revision** — structural problems that require plan-level redesign

### Recommendation table

Always include this table even if empty:

| Priority | Item | Location |
|---|---|---|
| **Must fix** | _description_ | Phase N checklist / Line ~N |
| **Should fix** | _description_ | Section / Line ~N |
| **Informational** | _description_ | Section |

Priority definitions:

- **Must fix** — required by template, phase-gate, or CLAUDE.md; will cause
  implementation to deviate from project standards
- **Should fix** — best practice or template recommendation; plan works without it
  but quality suffers
- **Informational** — skill/document inconsistency; the plan is correct but a
  reference document should be updated to match

If no items exist at a priority level, omit those rows (do not write "None").
If the table is entirely empty, write: "No findings — plan conforms to all requirements."
