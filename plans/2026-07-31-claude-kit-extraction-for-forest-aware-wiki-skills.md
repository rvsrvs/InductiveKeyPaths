# Forest-aware wiki-ingest hardening + kit half design scaffold

> **Release:** patch
> **Landed:** 0.3.22

**Label / filename:** `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills`  
(Product-first title; slug kept for continuity with the draft commit.)

---

## Overview

Follow-on to Plan `2026-07-30-wiki-federation-split-design` (landed **0.3.21**). That plan
shipped the **knowledge-flows / federation** half of design
`docs/specs/2026-07-29-wiki-federation-split-design.md` (Brain hub + TypeTheory + Tooling + IKP,
registry, migrate/sync, forest-aware lint) and already added **registry-gated concern→wiki
routing prose** to `wiki-ingest` (destination table, ambiguous→review, reserved-prefix links).
Design §2a **kit half** and §2c step 3 remain open at the program level.

This plan's **shippable product** is **hardening forest ingestion** — not inventing routing from
a single-vault start. It:

1. freezes a **pure, fixture-testable classifier** and write-target contract;
2. wires `wiki-ingest` to that classifier and to a **locked multi-wiki write path** for non-IKP
   destinations;
3. **scaffolds the kit half in-repo as design only** (layout + promote **spec**), with full
   skill-set coalescing and machine-wide `~/.claude` install **explicitly deferred**.

It does **not** migrate the skill collection to user-based skills (separate plans).

This is a **tooling/meta plan**: `.claude/` skills/scripts/docs and design specs only — **no
Swift library sources, no `Package.swift`**.

### Architectural Notes

Decision Log **D1–D6** prose is the Architectural Notes stand-in for this plan (peer tooling
plans; no separate Architectural Notes section).

### Delivered vs. deferred

| | Federation plan end state (`0.3.21`) | This plan's end state |
|---|---|---|
| Forest topology | Brain + TypeTheory + Tooling + IKP; registry; migrate/sync/preflight (verified by federation rehearsal / preflight scripts) | Unchanged topology |
| `wiki-ingest` | Skill-body forest routing table when registry **cache** present; write target still local vault / agent judgment | **Pure classifier script** + locked **write path** to staging (non-IKP) / local vault (IKP); skill invokes classifier; fixtures green |
| Kit layout (`~/.claude` + overlay) | Deferred (§2a) | **In-repo design scaffold only** — no machine-wide install |
| `skill promote` | Not present | **Docs/spec only** — implement in a later plan |
| Skill-set coalescing (~51→~22) | Deferred | **Scaffold / mark deferred** — full coalesce later plan |
| User-based skill migration | "Never ~/.claude" standing law | **Unchanged** — later plans move the collection |

### Unchanged behaviors

- **No Swift / `Package.swift` / DocC / Vision API** changes.
- **Master-safe land** unchanged: bot never pushes `master`, never merges; land-time patch tag.
- **Project-local skills remain authoritative** for this land — no forced move to `~/.claude`.
- Federation scripts already shipped keep runtime contracts unless this plan explicitly extends
  them; re-verify via `wiki-forest-preflight.sh`, `push-wiki.sh --dry-run`, and cross-wiki lint
  dangling fixtures rather than re-narrating reserved-prefix rules here.
- Same-wiki `[[links]]` and reserved-prefix cross-wiki rules from the federation plan stay.

---

## Non-Goals

- Machine-wide **install** of a kit at `~/.claude` (design only; separate plan for install).
- Implementing **`skill promote`** end-to-end (spec only here).
- **Full** skill-set coalescing (~51→~22) — deferred; must be marked in the design spec and here.
- Migrating the skill collection to **user-based** skills (explicitly later plans).
- Further **forest fan-out** (new topic wikis beyond TypeTheory/Tooling).
- Making **Tooling** the kit repo's own wiki (design D8 convergence — still deferred).
- Live maintainer publish of staging trees (still runbook / E3).
- **Grounded / quality-gate ingest** from `docs/specs/2026-07-29-grounded-ingest-design.md`
  (quality admission + grounding) — out of scope so Phase 3 cannot absorb that design while
  editing `wiki-ingest`.
