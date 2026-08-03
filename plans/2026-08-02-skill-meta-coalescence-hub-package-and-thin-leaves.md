# Skill-meta coalescence: hub package and thin leaves

> **Release:** patch
> **Landed:** _assigned at land_
> **Depends on:** _none_ (design doc is guidance only; no prior plan hard-gate)

**Label / filename:** `2026-08-02-skill-meta-coalescence-hub-package-and-thin-leaves`  
**Design:** [`docs/specs/2026-08-02-skill-meta-coalescence-design.md`](../docs/specs/2026-08-02-skill-meta-coalescence-design.md)

---

## Overview

This is a tooling/meta plan: it implements **stage C0–C1** of skill-meta coalescence for the
`skill-*` family only (`skill-creator`, `skill-review`, `skill-graph`).

**Problem.** Skill meta-tooling is one domain with three verbs, but law (four dimensions, SDO,
enforceable criteria, graph categories) and scripts (signals, graph tools) are multi-homed
across packages. That invites drift and confuses ownership without improving discoverability.

**Solution (design C0–C1).** Introduce package **`skill-meta`** as the single owner of shared
law and scripts. Rewrite the three existing skills as **thin discoverable leaves** that point
into the hub (WHEN descriptions preserved). Update call sites, workflows, maps, and tests.
**Stage B** (single multi-command primary entry, retire leaves) is **explicitly deferred**.

No Swift library / `Package.swift` changes.

### Delivered vs. deferred

| | Before | End of this plan |
|---|---|---|
| Law ownership | Split across creator / review / graph | `skill-meta/references/*` single home |
| Scripts | Under skill-review / skill-graph | `skill-meta/scripts/*` |
| Entry points | Three full SKILL bodies | Three thin leaves + hub map |
| `/skill create\|review\|graph` as primary | N/A | **Deferred (Stage B)** |
| `plan-*` / `wiki-*` coalesce | N/A | Out of scope |

### Unchanged behaviors

- Deep `skill-review` dual-dispatch **workflow name** remains `skill-review`.
- Four **dimensions** stay judgment; **criteria** stay enforceable gates (vocabulary split).
- SDO rules (WHEN-only, third person, ≤500 chars) unchanged in substance.
- Progressive disclosure: graph script refresh must not require loading create essays.
- Master-safe land; no INDEX on feature branch.
- **No** `Sources/**` library API changes; **no** `Package.swift` dependency or target changes
  (regression contract for the Swift package).

---

## Non-Goals

- Stage B multi-command as default / leaf deletion (follow-on plan after dogfood).
- Coalescing `script-extract`, `workflow-promote`, `plan-*`, or `wiki-*`.
- Changing review rule thresholds (except path moves).
- User-global `~/.claude/skills` layout.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Broken paths in workflows/bats/refs | High | Phase 1 rewrites paths in moved **scripts and hub references/verbs**; Phase 3 rewrites dual-dispatch embeds + leaf `test-utils.bash` / fixture install paths; `check-rule-families-sync` + bats same PR |
| Leaf restates law (dual drift) | Med | Thin-leaf checklist: pointer only; `skill-review` on each leaf |
| Hub description steals create/review triggers | Med | Hub WHEN is map-only, not verb union (design §5) |
| Graph edge finder breaks | Low | Keep leaf directory names through C1 |
| Intermediate non-green after Phase 1 alone | Med | Acceptable if phases land as one squash; Phase 1 leaves still cite old paths until Phase 2 thins them — document as process, not a per-phase green bar |

---

## Global Constraints

