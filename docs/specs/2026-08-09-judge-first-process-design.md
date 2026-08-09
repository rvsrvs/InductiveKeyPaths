# Judge-First Process — Design Spec

**Date:** 2026-08-09  
**Plan slug:** `2026-08-09-judge-first-process`  
**Release kind:** PATCH  
**Source:** Evaluation of @undefinedKi's "Graph Engineering" article (X post 2080992300893675775)

---

## Problem

Three process gaps surfaced during evaluation of the article's recommendations:

1. **No judge-first gate.** Phases define a goal and steps but no mechanical exit condition written *before* implementation begins. The closest thing we have is the final build+test check, but it isn't specified upfront per-phase.

2. **Unanchored rule citations in code-review.** The `RULE:` field in review findings names a rule inline (`@escaping closure prohibited`) but doesn't cite the specific file and section in `coding-standards/`. This means repeated violations can't be traced back to the rule that needs strengthening.

3. **No judge requirement at plan-authoring time.** A phase without a testable property can enter `plan-implement` undetected. The gap needs to be closed at plan-review time, not just at implementation time.

---

## Design

### Phase 1 — Rule citations in code-review

**File changed:** `.claude/skills/code-review/references/agent-brief.md`

The report format's `RULE:` line gains a mandatory bracketed file+section citation:

```text
RULE: [skills/coding-standards/references/swift/core/01-QuickReference.md §Prohibited Constructs (Non-Macro Code)] @escaping closure prohibited outside macro targets
```

Rules:

- Every `RULE:` line must begin with `[<relative-path-from-.claude/> §<section-heading>]`.
- When the violation comes from `Evolution.md` (migration constraints), cite the relevant epoch heading, e.g. `[Evolution.md §Protocol Stack Removal]`.
- When the violation comes from `CLAUDE.md` directly, cite `[CLAUDE.md §<heading>]`.
- A finding without a bracketed citation is malformed and the review is not considered complete.

**Why citations matter:** A citation that appears three times across a session's review logs signals a rule that needs strengthening at source — one sentence added to `coding-standards/` eliminates the recurrence class. Without citations, the feedback loop from "repeated finding" to "fix the rule" is invisible.

**Agent-brief change (report format section replacement):**

```text
**Report format** — for each violation:

FILE: Sources/Foo.swift:42
RULE: [skills/coding-standards/references/swift/core/01-QuickReference.md §Prohibited Constructs (Non-Macro Code)] @escaping closure prohibited outside macro targets
CODE: func register(handler: @escaping () -> Void)
FIX:  func register() async -> Void

Every RULE: line must begin with a bracketed file+section citation in the form
[<path-relative-to-.claude/> §<section-heading>]. A finding without a citation is malformed.
```

---

### Phase 2 — `### Judge` subsection in plan template

**Files changed:**

- `.claude/skills/plan-create/references/plan-template.md`
- `.claude/skills/plan-review/SKILL.md` (new Must-fix check)

#### Template change

Every non-terminal, non-housekeeping phase block gains a `### Judge` subsection placed **before** `### Steps`:

```markdown
### Judge

- `fooBarRoundTrips()` — asserts that `Foo.bar` round-trips through `baz`
- `law_foo_isIdentity` in `LawVerifyTests.swift` — property: `bar(foo) == foo`

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.
```

Format rules:

- Each bullet names an exact `@Test` function name or `law-verify` case name, followed by a one-sentence description of the property it asserts.
- At minimum one bullet is required.
- The `> These must fail…` rationale line is boilerplate scaffolded by plan-create verbatim.

**Exempt phases** (no Judge required, plan-create scaffolds a note instead):

| Phase | Exemption note scaffolded by plan-create |
|---|---|
| Phase 0 (Housekeeping) | `> Judge: exempt — housekeeping phase has no testable unit.` |
| Phase N-1 (Exports, Docs, CHANGELOG) | `> Judge: exempt — documentation and export phase.` |
| Phase N (Commit & Tag) | `> Judge: exempt — commit-and-tag phase has no testable unit.` |

A plan author who concludes a non-exempt phase genuinely has no testable property must split it: extract the untestable part into a housekeeping sub-phase and keep the testable work in a phase that can have a Judge.

#### plan-review Must-fix check

New check added to `plan-review`:

> For each phase that is not Phase 0, Phase N-1, or Phase N: scan the phase block for a `### Judge` subsection. If absent, emit:
>
> `MUST-FIX: Phase <N> — "<title>" has no ### Judge section. Define at least one @Test or law-verify predicate, or split the phase.`

This gates the plan before `plan-implement` is ever invoked.

---

### Phase 3 — Enforcement in phase-implement

**Files changed:**

- `.claude/skills/phase-implement/references/scout-brief-spec.md`
- `.claude/skills/phase-implement/SKILL.md`

#### Scout brief addition

The scout reads the `### Judge` section and includes it verbatim:

```text
JUDGE:
<verbatim copy of Phase N's ### Judge section bullets, or "exempt" for Phase 0/N-1/N>
JUDGE_PRESENT: yes | no | exempt
```

`JUDGE_PRESENT: no` causes the scout to set `PREREQUISITES_MET: no` with reason:
`"Phase N has no ### Judge section — plan-review must pass before phase-implement is invoked."`

`JUDGE_PRESENT: exempt` → judge gate is skipped; phase proceeds normally.

#### Two-commit structure for judged phases

After Step 6 (surface ambiguities) and before the implementation steps, phase-implement inserts:

---

**Step 6.5 — Write failing judge tests** *(judged phases only; skip when JUDGE_PRESENT is exempt)*

1. Write `@Test` functions (or `law-verify` entries) with the exact names listed in the scout's `JUDGE:` field. Do not write any implementation code in this step.
2. Run `RunAllTests`. **Every judge test must fail.** If any judge test passes before implementation:
   - The test does not assert the right property — revise it, or
   - The feature already exists — stop and report to the user.
   Resolve before continuing.
3. Commit as:

   ```text
   Plan <PLAN> · Phase <PHASE> · Judge — RED
   ```

   This commit contains **only** the judge test files. Implementation code is not included.

---

The existing Step 7 (build check) gains one new requirement:

> After `BuildProject` reports clean, run `RunAllTests`. Every test named in the scout's `JUDGE:` field must pass. A failing judge test at this point is a **phase-completion blocker** — not a deferred bug and not an out-of-scope finding.

**Resulting two-commit shape for every judged phase:**

```text
Plan 2026-08-09-foo · Phase 2 · Judge — RED    ← judge tests only; all failing
Plan 2026-08-09-foo · Phase 2 — Implement Foo  ← implementation; judge tests now GREEN
```

The phase-ledger records completion on the GREEN commit. The RED commit is git-verifiable proof the judge was valid before implementation began.

---

## Non-Goals

- No changes to Swift source files — this is a pure process plan.
- No new skills created — all changes are additive edits to existing skill files and the plan template.
- The "discard bootstrap" pattern from the article is not addressed — it does not map to library development workflow where Phase 0 produces git state, not file artifacts.
- Model selection (Sonnet workers / Opus reviewers) is not addressed — build time, not inference cost, is the bottleneck here.

---

## Files changed by phase

| Phase | Files |
|---|---|
| 1 | `.claude/skills/code-review/references/agent-brief.md` |
| 2 | `.claude/skills/plan-create/references/plan-template.md`, `.claude/skills/plan-review/SKILL.md` |
| 3 | `.claude/skills/phase-implement/references/scout-brief-spec.md`, `.claude/skills/phase-implement/SKILL.md` |

---

## Decision Log

| ID | Decision | Outcome |
|---|---|---|
| D1 | Two-commit vs. one-commit for judged phases | Two commits: RED (judge only) + GREEN (implementation). Gives git-verifiable proof the judge was valid before implementation. Compatible with the single-commit-per-phase invariant because the phase-ledger records completion on the GREEN commit only. |
| D2 | Which phases are exempt from Judge | Phase 0 (housekeeping), Phase N-1 (docs/exports), Phase N (commit & tag). All other phases require a Judge section. A phase with no testable unit must be split rather than exempted. |
| D3 | Citation scope | Exact file path + section heading within `.claude/`. Human-readable topic keys (e.g. `coding-standards: swift no-@escaping`) were rejected because they can't be grepped to find the rule that needs strengthening. |
| D4 | Where the Judge gate lives | Both at plan-review time (Must-fix check) and at phase-implement time (scout PREREQUISITES_MET: no). Defence in depth: plan-review catches it at authoring, scout catches it if someone bypasses plan-review. |