- Any Swift library work.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Forest routing mis-classifies a source into the wrong wiki | High | Phase 2 pure classifier + fixtures; ambiguous → ⚠ review; Phase 4 re-runs matrix |
| Scope creeps into kit install, full coalesce, or promote implementation | Med | Non-Goals + D1–D3; Phase 1 is docs/scaffold only; plan-review checks Non-Goals fence |
| Standing “never ~/.claude” law fights kit design docs | Med | Phase 1/5 wording: **prep/scaffold only**; CLAUDE/AGENTS stay project-local authoritative until a later install plan |
| Ingest changes break single-wiki workflows | Low | Missing **cache** → fallback with warning to single-wiki path (locked Phase 2) |

---

## Global Constraints

- **No Swift / `Package.swift` change.**
- **Operative phase gates (no-Swift plan)** — Swift gates from `phase-gate.md` are **N/A**. Use:
  - scripts: `shellcheck`, `shfmt -d` (`-i 4 -ci`), `script-review`, `bats` where harness added
  - skills: `skill-review`, `markdown-review` when prose changes
  - docs: `markdown-review`, `check-doc-links.sh` when links added
- **Brew bash-5** only; never `mapfile` in raw agent shell without re-entry.
- **Worktree / master-safe land** project law unchanged.
- **User-question UX** for any interview pause (`coding-standards` →
  `references/context/03-UserQuestionUX.md`).
- **Prefer approved executables** (`.claude/scripts/INDEX.md`) over ad-hoc one-liners.
- **Knowledge-preservation** for wiki: append/move, never silent delete of content.
- **Registry vocabulary (locked):**
  - **Canonical:** `.claude/wiki-forest/canonical/wiki-forest.json` (in-repo artifact; maintainer
    may copy to Brain code-repo root)
  - **Cache (runtime):** `.claude/wiki-forest/wiki-forest.json` — gitignored; installed by
    `wiki-forest-sync.sh --cache-only` (or full sync) from canonical/Brain
  - **Absent cache:** skill uses single-wiki fallback (warning); do **not** treat canonical-only
    presence as sufficient for the skill gate

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Federation baseline green (preflight, vault, canonical + ability to install cache) |
| 1 | Kit half design scaffold | Layout + promote **spec**; coalesce deferred; handoff inventory |
| 2 | Forest-ingest contracts | Pure classifier + write-path contract + fixtures |
| 3 | `wiki-ingest` wiring | Skill invokes classifier; writes per locked write path |
| 4 | Verify & rehearse | Classification tests + sample write dry-runs + lint cite |
| 5 | Exports, Docs, CHANGELOG | PROJECT/CLAUDE/skills/design status; CHANGELOG |
| 6 | Commit & Tag | Plan-final PR; patch version at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Harden forest ingest; kit half is design scaffold | Routing prose already in wiki-ingest; write path + fixtures missing | Full kit install · Ingest-only · Harden ingest + design scaffold | **Harden ingest + design scaffold** |
| D2 | Full skill-set coalescing deferred | §2a lists ~51→~22; large scope | Full this land · Scaffold/mark deferred | **Deferred** — mark design + plan |
| D3 | `skill promote` docs/spec only | Promote is third transform axis | Implement now · Spec only | **Spec only** |
| D4 | Release = `patch` | Tooling only | minor · patch | **patch** |
| D5 | Kit design before ingest contracts/implement | Ordering preference | Ingest first · Kit scaffold first | **Kit scaffold (Phase 1) then contracts → implement** |
| D6 | Pure classifier + staging write path | Fixtures need pure functions; multi-wiki write needs a target | Skill-body-only · Pure script + staging | **`wiki-forest-classify.sh` + write non-IKP to staging** |

### D1 — Harden forest ingest; kit is scaffold

Federation already taught agents _where_ content _should_ go. The gap is **deterministic
classification**, **testability**, and a **concrete write target** for non-IKP destinations so
ingest is not “classify then still only edit the local vault by hand.” Kit install/promote remain
program steps but must not block that product gap.

### D2 — Coalescing deferred

Full skill-set coalescing is a large, judgment-heavy rewrite of the skill graph. Phase 1 records
the deferred work in the federation design §2a and in this plan's Non-Goals so scope cannot
silently expand during implement.

### D3 — Promote is specification only

`skill-review` already detects general-enough skills. This plan documents the promote pipeline
without implementing the promote skill or auto-lifting the collection.

### D4 — Patch release

No library API; consistent with recent tooling patches and the plan-create default release kind.

### D5 — Design before contracts before code

Kit scaffold freezes vocabulary for a later install plan. Ingest contracts freeze classification
and write path before `wiki-ingest` body changes.