- Brew bash-5 only; JS harness-only under `.claude/workflows/`.
- Feature branch never stages `plans/INDEX.md`.
- **Operative phase gates (tooling/meta plan)** — for each implementation phase, use the
  structured Swift phase-gate pattern even when Swift is absent:
  - Categories **1–2** (file diagnostics / BUILD): **N/A** unless Swift is introduced.
  - Categories **3–5** (format / lint / review): **N/A for Swift tools**; stand in with
    `shellcheck` + `shfmt -d -i 4 -ci`, `script-review` (changed scripts), `skill-review`
    and/or `markdown-review` (changed skills/docs) as applicable.
  - If any Swift is introduced in a phase, the full Swift gate applies (zero warnings).

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Scaffold `skill-meta` + move law/scripts | Package tree; git mv refs/scripts |
| 2 | Thin leaves | skill-creator / skill-review / skill-graph routers |
| 3 | Call sites & dual-dispatch paths | Workflows, tests, maps, graph edges |
| 4 | Dogfood | Fixture skill path; fast+deep review; focus graph CURRENT |
| 5 | Exports, Docs, CHANGELOG | AGENTS/CLAUDE/PROJECT pointers; CHANGELOG |
| 6 | Commit & Tag | Land-prep ready |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Hub name `skill-meta` | Avoid generic `skills` | `skill`, `skills`, `skill-meta` | **skill-meta** |
| D2 | C0–C1 only; B deferred | Shared-law pain first | Full B now / C only forever | **C then optional B** |
| D3 | Keep leaf directory names | Discoverability + edge finder | Rename now | **Keep names through C1** |
| D4 | Workflow name stable | Dual-dispatch contract | Rename workflow | **Keep `skill-review` workflow name** |
| D5 | Tests stay on leaves | Design §4 tests/ vs vague hub move | Move fixtures to hub / keep on leaves | **Keep under skill-review (etc.); Phase 3 retargets paths only** |
| D6 | Hub hand-scaffold | skill-creator circularity | Create hub via skill-creator | **Hand-scaffold; Exports skill-creator step N/A** |

### D1 — Package name `skill-meta`

Matches design open question default; avoids clashing with colloquial “skills” and host skill lists.

### D2 — Defer multi-command primary

Stage B needs a stable hub and dogfood. This plan delivers single-package law without SDO collapse.

### D3 — Leaf names preserved

`skill-creator`, `skill-review`, `skill-graph` directories remain so AGENTS maps, invokers, and
`find-edges.sh` keep working; only body thickness changes.

### D4 — Workflow name `skill-review`

Harness dual-dispatch keys on workflow `meta.name`. Paths inside workflows change; the name does not.

### D5 — Test ownership stays on leaves (C0)

`skill-review/tests/**` and `skill-graph` bats (if any) **remain under leaf packages** in this plan.
Hub does **not** own a `tests/**` tree. Phase 3 updates path strings inside existing leaf bats only.
(Design §4 “tests under skill-meta” is relaxed here to avoid a vague “as needed” move with no steps.)

### D6 — Hub bootstrap is hand-scaffolded

`skill-meta` cannot be created via `skill-creator` without circular dependency (hub will own
create law). Phase 1 hand-scaffolds the package; plan-template “skill-creator for new skills”
does not apply to this bootstrap exception.

---

## Phase 1 — Scaffold `skill-meta` + move law/scripts

### Goal

Create `.claude/skills/skill-meta/` and move shared references and scripts into it (prefer `git mv`).

### Interfaces

- **Consumes:**
  - `skill-creator/SKILL.md` (Quality dimensions section — **no** `references/dimensions.md` today)
  - `skill-creator/references/sdo.md`, `failure-type-matching.md`
  - `skill-review/references/criteria.md`, `fast-agent-brief.md`
  - `skill-review/scripts/{skill-signals,decision-signals,check-rule-families-sync}.sh`
  - `skill-graph/references/categories.md` (+ any graph refs the scripts need)
  - `skill-graph/scripts/{find-edges,graph-stale,generate-focus-graph}.sh`
  - `skill-creator|skill-review|skill-graph/SKILL.md` bodies (for verb extraction)
- **Produces:**
  - `skill-meta/SKILL.md` (hub map)
  - `skill-meta/references/dimensions.md` (**new** — extracted from creator SKILL.md)
  - `skill-meta/references/{sdo,failure-type-matching,criteria,fast-agent-brief,categories}.md`
    (moved **and** with **embedded path citations rewritten** — e.g. criteria “standard
    references” list, fast-agent-brief criteria path, verb bodies’ internal links)
  - `skill-meta/references/verbs/{create,review,graph}.md` (path-correct cites to hub law)
  - `skill-meta/scripts/*` (moved scripts with absolute + relative path rewrites)
  - **Not produced:** `skill-meta/tests/**` (D5 — tests stay on leaves)

### Prerequisites

Design doc reviewed and this plan ready. Note: after this phase alone, **leaf** SKILL bodies
and **dual-dispatch workflows** may still point at pre-move paths until Phases 2–3
(intermediate non-green OK if land is single squash). Hub **references and scripts** must be
internally path-correct at end of Phase 1.

### Steps

1. Create `skill-meta/SKILL.md` hub map (WHEN-only description: navigate skill-meta law /
   shared scripts — **not** a union of create/review/graph triggers). Hand-scaffold (D6).
