# Interview groups (plan-create Step 2)

Present **one group at a time**, wait for answers, then continue. Do not write the plan until
Step 3 confirmation.

## Group A — Scope and deliverables

- What is the primary new type, protocol, or abstraction this plan introduces?
- What does this plan explicitly **defer** to a later plan?
- What is the minimum viable deliverable — if the plan stopped after Phase 1, what would still be useful?
- Are there any existing types or APIs from prior plans that this plan **replaces or removes**?
- Are any open bugs (from `OPEN_BUGS` in the scout summary) relevant to this plan and should be incorporated or closed?

## Group B — Architectural decisions

- What are the key design tradeoffs this plan must resolve? (e.g., protocol vs. struct, operator spelling, macro vs. manual conformance)
- Are there naming constraints or operator reservations that must be locked in Phase 1 and held across all later phases? (Derive from the scout's NAMING_CONVENTIONS and HARD_CONSTRAINTS fields.)
- Does this plan require any changes to `Package.swift` dependencies? (**User must approve any dependency changes before they appear in the plan.**)
- What **release kind** should this plan declare — `major`, `minor`, or `patch`? This is a versioning decision, not a phase-structure one: it sets the bump magnitude the land-time tagger applies to origin's current max tag (Plan 3.2, D1/D4). Default **`patch`** if the user has no preference (tooling-only / additive plans); use `minor` or `major` only when the library API or product story needs it; honor `--release` if it was passed on invocation.

## Group C — Phase structure

- How many implementation phases does the user expect? (The plan always ends with an Exports/Docs phase and a Commit & Tag phase.)
- What is the natural ordering of deliverables — what must exist before what?
- Is a Phase 0 housekeeping step needed? (Uncommitted work from the prior plan, leftover cleanup.)

> The plan's **release kind** is settled in **Group B** (a versioning decision), not here — the
> Commit & Tag phase records that kind; the concrete version is assigned at land, not by phase
> structure.

## Group D — Correctness and testing

- What correctness properties (laws, invariants, round-trip properties) apply to the new type(s)?
- Which verification skills or tools should validate those properties?
- Are there canonical example types from prior plans that should be updated or replaced as the demo?

> **Prefer a rich (code-based) reference over prose that restates a testable property**
> (advisory, Plan 3.4 D4). When a phase's acceptance criterion *is* a testable property —
> express it as a reference to the executable artifact that checks it (`law-verify` case,
> snapshot suite, or a `Vision.md` example function) rather than re-narrating the property.
> See `coding-standards` → `references/context/01-ContextEngineering.md` §18.5.

## Group E — Documentation and skills

- Which reference documents (from `README.md` § Reference Documents) will need corrections after this plan lands?
- Does this plan require any new project skills? If so, what should they do?
- Should any existing skills be retired or updated?

## Group F — Migration constraints

- Does this plan introduce any new prohibited constructs beyond those in `CLAUDE.md`?
- Are there any prior-plan patterns that become deprecated in this plan and must be migrated away from?
- Will any public API symbols be renamed or removed? (These require a CHANGELOG "Removed" entry.)

## Group G — Non-goals, counterexamples, and risks

- What does this plan explicitly **not** do? Name things that might seem in-scope but are deferred or out of scope.
- Name 2 **canonical usage examples** — concrete expressions that should work after the plan. Name 2 **edge cases** that must also work.
- Name existing types, operators, or behaviors that must remain **unchanged** after this plan. (Regression contract.)
- What are the top 1–3 risks? For each: what goes wrong, and what is the recovery path if a phase stalls?