### D6 — Pure classifier + staging write path

**Classifier (locked path):**  
`.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh`

- Input: concern tags / free-text summary / optional namespace hint (documented in Phase 2).
- Output: one of `TypeTheory|Tooling|Brain|IKP|REVIEW` on stdout; exit 0 on success.
- Pure bash decision functions only — suitable for `route-verify` / `bats`.
- Skill-body **must invoke** `wiki-forest-classify.sh` (not re-implement the matrix in prose alone).

**Write path (locked):**

| Destination | Write target |
|---|---|
| `IKP` | Local vault `$ROOT/wiki` (project wiki) |
| `TypeTheory` / `Tooling` / `Brain` | Package staging `.claude/wiki-forest/staging/<Destination>/` (same layout as migrate); maintainer publish still via runbook |
| `REVIEW` | No write; report for human |

Classification matrix source of truth for **new-source** keywords: reuse the page-map header
section **“Routing rules applied”** (namespace/keyword → destination), not the 199-row migration
inventory, unless a keyword is only defined in a row (document any extras in Phase 2).

---

## Phase 0 — Housekeeping

### Goal

Confirm the federation baseline required for forest-ingest hardening.

### Interfaces

- **Consumes:** federation land artifacts (scripts, page-map, runbook, canonical registry).
- **Produces:** phase commit (or plan history note) recording max origin tag + confirmation that
  preflight/vault/canonical are present and cache can be installed via
  `wiki-forest-sync.sh --cache-only`.

### Prerequisites

Plan `2026-07-30-wiki-federation-split-design` landed (`0.3.21`).

### Steps