2. **Create** `skill-meta/references/dimensions.md` by extracting the Quality dimensions
   section from `skill-creator/SKILL.md` (do **not** `git mv` a nonexistent
   `skill-creator/references/dimensions.md`).
3. `git mv` into hub:
   - `sdo.md`, `failure-type-matching.md` ← creator references
   - `criteria.md`, `fast-agent-brief.md` ← review references
   - `categories.md` ← graph references
   - `skill-signals.sh`, `decision-signals.sh`, `check-rule-families-sync.sh` ← review scripts
   - `find-edges.sh`, `graph-stale.sh`, `generate-focus-graph.sh` ← graph scripts
4. Extract process bodies into `references/verbs/{create,review,graph}.md` from the three
   leaf `SKILL.md` files (full procedure content).
5. Wire hub SKILL.md progressive-disclosure table → verbs + law refs.
6. **Rewrite path citations in moved hub law/verb markdown**, not only scripts — at minimum:
   - `criteria.md` standard-load paths (`skill-creator/…` → `skill-meta/…` where law moved)
   - `fast-agent-brief.md` criteria path (`skill-review/references/criteria.md` → hub)
   - any `skill-review/scripts/…` or `skill-creator/references/…` strings inside verbs
7. **Rewrite absolute `REPO`/path strings** inside moved scripts (e.g.
   `check-rule-families-sync` → hub `criteria.md`; graph scripts → hub `find-edges` /
   categories). Relative-only fixes are insufficient.
8. `shellcheck` + `shfmt -d -i 4 -ci` on moved scripts; **`script-review`** on them;
   **`skill-review` and/or `markdown-review`** on hub `SKILL.md` + new/moved law markdown
   (Global Constraints cats 3–5 for skills/docs).

### Checklist

- [ ] `skill-meta` package exists with hub SKILL.md (SDO-compliant description)
- [ ] `dimensions.md` created from creator SKILL.md (not a fake git-mv)
- [ ] Shared law files live only under `skill-meta/references/`
- [ ] Shared scripts live only under `skill-meta/scripts/`
- [ ] `references/verbs/{create,review,graph}.md` present
- [ ] Embedded path citations rewritten in moved hub **references** (criteria, brief, verbs)
- [ ] Absolute + relative paths in moved **scripts** rewritten
- [ ] No `skill-meta/tests/**` (D5)
- [ ] `shellcheck` + `shfmt -d -i 4 -ci` clean on moved/changed scripts
- [ ] `script-review` on moved scripts; findings fixed
- [ ] `skill-review` and/or `markdown-review` on hub SKILL + law/verb markdown; findings fixed
- [ ] Swift phase-gate categories 1–2 **N/A** (no Swift)
- [ ] Swift phase-gate categories 3–5 **N/A** (`shellcheck`/`shfmt`/`script-review`/`skill-review`/`markdown-review` stand in)
- [ ] If any Swift introduced: full Swift gate applies

---

## Phase 2 — Thin leaves

### Goal

Replace full bodies of `skill-creator`, `skill-review`, and `skill-graph` with thin routers.

### Interfaces

- **Consumes:** Phase 1 hub (`skill-meta` law + verbs + scripts)
- **Produces:** three thin `SKILL.md` files; no duplicated criteria/dimensions tables

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. **skill-creator** — keep WHEN description; body: load hub `dimensions`/`sdo` +
   `verbs/create.md`; point to skill-review for gates.
2. **skill-review** — keep WHEN description; body: fast agent path + deep dual-dispatch;
   criteria/signals paths → hub; post-step graph scripts → hub paths.
3. **skill-graph** — keep WHEN description; body: invoke hub scripts; categories from hub.
4. Run `/skill-review` on each thin leaf — Must Fix if law tables reappear.
5. Confirm each leaf `description:` still ≤500 chars, third person, WHEN-only.
6. `markdown-review` on changed leaf SKILL.md files if material.

### Checklist

- [ ] Three leaves are thin (pointer + verb steps only)
- [ ] No full criteria/dimensions restatement in leaves
- [ ] Leaf descriptions SDO-clean
- [ ] skill-review paths resolve to hub scripts
- [ ] `/skill-review` clean (or Must-fix fixed) on each thin leaf
- [ ] `markdown-review` on changed leaf skills (or N/A if review skill unavailable — note)
- [ ] Swift phase-gate categories 1–2 **N/A**
- [ ] Swift phase-gate categories 3–5 **N/A** (`skill-review` / `markdown-review` stand in)
- [ ] If any Swift introduced: full Swift gate applies

