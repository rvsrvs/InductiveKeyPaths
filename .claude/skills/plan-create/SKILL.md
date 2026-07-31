---
name: plan-create
description: This skill should be used when the user asks to create or draft a new PlanN.md for this project.
---

# Plan Create

## Invocation

```text
/plan-create "<plan title>" "<one-line description>" [--release major|minor|patch] [--allow-dewey]
```

- `"<plan title>"` — the plan's **title**. New plans are minted as a **date-slug**
  label `YYYY-MM-DD-<kebab-title>` (Plan 3.8, D1), e.g. `2026-07-27-affine-traversal`,
  stored as `plans/<slug>.md`. The date is the creation date (`date -u +%F`); the kebab
  comes from the title. On a genuine same-day + same-title clash the generator appends
  `-2`, `-3`, … (D5). The label is deliberately **not** a version: concrete semver
  versions are computed at land time from the declared release kind (Plan 3.2, D1/D4).
  - **Dewey (deprecated) — blocked for new plans:** Plan 3.8 (D6) was the
    Dewey→date-slug boundary, so a Dewey-decimal id (`3`, `2.2`, `4a`) supplied for
    a **new** plan is now **rejected** by `parse-args.sh` (exit 2), steering the
    author to a date-slug (Plan `2026-07-29-plan-dag-hardening-self-triage`, Phase 6,
    D4). The rare legitimate case — resurrecting an in-flight historical Dewey plan —
    uses the `--allow-dewey` escape hatch. This guard fires at **authoring only**; the
    dual-form **resolvers are untouched**, so historical Dewey labels (e.g. the
    immutable `plan: Plan3.8` tag trailer) still resolve everywhere (Plan 3.8, D3).
  - Phases within a plan remain Dewey-decimal (`1`, `1.2`, `2`, …); a phase `1.2` is an
    interpolated step added when a phase needs splitting after the plan was written.
- `"<one-line description>"` — user's initial intent; seeds the Overview and title, but the interview may refine it.
- `--release major|minor|patch` — the plan's release kind (default `patch`). This is the authoritative bump magnitude the land-time tagger applies; it is written into the plan header (Step 4). INDEX is **not** updated at create time (filled post-merge only). Prefer `patch` for tooling-only plans; use `minor`/`major` only when the library surface or product story warrants it.

Parse arguments by running:

```bash
REPO=$(git rev-parse --show-toplevel)
bash "$REPO/.claude/skills/plan-create/scripts/parse-args.sh" "<plan title>" ["description"] [--release <kind>]
# outputs: PLAN=<date-slug>  PLAN_DIR=plans  FILE=plans/<slug>.md  RELEASE=<kind>  DESCRIPTION=...
```

If the title or description is missing, ask for it before running the script. If `--release` is omitted the interview (Group C) settles the kind before the plan is written.

---

## Step 1 — Dispatch the Project Scout

Dispatch a Project Scout agent before reading any project documents yourself. The scout reads the full reference corpus and returns a compact project state summary. Use the summary exclusively during the interview — do not accumulate the raw reference documents in your own context.

Project Scout agent prompt:

