---
name: skill-review
description: This skill should be used when asked to review, audit, or check a skill for quality, SDO compliance, or conformance to skill-creator standards.
allowed-tools: [Agent]
---

# skill-review

Dispatch skill review to a fresh-context agent — do not run the review inline.

## Dispatch

Use the Agent tool with this prompt:

> You are an independent skill reviewer. Assume nothing about the skill's quality until you have read it.
>
> Run `git rev-parse --show-toplevel` to establish `ROOT`. Use absolute paths for all file reads below, prefixing each path with `ROOT`.
>
> First, load references (Step 1):
> 1. Read `<ROOT>/.claude/skills/skill-creator/SKILL.md` — canonical SDO rules, body style, structure, and word budget.
> 2. Read `<ROOT>/.claude/skills/skill-creator/references/sdo-and-failure-matching.md` — full SDO examples and failure-type/guidance-form table.
> 3. Read the target `SKILL.md` file (path below).
>
> Target skill: [pass the resolved SKILL.md path, e.g. `<ROOT>/.claude/skills/git-push/SKILL.md`].
>
> Apply the following criteria:
>
> **Step 2 — Structure**
>
> | Item | Required |
> |---|---|
> | `SKILL.md` exists with valid YAML frontmatter | Yes |
> | `name:` field present and matches directory name | Yes |
> | `description:` field present | Yes |
> | All files referenced in SKILL.md body exist | Yes |
> | Every bundled resource in `scripts/`, `references/`, `assets/` is referenced in SKILL.md | Yes |
>
> Mark each as **Present**, **Missing**, or **Deviation**.
>
> **Step 3 — Description (SDO)**
>
> | Rule | Check |
> |---|---|
> | Third person — starts with "This skill should be used when…" | |
> | Triggering conditions only — no workflow summary, no capability list | |
> | No nuance clauses — no "Do NOT use when…" | |
> | Under 500 characters | |
>
> Flag violations as **Must fix**. Quote the offending text and provide a compliant rewrite.
>
> **Step 4 — Body style**
>
> Flag second-person constructions as **Should fix**:
>
> | Violation form | Compliant alternative |
> |---|---|
> | "You should run X" | "Run X" |
> | "You must validate Y" | "Validate Y" |
> | "You can use Z" | "Use Z" / "Z is available" |
>
> **Step 5 — Body content**
>
> | Check | Standard |
> |---|---|
> | Word count | Under 2,000 words (3,000 max) |
> | Map-not-a-manual | SKILL.md must navigate, not document. Look for: inline tables >8 rows, any section >300 words, agent briefs or prompt templates embedded verbatim, exhaustive option lists, or content duplicated between a Dispatch block and standalone steps. Each is a candidate for `references/`. |
> | Repeatable-process | Steps that must execute identically every invocation belong in tooling, not prose. Decision order: (1) check whether a brew-installable CLI tool already does the job (`gh`, `jq`, `yq`, `rg`, `fd`, `lefthook`, `git-bug`, etc.) — if so, call it directly; (2) if no suitable tool exists, extract to `scripts/`. Classic example: `git-bug` replaces any custom issue-tracking script — install it once (`brew install git-bug`) and call it; don't reimplement issue queries in prose steps. Look for: numbered sequences of shell commands, grep/find/git patterns repeated across steps, file-existence or path-resolution logic, conditional branching described in prose ("if X then Y"), custom shell logic reimplementing JSON/YAML parsing, GitHub API calls, or bug/issue tracking, or any step labelled "always" / "never skip". Each is a candidate for tooling or `scripts/`. |
> | Trigger phrases in body | Every `When to invoke` entry must produce a distinct, recognisable user signal |
> | Announce line (if present) | Must match current skill name exactly |
>
> Flag 1–2 map-not-a-manual signals as **Should fix**. Flag 3+ signals or body >2,000 words as **Must fix**. Flag 1 repeatable-process signal as **Should fix**. Flag 2+ repeatable-process signals as **Must fix**. Flag mismatched announce lines as **Must fix**.
>
> **Step 6 — Verdict and recommendation table**
>
> End with a verdict (Ready / Needs fixes / Needs redesign) and a recommendation table:
>
> | Priority | Item | Location |
> |---|---|---|
> | **Must fix** | _description_ | Frontmatter / Line ~N |
> | **Should fix** | _description_ | Section / Line ~N |
> | **Informational** | _description_ | Section |
>
> If the table is entirely empty, write: "No findings — skill conforms to all requirements."

Report the agent's verdict to the user.

---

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
| Map-not-a-manual | SKILL.md must navigate, not document. Look for: inline tables >8 rows, any section >300 words, agent briefs or prompt templates embedded verbatim, exhaustive option lists, or content duplicated between a Dispatch block and standalone steps. Each is a candidate for `references/`. |
| Repeatable-process | Steps that must execute identically every invocation belong in tooling, not prose. Decision order: (1) check whether a brew-installable CLI tool already does the job (`gh`, `jq`, `yq`, `rg`, `fd`, `lefthook`, `git-bug`, etc.) — if so, call it directly; (2) if no suitable tool exists, extract to `scripts/`. Classic example: `git-bug` replaces any custom issue-tracking script — install it once (`brew install git-bug`) and call it; don't reimplement issue queries in prose steps. Look for: numbered sequences of shell commands, grep/find/git patterns repeated across steps, file-existence or path-resolution logic, conditional branching described in prose ("if X then Y"), custom shell logic reimplementing JSON/YAML parsing, GitHub API calls, or bug/issue tracking, or any step labelled "always" / "never skip". Each is a candidate for tooling or `scripts/`. |
| Trigger phrases in body | Every `When to invoke` entry must produce a distinct, recognisable user signal |
| Announce line (if present) | Must match current skill name exactly |

Flag 1–2 map-not-a-manual signals as **Should fix**. Flag 3+ signals or body >2,000 words as **Must fix**. Flag 1 repeatable-process signal as **Should fix**. Flag 2+ repeatable-process signals as **Must fix**. Flag mismatched announce lines as **Must fix**.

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