---

## Phase 3 — Call sites & dual-dispatch paths

### Goal

Every invoker uses hub paths; workflow dual-dispatch still works.

### Interfaces

- **Consumes:**
  - Phase 2 thin leaves + **hub scripts and hub references** (`skill-meta/scripts/*`,
    `skill-meta/references/*` — dual-dispatch and tests load these after rewrites)
  - `.claude/workflows/skill-review.js`, `.grok/workflows/skill-review.rhai` (embedded
    standard-load strings: criteria path, signals script path, skill-creator SDO paths)
  - Leaf test harness: `skill-review/tests/lib/test-utils.bash` (resolves
    `SKILL_SIGNALS`/`DECISION_SIGNALS` as `${_SKILL_REVIEW_DIR}/scripts/*` and **copies
    fixtures under** `.claude/skills/skill-review/scripts/` today — must retarget)
  - Leaf bats: `skill-review/tests/**` (stay under leaf — D5)
  - Callers that cite old paths: e.g. `script-extract`, `workflow-promote`, `workflow-create`,
    and any skill/body cross-links to criteria or signals
  - AGENTS.md / CLAUDE.md skill maps; `skill-graph/references/categories.md` (if still
    attributing dimensions/criteria ownership)
- **Produces:**
  - Path-correct dual-dispatch workflows (criteria, signals, dimensions/SDO standard-loads → hub)
  - Path-correct leaf `test-utils.bash` (source scripts from `skill-meta/scripts/`) and
    documented fixture-install layout (copy **from hub** into fixture tree, or fixture paths
    that mirror hub — not pre-move `skill-review/scripts/` sources)
  - Updated leaf bats; map rows; fixed straggler citations in live skills/workflows
  - Optional: `categories.md` util/orch row noting `skill-meta` owns shared law (graph default
    util still works without it)

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Update `.claude/workflows/skill-review.js` and `.grok/workflows/skill-review.rhai`:
   - signals script → `skill-meta/scripts/skill-signals.sh`
   - criteria → `skill-meta/references/criteria.md`
   - standard-load SDO/dimensions paths → `skill-meta/references/…` (and/or
     `dimensions.md`), not pre-move `skill-creator/references/*` only
   - workflow **name** remains `skill-review`
2. Run `skill-meta/scripts/check-rule-families-sync.sh` — must pass.
3. Retarget **`skill-review/tests/lib/test-utils.bash`** (and any skill-graph bats):
   - `SKILL_SIGNALS` / `DECISION_SIGNALS` resolve to **hub** script paths
   - fixture install copies from hub (document the layout in a one-line comment in
     test-utils) — string greps alone are insufficient if relative layout still points at
     leaf `scripts/`
4. Update remaining bats/fixtures under skill-review that hardcode old paths — do **not**
   relocate fixture **ownership** to hub (D5).
5. Update AGENTS.md / CLAUDE.md skill map: document hub + three leaves.
6. Grep for old script **and reference** paths (`skill-review/scripts/skill-signals`,
   `skill-review/references/criteria`, `skill-graph/scripts/generate-focus`,
   `skill-creator/references/sdo` where law moved, etc.) and fix stragglers in
   skills/workflows (historical plans/docs may remain).
7. Refresh skill-graph edges if needed (`find-edges` from hub); optionally add `skill-meta`
   to `categories.md` mapping.
8. `markdown-review` on changed maps/skills; `script-review` or workflow parity check on
   dual-dispatch + test-utils edits.

### Checklist

- [ ] Dual-dispatch skill-review workflow green path (name stable; embedded paths → hub)
- [ ] `check-rule-families-sync` passes
- [ ] `test-utils.bash` (and bats) retarget hub scripts + fixture install layout
- [ ] Leaf bats green (ownership still under leaves — D5)
- [ ] AGENTS/CLAUDE map updated
- [ ] No stale path greps in skills/workflows for moved law/scripts (allow historical plans/docs)
- [ ] `markdown-review` on map/skill edits
- [ ] Dual-dispatch / test-utils / script path edits reviewed (`script-review` or workflow-review)
- [ ] Swift phase-gate categories 1–2 **N/A**
- [ ] Swift phase-gate categories 3–5 **N/A** (markdown/script/workflow review stand in)
- [ ] If any Swift introduced: full Swift gate applies

---

## Phase 4 — Dogfood

### Goal

