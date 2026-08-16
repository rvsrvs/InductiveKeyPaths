---
name: plan-create
description: This skill should be used when the user asks to create or draft a new plan file, date-slug plan under plans/, or a PlanN.md for this project; ends with a mandatory /plan-lifecycle:plan-review step before implementation.
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: explicit
---

# Plan Create

## Pre-flight — verify and rebase the worktree branch

Before anything else, run the branch-discipline gate with `--rebase` so the new plan is
authored on a branch that is current with `origin/master`:

```bash
harness exec enforce-worktree-branch.sh --preflight --rebase
```

Non-zero → **HALT**. Do not parse args, interview, or create any file. A non-zero exit means
the tree is detached, on the wrong branch, or the rebase failed (conflicts, dirty tree, fetch
failure). Do not attempt to resolve it yourself.

---

## Invocation

```text
/plan-lifecycle:plan-create "<plan title>" "<one-line description>" [--release major|minor|patch] [--allow-dewey]
```

Parse args (mint date-slug, `FILE`, `RELEASE`):

```bash
/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/parse-args.sh" \
  "<plan title>" ["description"] [--release <kind>]
```

If title or description is missing, ask first. Full label rules, Dewey guard, clash suffixes,
and release semantics: `references/label-and-args.md`. **Release kind** is settled on
invocation (`--release`) or in interview **Group B** — not Group C.

---

## Step 1 — Dispatch the Project Scout

Dispatch a Project Scout **before** reading project documents in the authoring context. Load
`references/project-scout-brief.md`, substitute `PLAN`, `DESCRIPTION`, `FILE`, and `RELEASE`
from `parse-args.sh`, and pass that brief to the scout agent.

Use the scout summary exclusively during the interview — do not accumulate the raw reference
corpus. Canonical scout pattern: `core:scout` skill.

**Fallback:** If the scout cannot read `README.md`, proceed with the reference documents read
directly in order: `VisionSupplement.md`, `Vision.md`, `GeneralizedAlgebraicDataTypes.md`, and
the most recent prior plan file.

---

## Step 2 — Interview

Interview **before writing a single line** of the plan. Present one group at a time; full
question lists live in `references/interview-groups.md` (Groups A–G).

Remember: **Group B** settles release kind; **Group C** is phase structure only.

---

## Step 3 — Synthesize and confirm

Summarize:

- Plan title and **label** (date-slug); **release kind** (not a concrete version)
- Key deliverables and explicit non-goals
- Proposed phase list (one line each, Dewey-decimal phase numbers)
- Architectural decisions for the Decision Log
- Unchanged behaviors (regression contract)
- Top risks and mitigations
- Remaining open questions

Ask the user to confirm or correct **before writing the plan**.

---

## Step 4 — Write the plan

1. Load `references/plan-template.md` and `references/phase-gate.md`.
2. Follow `references/write-plan-checklist.md` (header `Release` / `Landed`, mandatory
   sections, per-phase shape, terminal Exports + Commit & Tag, Open Questions).
3. Write to `FILE` from `parse-args.sh`. Fill every placeholder — no leftover `<!-- -->`.
4. Template path: `.claude/skills/plan-create/references/plan-template.md` (see `CLAUDE.md` §
   Implementing a plan for any project-local override).

Do **not** hard-code a version; land assigns it from the release kind.

Write-checklist hint: after drafting, run
`check-plan-structure.sh plans/<file>` so Release / Judge / checklist greps
are clean before `/plan-lifecycle:plan-review` Step 0.

---

## Step 5 — Commit and import

Feature branches never stage `plans/INDEX.md` (Plan
`2026-07-30-index-master-only-land-fill`). Commit the plan file only — **no**
`plan-index.sh add`. INDEX gains the row post-merge on the land path.

After committing, import the new plan into the live DAG so it is immediately
available to `plan-lifecycle:plan-implement` and `plan-lifecycle:phase-ledger`:

```bash
harness exec plan-import.sh import --file "plans/$FILE"
```

This import is idempotent per slug — a re-run is a no-op if the entry already
exists. `plan-lifecycle:plan-review` **does not** re-import; plan-create is the one and only
import point for a new plan.

---

## Step 6 — After writing

Tell the user to run `/plan-lifecycle:plan-review` against the new plan file before Phase 1. Do not begin
implementation.

## Bundled references

| Resource | Concern |
|---|---|
| `references/label-and-args.md` | Plan label rules: date-slug minting, Dewey guard, release kind |
| `references/project-scout-brief.md` | Scout dispatch payload (date-slug aware) |
| `references/interview-groups.md` | Groups A–G interview questions |
| `references/write-plan-checklist.md` | Step 4 fill rules |
| `references/plan-template.md` | Plan document scaffold |
| `references/phase-gate.md` | Per-phase build/format/lint/review gate |
| `scripts/parse-args.sh` | Mint `PLAN` / `FILE` / `RELEASE` |

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