1. Worktree preflight:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" \
     --preflight --rebase
   ```

2. `git status` — working tree clean apart from this plan's files.
3. Run `wiki-forest-preflight.sh` (Brain / TypeTheory / Tooling present).
4. Confirm `$ROOT/wiki` exists (clone if missing per federation plan).
5. Confirm artifacts present: page-map, maintainer runbook, **canonical**
   `.claude/wiki-forest/canonical/wiki-forest.json`, forest scripts under
   `wiki-maintenance/scripts/`.
6. Install **cache** once: `wiki-forest-sync.sh --cache-only` (proves cache path works).
7. Record max origin tag in the Phase 0 commit message body (if tree clean, commit a one-line
   note under `docs/specs/` or the plan file's interview record only if needed — prefer commit
   message on any Phase 0 doc touch; if truly nothing to stage, record tag in Phase 0 checklist
   completion commit when Phase 1 starts, but still run steps 1–6).

### Checklist

- [x] Worktree preflight passed
- [x] Working tree clean (this plan's files only) after Phase 0 work
- [x] `wiki-forest-preflight.sh` exits 0
- [x] Wiki vault present
- [x] Canonical registry + federation scripts confirmed
- [x] Cache installable via `wiki-forest-sync.sh --cache-only`
- [x] Max origin tag recorded (commit message body of this phase or first content phase)

---

## Phase 1 — Kit half design scaffold

### Goal

Freeze the kit half as **in-repo design**: layout + promote pipeline **spec**; mark full
skill-set coalescing deferred; list exact handoff items for the future install/promote/coalesce
plan.

### Interfaces

- **Consumes:** design §2a; Phase 0 baseline (federation present).
- **Produces:**
  - **Locked path:** `docs/specs/2026-07-31-claude-kit-half-design.md`
  - Updated status in `docs/specs/2026-07-29-wiki-federation-split-design.md` §2a / §2c
  - Explicit **handoff inventory** section in the kit design doc (install, promote implement,
    full coalesce, user-based migration)

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Author `docs/specs/2026-07-31-claude-kit-half-design.md` from §2a: distribution layout,
   trade-offs, PROJECT.md config surface, promote steps (review → promote → kit review), pairing
   with Tooling wiki.
2. Explicit **Non-Goals** in that doc: no machine-wide install this land; no full coalesce; no
   promote implementation.
3. **Handoff inventory** (checklist item for OQ3): bullet list of exact deliverables left for the
   next kit plan(s).
4. Update federation design §2a/§2c status: design scaffold owned by this plan; remaining deferred
   items listed.
5. Do **not** change CLAUDE/AGENTS standing “project-local skills” rule beyond a pointer that a
   future install plan may revise it (prep language only).

### Checklist

- [x] Kit-half design doc at `docs/specs/2026-07-31-claude-kit-half-design.md`
- [x] Handoff inventory section present (install / promote / coalesce / user-based)
- [x] Full skill-set coalescing marked deferred in design + this plan Non-Goals
- [x] `skill promote` documented as future implement (not this land)
- [x] Federation design §2a/§2c status updated
- [x] `markdown-review` + `check-doc-links.sh` clean on changed docs

---

## Phase 2 — Forest-ingest contracts

### Goal

Specify pure classification + write path for new sources before wiring `wiki-ingest`.

### Interfaces

- **Consumes:** page-map **“Routing rules applied”** header; registry schema (canonical + cache
  paths); federation scripts.
- **Produces:**
  - Routing contract doc section (in kit design doc **or**
    `docs/specs/2026-07-31-forest-ingest-contracts.md` — default **dedicated contracts file** at
    that path)
  - **Locked script:** `.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh`
  - **Fixtures:** `route-verify` contracts and/or
    `.claude/skills/wiki-maintenance/tests/wiki-forest-classify.bats` covering
    TypeTheory / Tooling / Brain / IKP / REVIEW
  - Write-path table (D6) restated in the contracts doc

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Write the classification matrix from page-map routing rules + keyword examples (including
   ambiguous / REVIEW).
2. Implement `wiki-forest-classify.sh` as pure decision functions (no network, no wiki I/O).
3. Add `bats` and/or `route-verify` fixtures for the matrix.
4. Document required inputs: **cache** path for skill gate; optional page-map for human assist only.
5. Lock failure modes: **missing cache → single-wiki fallback with warning** (not hard fail).
6. Document write path (D6): non-IKP → staging; IKP → `$ROOT/wiki`; REVIEW → no write.

### Checklist

- [x] Contracts doc at `docs/specs/2026-07-31-forest-ingest-contracts.md`
- [x] `wiki-forest-classify.sh` exists and is pure
- [x] Fixtures cover TypeTheory / Tooling / Brain / IKP / REVIEW
- [x] Verified by — `bats` and/or `route-verify` on the classifier (not skill prose)
- [x] Fallback when **cache** missing locked
- [x] Write path locked for non-IKP vs IKP vs REVIEW
- [x] `markdown-review` + `check-doc-links.sh` on contracts doc
- [x] `shellcheck` clean; `shfmt -d` no diff; `script-review` on `wiki-forest-classify.sh`
- [x] `bats` green when harness added

---

## Phase 3 — `wiki-ingest` wiring

### Goal

Wire `wiki-ingest` to the pure classifier and locked write path (harden existing forest notes).

### Interfaces

- **Consumes:** Phase 2 classifier + contracts; registry **cache** (via sync); staging roots.
- **Produces:** updated `wiki-ingest` skill body that **invokes** `wiki-forest-classify.sh` and
  writes to the D6 write path; optional thin wrappers only if needed for shared I/O.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Update `wiki-ingest` to call `wiki-forest-classify.sh` when performing forest routing (do not
   re-encode the matrix only in prose).
2. On `REVIEW`: stop write; report for human.
3. On `IKP`: write to `$ROOT/wiki` as today.
4. On `TypeTheory` / `Tooling` / `Brain`: write under
   `.claude/wiki-forest/staging/<Destination>/` with provenance notes as needed.
5. Missing **cache**: single-wiki fallback with warning (Phase 2).
6. Keep L1/L2 MEMORY vs wiki routing unchanged.
7. Do **not** implement grounded-ingest quality gates.

### Checklist

- [x] Skill invokes `wiki-forest-classify.sh`
- [x] Write path matches D6 for each destination
- [x] REVIEW does not write
- [x] Missing-cache fallback behaves as locked
- [x] Verified by — Phase 2 fixtures still pass; add skill-path smoke if needed
- [x] `skill-review` + `markdown-review` on `wiki-ingest`
- [x] Any new I/O scripts: `shellcheck`, `shfmt -d`, `script-review`

---

## Phase 4 — Verify & rehearse

### Goal

Prove classification and write-path gates without live multi-wiki publish.

### Interfaces

- **Consumes:** Phase 2–3 artifacts.
- **Produces:** **Locked path**
  `docs/specs/2026-07-31-forest-ingest-rehearsal.md` listing commands and results.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Re-run classifier fixtures (expect green).
2. Sample classify+write dry-run for each destination (staging or vault) without maintainer push.
3. Cite federation evidence for cross-wiki lint fail-closed when cache present (e.g. re-run
   lint-scan dangling fixture / `push-wiki --dry-run` as appropriate — do not re-litigate
   reserved-prefix rules).
4. Record evidence in the rehearsal note.

### Checklist

- [x] Classification fixtures green
- [x] Sample write for each destination documented (or REVIEW no-write)
- [x] Verified by — commands in rehearsal note (preflight / classify bats / dry-run / lint as applicable)
- [x] Rehearsal note at `docs/specs/2026-07-31-forest-ingest-rehearsal.md`
- [x] `markdown-review` + `check-doc-links.sh` on the note

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Finalize docs and skill WHEN lines; no public Swift API work.

### Interfaces

- **Consumes:** Phases 1–4 artifacts.
- **Produces:** PROJECT.md pointers; optional CLAUDE map pointer; CHANGELOG; design statuses;
  `wiki-ingest` WHEN line if triggers changed.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md` for forest-ingest contracts, classifier script, kit design doc.
