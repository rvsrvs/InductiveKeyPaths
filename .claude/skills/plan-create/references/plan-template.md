# Plan N — Title

> **Release:** <kind>
> **Landed:** _assigned at land_

---

## Overview

<!-- One paragraph: what this plan delivers and why it matters in the optics hierarchy. -->

### Delivered vs. deferred

| | Plan N-1 state | Plan N end state |
|---|---|---|
| Lenses | <!-- describe --> | <!-- describe --> |
| Prisms | <!-- describe --> | <!-- describe --> |
| Traversals | deferred | <!-- deferred or delivered --> |
| Mixed algebra | <!-- describe --> | <!-- describe --> |

### Unchanged behaviors

<!-- Explicit regression contract: list existing types, operators, and call-sites that must be byte-for-byte identical after this plan. -->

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
| 0 | Housekeeping | <!-- if needed --> |
| 1 | <!-- title --> | <!-- one-line --> |
| 2 | <!-- title --> | <!-- one-line --> |
| … | | |
| N-1 | Exports, Docs, CHANGELOG | Public API, DocC, Vision.md corrections, skills, CHANGELOG |
| N | Commit & Tag | `0.N.0` annotated tag |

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

## Phase 0 — Housekeeping _(omit if not needed)_

### Goal

Commit any files left over from Plan N-1 and correct the `0.(N-1).0` tag if necessary.

### Prerequisites

Plan N-1 Phase N-1 (Commit & Tag) complete `[x]`.

### Steps

1. Run `git status` — list all modified/untracked files.
2. Stage and commit them: `Plan N · Phase 0 — Housekeeping`.
3. Verify `git describe --tags HEAD` returns `0.(N-1).0`. Re-tag if not.

### Checklist

- [ ] Working tree clean after commit
- [ ] `git describe --tags HEAD` == `0.(N-1).0`

---

## Phase 1 — <!-- Title -->

### Goal

<!-- One sentence. -->

### Interfaces

- **Consumes:** <!-- exact type/protocol/operator names from prior phases this phase depends on; "none" if first phase -->
- **Produces:** <!-- exact type/protocol/operator names this phase introduces for later phases to use -->

### Prerequisites

Phase 0 checklist all `[x]` (or Plan N-1 Phase N-1 if no Phase 0).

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
- [ ] Verified by — <!-- optional (advisory, Plan 3.4 D4): name the executable reference that checks this phase's acceptance property — a `law-verify` case, snapshot suite, or `Vision.md` example function — instead of restating the property in prose. Omit the line when no testable property applies. See coding-standards references/context/01-ContextEngineering.md §18.5. -->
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

### Steps

1. Audit `Sources/` — add `public` to any type/member that belongs in the public API.
2. Add/update DocC documentation comments on all new public symbols.
3. Fix any Vision.md inconsistencies introduced by this plan (e.g., namespace name changes).
4. Create or update any skills introduced by this plan; invoke `skill-creator` for each.
5. Run `/context-review`; resolve all Must-fix items before proceeding.
   - CLAUDE.md must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.
6. Remove any stale skill references from CLAUDE.md.
7. Add a CHANGELOG entry for each phase completed in this plan.
8. Update the Evolution series progress table in CHANGELOG.md.

### Checklist

- [ ] All new public symbols have DocC comments
- [ ] Vision.md reflects current API (no stale type names or namespace names)
- [ ] New skills created (invoked `skill-creator`); CLAUDE.md updated if needed
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] Stale skill references removed from CLAUDE.md
- [ ] CHANGELOG entries added for all phases
- [ ] Evolution table updated
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase N — Commit & Tag

### Goal

Create the `0.N.0` release commit and annotated tag.

### Prerequisites

Phase N-1 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan N · Phase N — Commit & Tag

   <2–4 sentence summary of what Plan N delivered>

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. Tag:

   ```bash
   git tag -a 0.N.0 -m "Plan N complete — <one-line summary>"
   git log --oneline -1   # confirm tag lands on correct commit
   ```

### Checklist

- [ ] Working tree clean
- [ ] Commit created with correct message format
- [ ] Tag `0.N.0` on HEAD
- [ ] `git describe --tags HEAD` == `0.N.0`
