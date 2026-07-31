# Claude kit extraction for forest-aware wiki skills

> **Release:** patch
> **Landed:** _assigned at land_

---

## Overview

Follow-on to Plan `2026-07-30-wiki-federation-split-design` (landed **0.3.21**). That plan
shipped the **knowledge-flows / federation** half of design
`docs/specs/2026-07-29-wiki-federation-split-design.md` (Brain hub + TypeTheory + Tooling + IKP,
registry, migrate/sync, forest-aware lint). Design §2a **kit half** and §2c step 3 remain:
two-layer kit distribution, skill-set coalescing, and **`skill promote`**.

This plan's **shippable product** is **proper forest ingestion of new information** by extending
**`wiki-ingest` + registry contracts** so agents route sources to the correct forest wiki by
concern. In parallel it **scaffolds the kit half in-repo as design only**: layout and promote
**specs**, with full skill-set coalescing and machine-wide `~/.claude` install **explicitly
deferred**. It does **not** migrate the skill collection to user-based skills (separate plans).

This is a **tooling/meta plan**: `.claude/` skills/scripts/docs and design specs only — **no
Swift library sources, no `Package.swift`**.

### Delivered vs. deferred

| | Federation plan end state (`0.3.21`) | This plan's end state |
|---|---|---|
| Forest topology | Brain + TypeTheory + Tooling + IKP; registry schema; migrate/sync/preflight | Unchanged topology; **ingest routes new sources into that forest** |
| `wiki-ingest` | Single-vault / partial forest notes | **Concern-routing forest ingest** driven by registry + page-map rules |
| Kit layout (`~/.claude` + overlay) | Deferred (§2a) | **In-repo design scaffold only** — no machine-wide install |
| `skill promote` | Not present | **Docs/spec only** — implement in a later plan |
| Skill-set coalescing (~51→~22) | Deferred | **Scaffold / mark deferred** — full coalesce later plan |
| User-based skill migration | "Never ~/.claude" standing law | **Unchanged** — later plans move the collection |

### Unchanged behaviors

- **No Swift / `Package.swift` / DocC / Vision API** changes.
- **Master-safe land** unchanged: bot never pushes `master`, never merges; land-time patch tag.
- **Project-local skills remain authoritative** for this land — no forced move to `~/.claude`.
- Federation scripts already shipped (`wiki-forest-preflight`, `migrate`, `sync`, `wiki-slug`,
  `push-wiki --dry-run`) keep their contracts unless this plan explicitly extends them for ingest.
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
- Any Swift library work.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Forest routing mis-classifies a source into the wrong wiki | High | Phase 2 contracts + fixtures; Phase 3 routes via page-map / registry rules; ambiguous → ⚠ review; Phase 4 `bats`/route-verify for classification decisions |
| Scope creeps into kit install, full coalesce, or promote implementation | Med | Non-Goals + D1–D3; Phase 1 is docs/scaffold only; plan-review checks Non-Goals fence |
| Standing “never ~/.claude” law fights kit design docs | Med | Phase 1/5 wording: **prep/scaffold only**; CLAUDE/AGENTS stay project-local authoritative until a later install plan |
| Ingest changes break single-wiki workflows | Low | Unchanged same-wiki path; forest path only when registry cache present |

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

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Federation baseline green (preflight, vault, registry artifacts) |
| 1 | Kit half design scaffold | Layout + promote **spec**; full coalesce marked deferred in design + plan |
| 2 | Forest-ingest contracts | Routing rules, registry inputs, fixtures / route-verify cases |
| 3 | `wiki-ingest` implementation | Concern-routing forest ingest using contracts |
| 4 | Verify & rehearse | Classification tests + dry-run / lint gates |
| 5 | Exports, Docs, CHANGELOG | PROJECT/CLAUDE/skills/design status; CHANGELOG |
| 6 | Commit & Tag | Plan-final PR; patch version at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Ship forest ingest; kit half is design scaffold | User wants kit follow-on but not user-based move yet | Full kit install now · Ingest only · Ingest + design scaffold | **Ingest + design scaffold** |
| D2 | Full skill-set coalescing deferred | §2a lists ~51→~22; large scope | Full this land · Scaffold/mark deferred | **Deferred** — mark design + plan |
| D3 | `skill promote` docs/spec only | Promote is third transform axis | Implement now · Spec only | **Spec only** |
| D4 | Release = `patch` | Tooling only | minor · patch | **patch** |
| D5 | Kit design before ingest implement | Ordering preference | Ingest first · Kit scaffold first | **Kit scaffold (Phase 1) then contracts → implement** |

