# <!-- Title — human title; file is plans/<YYYY-MM-DD-kebab-slug>.md -->

> **Release:** patch (hotfix)
> **Landed:** _assigned at land_

**Note:** Use this template when the entire plan is a single squash-commit pushed directly
after implementation, with no review cycle between phases.

---

## Overview

<!-- One paragraph: what this hotfix corrects and why it matters. -->

### Unchanged behaviors

<!-- Explicit regression contract: list existing types, operators, and call-sites that must
remain unchanged after this hotfix. -->

---

## Non-Goals

<!-- Scope exclusions that pre-empt drift. One line each. -->

- Any non-trivial feature addition — use the full plan template for that
- Structural refactoring unrelated to the fix

---

## Global Constraints

<!-- One line each — project-wide invariants this phase must respect. -->

- Zero warnings — `-warnings-as-errors` on all targets
- Bash-5 only (`#!/opt/homebrew/bin/bash`); no `mapfile`/`readarray` in raw tool shell
- No `Package.swift` dependency changes without explicit user approval

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Implement & Commit | Fix, format, lint, commit |

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| <!-- fix description --> | 1 | <!-- key steps --> | <!-- how to verify --> |

---

## Phase 1 — Implement & Commit

### Goal

<!-- One sentence: exactly what is being fixed. -->

### Interfaces

- **Consumes:** <!-- exact artifact names being fixed; "none" if net-new -->
- **Produces:** <!-- exact artifact names this phase corrects or creates -->

### Prerequisites

Clean working tree; no unrelated staged changes.

### Steps

1. <!-- Fix step description -->

2. <!-- Verification step -->

3. Commit with message:

   ```text
   <imperative summary of the fix>

   <2–4 sentence body: what was wrong, what was changed, why>
   ```

### Checklist

- [ ] <!-- specific fix deliverable -->
- [ ] `node --check` passes on changed `.js` files (if any)
- [ ] `markdown-review` skill run on changed `.md` files; violations fixed (if any)
- [ ] `shellcheck` reports zero violations on changed `.sh` files (if any)
- [ ] `code-review` skill (low effort) run; violations fixed
- [ ] Working tree clean after commit