2. CLAUDE.md: map-only pointer if needed; do not expand into kit-install procedure.
3. CHANGELOG entries for phases 0–4.
4. Design spec statuses current.
5. `/context-review`; `check-agents-claude-sync.sh` if CLAUDE/AGENTS touched; `check-doc-links.sh`.

### Checklist

- [x] Public symbols / DocC / Vision — **N/A**
- [x] Evolution overall-progress table — **N/A** (tooling/meta plan)
- [x] New skills via skill-creator — **N/A** (extend `wiki-ingest` + maintenance scripts)
- [x] CLAUDE.md overview table / stale skill refs reviewed — updated or **N/A**
- [x] PROJECT.md updated
- [x] CHANGELOG complete for prior phases
- [x] Design statuses updated
- [x] `wiki-ingest` WHEN line accurate
- [x] `/context-review` clean; sync/link gates if applicable
- [x] `markdown-review` / `skill-review` as needed

---

## Phase 6 — Commit & Tag

### Goal

Land via master-safe path; version = land-time **patch** bump (not hard-coded).

### Interfaces

- **Consumes:** all phase commits; `> **Release:** patch`.
- **Produces:** plan-final PR; post-merge tag via `plan-tag-on-merge.sh`; INDEX fill post-merge.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Clean tree; run
   `plan-land-prep.sh --plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills --final-phase 6`.
2. Open plan-final PR (canonical title); `gh-pr-review`; **STOP** for maintainer merge.
3. After merge: `plan-tag-on-merge.sh` with prospective version from land-prep.

### Checklist

- [ ] Working tree clean; phases committed
- [ ] `plan-land-prep.sh` run; prospective version recorded (patch; not hard-coded)
- [ ] Plan-final PR; never push `master`; never self-merge
- [ ] `gh-pr-review` green; STOPPED for maintainer
- [ ] After merge: annotated tag only; INDEX fill post-merge

---

## Open Questions

- **OQ1 — Classifier home.** **Resolved (D6):**  
  `.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh` (pure; skill invokes it).
- **OQ2 — Kit design doc path.** **Resolved:**  
  `docs/specs/2026-07-31-claude-kit-half-design.md`.
- **OQ3 — Later install plan boundary.** **Resolved as Phase 1 checklist:** handoff inventory
  section required in the kit design doc.

---

## Interview record (plan-create)

Settled via User-question UX: forest ingest hardening (product); kit design-only; promote
docs-only; full coalesce deferred; no user-based skill migration; no Package.swift; patch;
medium phases; Phase 0 yes; kit scaffold before contracts/implement; top risk routing
mis-classification.

## Plan-review record

Findings from plan-review (structure/gates/code/interfaces) applied: honest product delta vs
existing wiki-ingest forest notes; pure classifier + staging write path; interface chain;
locked paths; gate wording; Non-Goals for grounded-ingest; Decision Log as Architectural Notes
stand-in; OQ1–OQ3 resolved.

---

## Implementation History

- `61347de` Plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills · Phase 0 — Housekeeping
- `31268cc` Plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills · Phase 1 — Kit half design scaffold
- `e2dff3b` Plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills · Phase 2 — Forest-ingest contracts
- `d5b7540` Plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills · Phase 3 — wiki-ingest wiring
- `46041e2` Plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills · Phase 4 — Verify & rehearse
- `5015dd2` Plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills · Phase 5 — Exports, Docs, CHANGELOG
