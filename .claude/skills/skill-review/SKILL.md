---
name: skill-review
description: This skill should be used when asked to review, audit, or check a skill for quality, SDO compliance, or conformance to skill-creator standards.
allowed-tools: [Agent]
---

# Skill Review

Dispatch skill review to a fresh-context agent — do not run the review inline.

## Dispatch

Use the Agent tool with this prompt:

> You are an independent skill reviewer. Assume nothing about the skill's quality until you have read it.
>
> First, load references (Step 1):
> 1. Read `.claude/skills/skill-creator/SKILL.md` — canonical SDO rules, body style, structure, and word budget.
> 2. Read `.claude/skills/skill-creator/references/sdo-and-failure-matching.md` — full SDO examples and failure-type/guidance-form table.
> 3. Read the target `SKILL.md` file (path below).
>
> Then apply **Steps 2–6** from `.claude/skills/skill-review/SKILL.md` — structure check (Step 2), SDO rules (Step 3), body style (Step 4), body content (Step 5), and verdict format (Step 6).
>
> Target skill: [pass the resolved SKILL.md path, e.g. .claude/skills/git-push/SKILL.md].
>
> Execute Steps 2–6. Return a verdict and recommendation table using the format in Step 6.

Report the agent's verdict to the user.

---

## When to invoke

- After creating or modifying a skill
- When auditing existing skills for SDO compliance
- When the user asks to "review", "audit", or "check" a skill

## Arguments

Pass a skill name or path: e.g. `git-push` or `.claude/skills/git-push/SKILL.md`.
If omitted, ask which skill to review.

---

## Step 1 — Load references

Read in order (do not skip):

1. `skill-creator` skill — canonical rules for description (SDO), body style, structure, and word budget
2. `skill-creator:references:sdo-and-failure-matching.md` — full SDO examples and failure-type/guidance-form table
3. The target `SKILL.md` file

---

## Step 2 — Evaluate structure

| Item | Required | Status |
|---|---|---|
| `SKILL.md` exists with valid YAML frontmatter | Yes | |
| `name:` field present and matches directory name | Yes | |
| `description:` field present | Yes | |
| All files referenced in SKILL.md body exist | Yes | |
| Every bundled resource in `scripts/`, `references/`, `assets/` is referenced in SKILL.md | Yes | |

Mark each as **Present**, **Missing**, or **Deviation**.

---

## Step 3 — Evaluate description (SDO)

Apply each rule. Flag violations as **Must fix**.

| Rule | Check |
|---|---|
| Third person — starts with "This skill should be used when…" | |
| Triggering conditions only — no workflow summary, no capability list | |
| No nuance clauses — no "Do NOT use when…" | |
| Under 500 characters | |

For each violation, quote the offending text and provide a compliant rewrite.

---

## Step 4 — Evaluate body style

Read the body for second-person constructions. Flag each instance as **Should fix**.

| Violation form | Compliant alternative |
|---|---|
| "You should run X" | "Run X" |
| "You must validate Y" | "Validate Y" |
| "You can use Z" | "Use Z" / "Z is available" |

---

## Step 5 — Evaluate body content

| Check | Standard |
|---|---|
| Word count | Under 2,000 words (3,000 max) |
| Long reference content | Belongs in `references/`, not SKILL.md body |
| Trigger phrases in body | Every `When to invoke` entry must produce a distinct, recognisable user signal |
| Announce line (if present) | Must match current skill name exactly |

Flag word-count overruns as **Should fix**. Flag mismatched announce lines as **Must fix**.

---

## Step 6 — Produce verdict and recommendation table

Always end with:

### Verdict

One of:
- **Ready** — no Must-fix items found
- **Needs fixes** — N Must-fix items (list them)
- **Needs redesign** — structural problems that require rethinking the skill's scope

### Recommendation table

| Priority | Item | Location |
|---|---|---|
| **Must fix** | _description_ | Frontmatter / Line ~N |
| **Should fix** | _description_ | Section / Line ~N |
| **Informational** | _description_ | Section |

Priority definitions:
- **Must fix** — violates SDO, structure requirements, or skill-creator rules; the skill will misbehave or be skipped
- **Should fix** — best practice or style recommendation; skill works but quality suffers
- **Informational** — minor inconsistency or improvement opportunity

If no items exist at a priority level, omit those rows.
If the table is entirely empty, write: "No findings — skill conforms to all requirements."