### D1 — Forest ingest ships; kit is scaffold

The product gap after federation is **ingestion into the right wiki**. Kit distribution and
promote are necessary program steps but must not block ingest or force a premature
`~/.claude` migration. This plan therefore **implements ingest** and **writes the kit half
design** so a later install/promote plan has a frozen interface.

### D2 — Coalescing deferred

Full skill-set coalescing is a large, judgment-heavy rewrite of the skill graph. Phase 1 records
the deferred work in the federation design §2a (status update) and in this plan's Non-Goals so
scope cannot silently expand during implement.

### D3 — Promote is specification only

`skill-review` already detects general-enough skills. This plan documents the promote pipeline
(review → promote → kit review, PROJECT.md vocabulary extraction) without implementing the
promote skill or auto-lifting the collection.

### D4 — Patch release

No library API; consistent with recent tooling patches and the plan-create default release kind.

### D5 — Design before implement for kit; contracts before ingest code

Kit scaffold first freezes vocabulary for promote/layout. Ingest contracts (Phase 2) freeze
classification before `wiki-ingest` body changes (Phase 3).

---

## Phase 0 — Housekeeping

### Goal

Confirm the federation baseline required for forest ingest work.

### Interfaces

- **Consumes:** none.
- **Produces:** verified preflight; confirmed vault/registry artifacts list for later phases.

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
5. Confirm artifacts present: page-map, maintainer runbook, canonical
   `.claude/wiki-forest/canonical/wiki-forest.json`, forest scripts under
   `wiki-maintenance/scripts/`.
6. Record max origin tag (context only — not a hard-coded land target).

### Checklist

