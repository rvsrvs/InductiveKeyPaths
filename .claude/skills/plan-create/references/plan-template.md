# <!-- Title — human title; file is plans/<YYYY-MM-DD-kebab-slug>.md -->

> **Release:** <kind>
> **Landed:** _assigned at land_
> **Spec:** <!-- optional: path to design doc, e.g. docs/specs/YYYY-MM-DD-foo-design.md; navigational only, not stored in git-bug -->

---

## Overview

<!-- One paragraph: what this plan delivers and why it matters. -->

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Lenses | <!-- describe --> | <!-- describe --> |
| Prisms | <!-- describe --> | <!-- describe --> |
| Traversals | deferred | <!-- deferred or delivered --> |
| Mixed algebra | <!-- describe --> | <!-- describe --> |

### Unchanged behaviors

<!-- Explicit regression contract: list existing types, operators, and call-sites that must remain unchanged after this plan. -->

---

## Non-Goals

<!-- Scope exclusions that pre-empt drift. One line each. -->
- <!-- what this plan explicitly defers -->
- <!-- what this plan does not touch -->

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| <!-- risk description --> | Low/Med/High | <!-- recovery path if phase stalls --> |

---

## Global Constraints

<!-- One line each — project-wide invariants every phase must respect. -->
- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- <!-- plan-specific naming constraints, operator reservations, etc. -->

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | <!-- if needed; omit row if no Phase 0 --> |
| 1 | <!-- title --> | <!-- one-line --> |
| 2 | <!-- title --> | <!-- one-line --> |
| … | | |
| N-1 | Exports, Docs, CHANGELOG | Public API, DocC, Vision.md corrections, skills, CHANGELOG |
| N | Commit & Tag | Plan commit; release kind recorded; **version tag at land** |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | <!-- title --> | <!-- why this mattered --> | <!-- alternatives rejected --> | <!-- chosen approach --> |
| D2 | | | | |

### D1 — <!-- Decision title -->

<!-- Rationale paragraph explaining D1 in depth. -->

```swift
// Canonical code example demonstrating the decision
```

### D2 — <!-- Decision title -->

<!-- Rationale paragraph. -->

```swift
// Canonical code example
```

<!-- Add D3, D4, … as needed -->

---

## Architectural Notes

<!-- Key design constraints or invariants that span phases.
     If none apply, write exactly: "This plan introduces no new architectural constraints."
     Silent omission is not acceptable (write-plan-checklist.md gates this section). -->

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| ...                | ...       | ...       | ...          |

---

## Phase 0 — Housekeeping _(omit if not needed)_

### Goal

Commit leftover work from the prior plan and leave a clean tree before Phase 1.

### Prerequisites

Prior plan's final phase checklist complete `[x]` (or none if first plan on branch).

> Judge: exempt — housekeeping phase has no testable unit.

### Steps

1. Run `git status` — list all modified/untracked files.
2. Stage and commit them with a phase-0 message naming this plan's **label** (date-slug), not a version.
3. Confirm the working tree is clean. Do **not** create a release tag here.

### Checklist

- [ ] Working tree clean after commit
- [ ] No annotated release tag created in this phase (tags are assigned at land)

---

## Phase 1 — <!-- Title -->

### Goal

<!-- One sentence. -->

### Interfaces

- **Consumes:** <!-- exact type/protocol/operator names from prior phases; "none" if first phase -->
- **Produces:** <!-- exact type/protocol/operator names this phase introduces -->

### Prerequisites

Phase 0 checklist all `[x]` (or prior plan final phase if no Phase 0).

### Judge

- `fooBarRoundTrips()` — asserts that `Foo.bar` round-trips through `baz`
- `law_foo_isIdentity` in `LawVerifyTests.swift` — property: `bar(foo) == foo`

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. <!-- Step description -->

   ```swift
   // Canonical implementation if known
   ```

2. <!-- Step description -->

3. <!-- Step description -->

### Checklist

- [ ] <!-- specific deliverable 1 -->
- [ ] <!-- specific deliverable 2 -->
- [ ] Verified by — <!-- optional (advisory, Plan 3.4 D4): name the executable reference that checks this phase's acceptance property — a `law-verify` case, snapshot suite, or `Vision.md` example function. Omit when no testable property applies. -->
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase N-1 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, update documentation, create skills, and record the CHANGELOG entry.

### Prerequisites

Phase N-2 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Audit `Sources/` — add `public` to any type/member that belongs in the public API.
2. Add/update DocC documentation comments on all new public symbols.
3. Fix any Vision.md inconsistencies introduced by this plan.
4. Create or update any skills introduced by this plan; invoke `skill-creator` for each.
5. Run `/context-review`; resolve all Must-fix items before proceeding.
   - CLAUDE.md must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.
6. Remove any stale skill references from CLAUDE.md.
7. Add a CHANGELOG entry for each phase completed in this plan.
8. Update the Evolution series progress table in CHANGELOG.md if applicable.

### Checklist

- [ ] All new public symbols have DocC comments
- [ ] Vision.md reflects current API (no stale type or namespace names)
- [ ] New skills created (invoked `skill-creator`); CLAUDE.md updated if needed
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] Stale skill references removed from CLAUDE.md
- [ ] CHANGELOG entries added for all phases
- [ ] Evolution table updated if applicable
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase N — Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The **annotated release tag is not
created here** — it is computed at land from the header `Release:` kind and origin's max tag
(Plan 3.2 / 3.8).

### Prerequisites

Phase N-1 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message naming the plan **label** (date-slug), not a invented version:

   ```text
   Plan <label> · Phase N — Commit & Tag

   <2–4 sentence summary of what this plan delivered>
   Release kind: <major|minor|patch> (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch for the release. Land path /
   `plan-tag-on-merge` (or maintainer process) stamps the version on the master merge commit
   and fills `> **Landed:** X.Y.Z` in the plan header.

### Checklist

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** <kind>` and `> **Landed:** _assigned at land_`