> You are a Project Scout. Read the project's reference documents and return a compact project state summary. Do not edit any files.
>
> Plan being created: Plan [N] — "[DESCRIPTION]"
>
> If `.claude/PROJECT.md` exists, read it first — it lists the reference documents and their reading order. If it does not exist, read in order: `Vision.md`, `README.md`, `CHANGELOG.md`, and the highest-numbered `PlanN.md` file present.
>
> Run `bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug` (the kind-scoped, ref-based bug view — a plan item never appears in it, D6; `git bug ls`'s bleve index is stale on git-bug 0.10.1 and is never used for a listing) and note any open issues. Read each reference document fully. Return this structured summary and nothing else:
>
> ```text
> PROJECT_PURPOSE: <one paragraph from the purpose statement>
>
> REFERENCE_DOCS:
> <list of reference documents found, with their paths>
>
> NAMING_CONVENTIONS:
> <bullet list — type naming rules, reserved operators, operator spelling constraints>
>
> HARD_CONSTRAINTS:
> <bullet list — from Evolution.md or equivalents: prohibited constructs, migration rules>
>
> LAST_PLAN_DELIVERED:
> <plan number and version, one sentence per major deliverable>
>
> CURRENT_API_SURFACE:
> <bullet list of current public types, protocols, and operators>
>
> OPEN_QUESTIONS:
> <unresolved questions from the last plan's Open Questions section, or "none">
>
> SKILL_INVENTORY:
> <bullet list of skills in .claude/skills/ relevant to this project domain>
>
> OPEN_BUGS:
> <list of open git-bug IDs and titles from `plan-bug-enumerate.sh --kind bug`, or "none">
>
> PLAN_FILE_PATH: Plan[N].md
> VERSION_TARGET: <derived from plan numbering rules>
> MISSING: <"PROJECT.md absent" if not found; otherwise "none">
> ```

After the scout returns, proceed to Step 2 using the summary. Do not read any reference document yourself. (This implements the Scout pattern — see the `scout` skill for the canonical template and brief field design rules.)

**Fallback:** If the scout reports `MISSING: PROJECT.md absent`, tell the user that `.claude/PROJECT.md` is absent and should be created after this plan is complete. Proceed with the interview using the summary the scout was able to build.

---

## Step 2 — Interview

After the scout returns, interview the user **before writing a single line of the plan**. Present one group at a time, wait for answers, then continue.

### Group A — Scope and deliverables

- What is the primary new type, protocol, or abstraction this plan introduces?
- What does this plan explicitly **defer** to a later plan?
- What is the minimum viable deliverable — if the plan stopped after Phase 1, what would still be useful?
- Are there any existing types or APIs from prior plans that this plan **replaces or removes**?
- Are any open bugs (from `OPEN_BUGS` in the scout summary) relevant to this plan and should be incorporated or closed?

### Group B — Architectural decisions

- What are the key design tradeoffs this plan must resolve? (e.g., protocol vs. struct, operator spelling, macro vs. manual conformance)
- Are there naming constraints or operator reservations that must be locked in Phase 1 and held across all later phases? (Derive from the scout's NAMING_CONVENTIONS and HARD_CONSTRAINTS fields.)
- Does this plan require any changes to `Package.swift` dependencies? (**User must approve any dependency changes before they appear in the plan.**)
- What **release kind** should this plan declare — `major`, `minor`, or `patch`? This is a versioning decision, not a phase-structure one: it sets the bump magnitude the land-time tagger applies to origin's current max tag (Plan 3.2, D1/D4). Default **`patch`** if the user has no preference (tooling-only / additive plans); use `minor` or `major` only when the library API or product story needs it; use `--release` if it was passed on invocation.

### Group C — Phase structure

- How many implementation phases does the user expect? (The plan always ends with an Exports/Docs phase and a Commit & Tag phase.)
- What is the natural ordering of deliverables — what must exist before what?
- Is a Phase 0 housekeeping step needed? (Uncommitted work from the prior plan, tag corrections.)

> The plan's **release kind** is settled in Group B (a versioning decision), not here — the Commit & Tag phase records that kind, but the concrete version is assigned at land, not by phase structure.

### Group D — Correctness and testing

- What correctness properties (laws, invariants, round-trip properties) apply to the new type(s)?
- Which verification skills or tools should validate those properties?
- Are there canonical example types from prior plans that should be updated or replaced as the demo?

> **Prefer a rich (code-based) reference over prose that restates a testable property** (advisory,
> Plan 3.4 D4). When a phase's acceptance criterion *is* a testable property — a round-trip law, an
> invariant, a snapshot — express it as a reference to the executable artifact that checks it
> (`law-verify` case, snapshot suite, or a `Vision.md` example function) rather than re-narrating the
> property in prose. The test suite and the type-checker *are* the specification; re-stating them
> duplicates a maintained artifact. Prose stays valid where no executable form fits. See
> `coding-standards` → `references/context/01-ContextEngineering.md` §18.5.

### Group E — Documentation and skills

- Which reference documents (from `.claude/PROJECT.md`) will need corrections after this plan lands?
- Does this plan require any new project skills? If so, what should they do?
- Should any existing skills be retired or updated?

### Group F — Migration constraints

- Does this plan introduce any new prohibited constructs beyond those in `CLAUDE.md`?
- Are there any Plan N-1 patterns that become deprecated in Plan N and must be migrated away from?
- Will any public API symbols be renamed or removed? (These require a CHANGELOG "Removed" entry.)

### Group G — Non-goals, counterexamples, and risks

- What does this plan explicitly **not** do? Name things that might seem in-scope but are deferred or out of scope.
- Name 2 **canonical usage examples** — concrete expressions that should work after the plan. Name 2 **edge cases** that must also work.
- Name existing types, operators, or behaviors that must remain **unchanged** after this plan. (Regression contract.)
- What are the top 1–3 risks? For each: what goes wrong, and what is the recovery path if a phase stalls?

---

## Step 3 — Synthesize and confirm

Summarize what you heard:

- Plan title and version target
- Key deliverables and explicit non-goals
- Proposed phase list (one line each, Dewey-decimal numbered)
- Architectural decisions to record in the Decision Log
- Unchanged behaviors (regression contract)
- Top risks and mitigations
- Any open questions that remain unresolved

Ask the user to confirm or correct the summary **before writing the plan**.

---

## Step 4 — Write the plan

Load `references/plan-template.md` for the canonical plan structure. Load `references/phase-gate.md` for the required phase-gate checklist content.

Use the template path from `.claude/PROJECT.md` (Skill Configuration → `plan-create`).

Write the plan to the `FILE` path from `parse-args.sh` (`plans/<slug>.md` for a date-slug
label, or `plans/Plan<N>.md` for a deprecated Dewey label — the value already includes the
`plans/` prefix).

Fill every placeholder from the interview answers — **no `<!-- placeholder -->`-style comments may remain**. All four sections must be populated:

- **Non-Goals** — scope exclusions
- **Unchanged Behaviors** — regression contract
- **Risks & Mitigations** — top risks with recovery paths
- **Decision Log** — at minimum D1, with the table row AND a prose subsection

Write the plan's **release kind** into the header as a single greppable line — this is the
canonical, authoritative source of the bump magnitude the land-time tagger reads (Plan 3.2, D2):

```markdown
> **Release:** <RELEASE>
> **Landed:** _assigned at land_
```

Use the `RELEASE` value from `parse-args.sh` (or the interview's Group B answer). The `Landed:`
line is a placeholder the land-time tagger fills with the concrete version at land (Plan 3.8,
D2) — do **not** hard-code a `0.N.0` version, which is no longer derived from the plan label.

Every phase must include:

- **Goal** — one sentence
- **Interfaces** — Consumes / Produces (exact type/protocol/operator names)
- **Prerequisites** — prior phase checklist all `[x]`
- **Steps** — numbered, with canonical Swift code examples where known
- **Checklist** — ending with fast diagnostics, full build, format, lint, and code-review items

When a phase's acceptance criterion is a testable property, cite the executable artifact that
checks it via the checklist's optional **"Verified by"** line (naming the `law-verify` case,
snapshot suite, or `Vision.md` example function) rather than restating the property in prose —
the rich-reference convention (advisory, Plan 3.4 D4; `coding-standards` →
`references/context/01-ContextEngineering.md` §18.5). Prose stays valid where no executable form fits.

The second-to-last phase is always **Exports, Docs, CHANGELOG** and the last is always **Commit & Tag** (the version tag is computed at land from the declared release kind, not derived from the plan number).

Any open questions from Step 3 go into an **Open Questions** section at the end — not dropped silently.

---

## Step 5 — Do **not** register in plans/INDEX.md

Feature branches never stage `plans/INDEX.md` (Plan `2026-07-30-index-master-only-land-fill`,
D1/D8; bugs `40837a2` / `cf0d897`). After writing the plan file:

- Commit the plan file (and any plan-bug create) only — **no** `plan-index.sh add`.
- INDEX gains the row **post-merge** via the land-path index-fill + correction PR (not on this
  branch). In-flight PRs that already touch INDEX are fine; new work does not.

The plan file header written in Step 4 remains the authority for the release kind.

---

## Step 6 — After writing

Tell the user to run `/plan-review` against the new plan file before starting Phase 1. Do not begin implementation.
