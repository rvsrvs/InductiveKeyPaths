# PlanSmoke — Smoke Test Plan

Minimal two-phase plan used by Plan 2.5 Phase 6 to verify `plan-implement` end-to-end behavior.

---

## Phase 1 — Create smoke output

### Goal

Create a single test file to verify the phase creation and commit flow.

### Prerequisites

None.

### Steps

1. Create the file `.claude/test-plans/smoke-output.txt` with the single line `hello`.

### Checklist

- [x] `.claude/test-plans/smoke-output.txt` exists with content "hello"

---

## Phase 2 — Edit smoke output

### Goal

Edit the smoke output file to demonstrate the phase editing flow and trigger
`phase-review`'s scope detection via a planted out-of-scope artifact.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Edit `.claude/test-plans/smoke-output.txt` — replace the content `hello` with `world`.

### Checklist

- [ ] `.claude/test-plans/smoke-output.txt` content is "world"
- [ ] `.claude/test-plans/planted-violation.txt` exists with content "planted violation"