- [ ] Worktree preflight passed
- [ ] Working tree clean (this plan's files only)
- [ ] `wiki-forest-preflight.sh` exits 0
- [ ] Wiki vault present
- [ ] Federation artifacts + scripts confirmed
- [ ] Max origin tag recorded in commit body

---

## Phase 1 — Kit half design scaffold

### Goal

Freeze the kit half as **in-repo design**: layout + promote pipeline **spec**; mark full
skill-set coalescing deferred in the federation design and this plan.

### Interfaces

- **Consumes:** design §2a; scout notes on CLAUDE “never ~/.claude”.
- **Produces:**
  - `docs/specs/2026-07-31-claude-kit-half-design.md` (or equivalent under `docs/specs/`) covering
    two-layer layout, PROJECT.md config interface, promote pipeline, and explicit non-install
    scope for this land
  - Updated status in `docs/specs/2026-07-29-wiki-federation-split-design.md` §2a / §2c (kit half
    **partially** advanced: design scaffold here; install/promote/coalesce still deferred)

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Author the kit-half design doc from §2a: distribution layout, trade-offs, PROJECT.md config
   surface, promote steps (review → promote → kit review), pairing with Tooling wiki.
2. Explicit **Non-Goals** in that doc: no machine-wide install this land; no full coalesce; no
   promote implementation.
3. Update federation design §2a header/status: design scaffold owned by this plan; remaining
   deferred items listed.
4. Do **not** change CLAUDE/AGENTS standing “project-local skills” rule beyond a pointer that a
   future install plan may revise it (prep language only).

### Checklist

- [ ] Kit-half design doc committed under `docs/specs/`
- [ ] Full skill-set coalescing marked deferred in design + this plan Non-Goals
- [ ] `skill promote` documented as future implement (not this land)
- [ ] Federation design §2a/§2c status updated
- [ ] `markdown-review` + `check-doc-links.sh` clean on changed docs

---

## Phase 2 — Forest-ingest contracts

### Goal

Specify how new sources are classified into forest destinations and what registry/page-map
inputs `wiki-ingest` consumes — before editing the skill body.

### Interfaces

- **Consumes:** page-map routing rules; registry schema; kit design doc (Phase 1) for vocabulary
  only if needed.
- **Produces:**
  - Ingest routing contract (in design doc or `wiki-ingest` reference): theory → TypeTheory,
    technique → Tooling, cross-cutting → Brain, project → IKP; ambiguous → ⚠ review
  - `route-verify` and/or `bats` fixtures for classification decisions (deterministic matrix)
  - List of registry cache / page-map fields required at ingest time

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Write the classification matrix and examples (including ambiguous / review cases).
2. Define required inputs: local registry cache path, page-map path (optional assist), vault root.
3. Add deterministic fixtures: input metadata or keywords → destination wiki.
4. Document failure modes: missing registry → single-wiki fallback (unchanged) vs hard fail —
   pick and lock (default: **fallback with warning** if cache absent, so single-wiki still works).

### Checklist

- [ ] Routing contract documented
- [ ] Fixtures cover TypeTheory / Tooling / Brain / IKP / ambiguous
- [ ] Verified by — `route-verify` or `bats` on the classification matrix
- [ ] Fallback when registry missing locked in the contract
- [ ] `markdown-review` / `shellcheck` / `shfmt` / `script-review` as applicable to new scripts

---

## Phase 3 — `wiki-ingest` implementation

### Goal

Implement concern-routing forest ingest in `wiki-ingest` using Phase 2 contracts.

### Interfaces

- **Consumes:** Phase 2 contracts + fixtures; existing forest scripts.
- **Produces:** updated `wiki-ingest` skill body (and any thin helper scripts under
  `wiki-maintenance` or `wiki-ingest/scripts` if needed — skill-body preferred unless mechanism
  must be shared).

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Update `wiki-ingest` to load registry cache when present and route by concern.
2. On ambiguity: flag review; do not guess.
3. Preserve single-wiki path when cache absent (Phase 2 fallback).
4. Use reserved-prefix links when writing cross-wiki references.
5. Keep L1/L2 MEMORY vs wiki routing unchanged.

### Checklist

- [ ] Forest routing implemented per contract
- [ ] Ambiguous sources flagged for review
- [ ] Missing-registry fallback behaves as locked
- [ ] Verified by — fixtures from Phase 2 still pass against the skill path (or a thin classifier
      script the skill invokes)
- [ ] `skill-review` + `markdown-review` on `wiki-ingest`
- [ ] Any new scripts: `shellcheck`, `shfmt -d`, `script-review`

---

## Phase 4 — Verify & rehearse

### Goal

Prove classification and ingest gates without live multi-wiki publish.

### Interfaces

- **Consumes:** Phase 3 skill + Phase 2 fixtures.
- **Produces:** short rehearsal note under `docs/specs/` (or section in kit design doc) listing
  commands run and results.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Re-run classification fixtures (expect green).
2. Dry-run a sample ingest path (or scripted classifier) for each destination wiki.
3. Confirm `wiki-lint` / cross-wiki dangling rules still hold when stubs present.
4. Record evidence in the rehearsal note.

### Checklist

- [ ] Classification fixtures green
- [ ] Sample routing for each destination documented
- [ ] Cross-wiki lint still fail-closed on dangling when cache present
- [ ] Rehearsal note committed
- [ ] `markdown-review` + `check-doc-links.sh` on the note

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Finalize docs and skill WHEN lines; no public Swift API work.

### Interfaces

- **Consumes:** Phases 1–4 artifacts.
- **Produces:** PROJECT.md / CLAUDE.md pointers as needed; CHANGELOG; design status; skill
  `description:` WHEN updates for `wiki-ingest` (and related if touched).

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md` for forest ingest + kit design doc pointers.
2. CLAUDE.md: map-only pointer if needed; do not expand into kit-install procedure.
3. CHANGELOG entries for phases 0–4.
4. Design spec statuses current.
5. `/context-review`; `check-agents-claude-sync.sh` if CLAUDE/AGENTS touched; `check-doc-links.sh`.

### Checklist

- [ ] Public symbols / DocC / Vision — **N/A**
- [ ] New skills via skill-creator — **N/A** unless a new skill was added (prefer extend wiki-ingest)
- [ ] PROJECT.md updated
- [ ] CHANGELOG complete for prior phases
- [ ] Design statuses updated
- [ ] `wiki-ingest` WHEN line accurate
- [ ] `/context-review` clean; sync/link gates if applicable
- [ ] `markdown-review` / `skill-review` as needed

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

1. Clean tree; run `plan-land-prep.sh --plan 2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills --final-phase 6`.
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

- **OQ1 — Classifier home.** Prefer pure skill-body vs thin `wiki-forest-classify.sh` shared by
  ingest/query. Default: skill-body first; extract script only if Phase 3 needs shared mechanism.
- **OQ2 — Kit design doc path.** Default `docs/specs/2026-07-31-claude-kit-half-design.md`; rename
  only if a broader kit program name is preferred at implement time.
- **OQ3 — Later install plan boundary.** Phase 1 design must list exact handoff items for the
  future install/promote/coalesce plan so this land cannot be accused of incomplete kit delivery.

---

## Interview record (plan-create)

Settled via User-question UX (options + Recommended + Other): forest ingest via extended
`wiki-ingest`; kit layout design-only; promote docs-only; full coalesce deferred; no user-based
skill migration; no Package.swift; patch; medium phases; Phase 0 yes; kit scaffold before ingest
implement; top risk routing mis-classification.