Prove utility and efficiency: create/review/graph still work via thin leaves + hub.

### Interfaces

- **Consumes:** Phases 1–3
- **Produces:** dogfood evidence in phase commit message (or short note); no permanent junk skills

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Invoke thin **skill-creator** path against an existing **fixture** under
   `skill-review/tests/fixtures/` (prefer fixture over inventing a throwaway skill).
2. Run **skill-review** fast mode on a real small skill (e.g. `git-push`) or fixture.
3. Run focus-graph script from hub; confirm `graph-stale.sh` → `CURRENT` for a leaf after refresh.
4. Optionally deep review once if harness allows (workflow dual-dispatch).
5. Record any path misses as Must Fix before Phase 5.

### Checklist

- [ ] Fast review completes via thin leaf
- [ ] Focus graph scripts work from hub paths
- [ ] No load of full create essay required for graph-only ops (manual confirmation OK)
- [ ] Swift phase-gate categories 1–2 **N/A**
- [ ] Swift phase-gate categories 3–5 **N/A** (smoke / skill-review stand in)
- [ ] If any Swift introduced: full Swift gate applies

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Document the hub in PROJECT inventory and CHANGELOG; verify maps; no product API surface.

### Interfaces

- **Consumes:** Phases 1–4 hub + thin leaves + Phase 3 map edits
- **Produces:** PROJECT.md skill-inventory rows for `skill-meta` + thin-leaf notes; CHANGELOG
  entry for this plan
- **Verify (not re-own):** AGENTS.md / CLAUDE.md map consistency (primary edits in Phase 3)
- **N/A product surfaces:** DocC / public Swift API / Vision.md / Evolution.md product migrations

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. PROJECT.md skill inventory: add `skill-meta`; note thin leaves for creator/review/graph.
2. CHANGELOG entry for the coalescence (tooling/meta).
3. Confirm design doc path still accurate (link from plan already present).
4. Run `/context-review` when CLAUDE.md/AGENTS.md/PROJECT.md changed; resolve all Must-fix.
5. `markdown-review` on changed docs/skills.
6. SDO spot-check on hub + leaf descriptions.
7. No `plans/INDEX.md` on branch.
8. Explicit N/A audit: no DocC/public API/Vision/Evolution product work required;
   **new skills via skill-creator N/A for hub bootstrap (D6)** — hub was hand-scaffolded.

### Checklist

- [ ] PROJECT inventory updated for hub + thin leaves
- [ ] AGENTS/CLAUDE map consistent with Phase 3 (verify)
- [ ] CHANGELOG updated
- [ ] Design doc linked from plan
- [ ] `/context-review` run if maps/docs changed; Must-fix resolved
- [ ] `markdown-review` on changed docs/skills
- [ ] DocC / public Swift / Vision / Evolution product work **N/A**
- [ ] Template “new skills via skill-creator” **N/A** for hub (D6)
- [ ] No INDEX staged
- [ ] Swift phase-gate categories 1–2 **N/A**
- [ ] Swift phase-gate categories 3–5 **N/A** (`markdown-review` / context-review stand in)
- [ ] If any Swift introduced: full Swift gate applies

---

## Phase 6 — Commit & Tag

### Goal

Land-ready branch; concrete version at land (`patch`).

### Interfaces

- **Consumes:** Phases 1–5 complete tree
- **Produces:** land-prep squash commit; PR via `gh-pr-create`; post-merge tag via `post-merge.sh`

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Clean tree; final commit if needed.
2. `plan-land-prep.sh --plan 2026-08-02-skill-meta-coalescence-hub-package-and-thin-leaves --final-phase 6`.
3. Push + PR with canonical land title; maintainer merges; `post-merge.sh --pr <n>`.

### Checklist

- [ ] Working tree clean after land-prep squash
- [ ] Prospective version stamped in `Landed:`
- [ ] No release tag on feature branch pre-merge
- [ ] PR opened; bot tags post-merge only

---

## Open Questions

1. Stage B timing — separate plan after dogfood (default: yes).  
2. Whether hub directory name stays `skill-meta` vs rename to `skill` at Stage B only.

---

## Design traceability

| Design section | Plan phase |
|---|---|
| §4 Package layout | Phase 1 |
| §5 Discovery thin leaves | Phase 2 |
| §8–9 Migration / call sites | Phase 3 |
| Success criteria dogfood | Phase 4 |
| Maps / CHANGELOG | Phase 5 |
| Land | Phase 6 |
| Stage B | Deferred non-goal |
