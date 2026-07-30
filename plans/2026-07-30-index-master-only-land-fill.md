# INDEX master-only land fill

> **Release:** patch
> **Landed:** 0.3.17

---

## Overview

`plans/INDEX.md` is a high-contention shared file: every plan registration and every plan-final
land mutates it on a **feature branch**, so parallel worktrees routinely produce merge conflicts.
When the git-bug store is whole, tooling also stamps a **“Generated projection — do not edit by
hand”** banner that is false under today’s **partial store** (≈33 `kind:plan` bugs vs 35
`plans/*.md` files), where land uses **additive** `set-row` on the branch. Agents freeze on the
banner or “fix” conflicts with unsafe regens.

This plan implements the **medium-term** ownership model: **feature branches never commit
`INDEX.md`**. Registration writes only the plan file (and plan-bug when applicable). INDEX is
filled or regenerated **once on the master-side land path after the squash merge** (or an explicit
post-merge index-fill step that does not require a feature-branch INDEX commit). Partial-store
safety from land-path hardening is preserved: post-merge fill stays **additive** under a partial
store; whole-file regen remains gated on store completeness.

This is a **tooling/meta plan** — only `.claude/` scripts, skills, bats, and plan-tracking
markdown. No Swift library sources, no `Package.swift`.

Bugs this plan addresses (filed for this work):

| Bug | Item |
|---|---|
| `cf0d897` | `plans/INDEX.md` high-contention merge hotspot across parallel plan lands |
| `40837a2` | `plan-land-prep` / `plan-create` commit `INDEX.md` on the feature branch (root mechanism) |
| `3c9625e` | INDEX “do not edit by hand” banner false under partial-store hybrid mode |
| `081caaf` | Completeness gate counts non-schedulable `plans/*.md` (design drafts inflate file side) |
| `f948e53` | No `plan-index` merge-union tool for residual INDEX conflict resolution |

Related closed history (context, not re-opened): `327a9c3` / `8b0f94a` (partial-store INDEX wipe —
completeness gate + `set-row` must remain safe).

### Delivered vs. deferred

| | Current state | This plan’s end state |
|---|---|---|
| Who commits INDEX | Feature branch (create + land-prep) | **Master land path only** (post-merge fill / post-merge regen when whole) |
| plan-create | `plan-index add` stages INDEX | Plan file (+ optional plan-bug); **no INDEX commit** |
| plan-land-prep | `set-row` on branch before PR | Stamps `Landed:` + plan file; **defers INDEX** to post-merge fill |
| plan-tag-on-merge | Tag + cutover | Also (or calls) **index-fill** for the landed plan (additive or regen) |
| Banner | “Do not edit” even when hybrid | **Mode-aware** (whole vs partial/hybrid) |
| Completeness denominator | All `plans/*.md` except INDEX | **Schedulable** date-slug plans only (align with cutover) |
| Conflict tooling | Manual | `merge-resolve` for residual/historical conflicts |
| How INDEX reaches `master` | Feature-branch commit in the plan PR | **Post-merge index-fill correction PR** (or same-bot step that never pushes `master` — D6) |

### Unchanged behaviors

- Partial store **never** whole-file-regens INDEX from an incomplete graph (`327a9c3` contract).
- `set-row` remains the additive single-row editor; only **when** it runs changes (post-merge).
- Tag-by-SHA land (`--commit MERGE_COMMIT`, #81) unchanged.
- Master-safe rules: bot never pushes `master`; maintainer merges; tag is a tag ref only.
- `plans/<slug>.md` still lives on the feature branch and lands in the PR squash.

---

## Non-Goals

- Does **not** remove `INDEX.md` from git entirely (deferred: generate-only / CI artifact model).
- Does **not** upgrade git-bug or rewrite the bleve deadlock workaround.
- Does **not** require the store to be whole before this plan lands (hybrid fill stays valid).
- Does **not** move historical design docs out of `plans/` unless required for the count fix
  (prefer denominator alignment over mass file moves).
- Does **not** change Swift / `Package.swift`.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Post-merge index-fill forgotten → INDEX missing new rows | Med | Wire fill into `plan-tag-on-merge` so “merged” always runs it; bats assert INDEX not staged on land-prep; skill prose + checklist |
| Fill cannot land on `master` (bot never pushes `master`) | High if unspecified | **D6:** fill commits on a short-lived `index-fill/<plan>-<ver>` branch and opens a **correction PR** (same pattern as version-drift correction); tag still succeeds if the PR open fails |
| Fill runs under partial store and drops rows | Low | Always `set-row` for the landed plan (D7); never whole-file regen inside fill; regression bats |
| Completeness denominator change drops legitimate plans from gate | Med | Same `DATE_SLUG_RE` / `is_schedulable_label` as cutover; bats for design basenames excluded and real slugs included |
| In-flight PRs still carry INDEX edits during transition | Med | Document one-release coexistence; merge-resolve for residual conflicts |
| Phase stalls mid-plan | Low | Each phase is independent script + bats; prior phases remain committed |

---

## Global Constraints

- Every script starts with `#!/opt/homebrew/bin/bash` (brew bash 5).
- No `mapfile`/`readarray` in raw Bash-tool commands.
- Guard every non-empty list before expanding into mutating commands.
- All new/changed scripts: `shfmt -d -i 4 -ci` + `shellcheck`; bats in `run-tests.sh`.
- git-bug store access under `with_store_lock` / `with_gitbug_lock` as today.
- No direct `master` push; plan lands as merge-ready PR.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree; confirm bug IDs; baseline 33/35 geometry documented |
| 1 | Completeness denominator | Schedulable-only file count (`081caaf`) so store can converge |
| 2 | Mode-aware INDEX banner + docs | Honest hybrid vs projection banners (`3c9625e`) |
| 3 | Stop branch INDEX writes | plan-create + plan-land-prep never stage INDEX (`40837a2`, `cf0d897`) |
| 4 | Post-merge index-fill | Fill + correction PR after squash (`40837a2`, D6/D7) |
| 5 | merge-resolve bridge | Union-resolve tool for residual conflicts (`f948e53`) |
| 6 | Exports, Docs, CHANGELOG | Skills/PROJECT.md, close bugs, CHANGELOG |
| 7 | Commit & Tag | Land patch (computed at land) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | INDEX mutations never on feature branches | Multi-branch INDEX conflicts | (a) keep branch set-row; (b) post-merge fill only; (c) untrack INDEX | **(b)** |
| D2 | Post-merge fill invoked from plan-tag-on-merge | “merged” already runs bot tag | (a) separate human step; (b) wire into plan-tag-on-merge | **(b)** |
| D3 | Completeness count = schedulable date-slugs | Design files block whole-store | (a) move files; (b) align denominator; (c) ignore | **(b)** |
| D4 | Mode-aware banner | “Do not edit” false under hybrid | (a) remove banner; (b) mode-aware text | **(b)** |
| D5 | Ship merge-resolve as bridge | Residual conflicts during cutover | (a) docs only; (b) scripted union | **(b)** |
| D6 | INDEX reaches master via correction PR, never `master` push | Bot cannot push `master` | (a) force master push; (b) correction PR; (c) leave INDEX dirty local-only | **(b)** |
| D7 | Always single-row `set-row` for land fill | Regen churn vs one row | (a) full regen when whole; (b) always set-row for landed plan | **(b)** |
| D8 | plan-create never touches INDEX | Pending row vs zero touch | (a) local-only pending row; (b) never touch until fill | **(b)** |

### D1 — INDEX mutations never on feature branches

Feature branches stop staging `plans/INDEX.md`. That removes the hot merge surface for
concurrent plan PRs. The plan file and code still land via the plan-final PR; INDEX is
updated only after the squash merge exists (D2/D6).

### D2 — Post-merge fill wired to plan-tag-on-merge

After the maintainer merges, `plan-tag-on-merge.sh` already runs with `PLAN_LABEL` and
version. That is the natural place to invoke index-fill. Tag success is independent of
fill success (warn + recovery command; never untag).

### D3 — Schedulable-only completeness denominator

`_count_plan_files` must match what cutover/migrate will import (`DATE_SLUG_RE` /
`is_schedulable_label`). Design drafts under `plans/` stop preventing `gitbug_is_source`.

### D4 — Mode-aware banner

Projection banner only when whole. Hybrid banner names store-vs-file counts and points to
`plan-index` / merge-resolve.

### D5 — merge-resolve bridge

A deterministic union-by-slug tool for conflicted INDEX files during transition and for
accidental dual edits.

### D6 — Correction PR transports INDEX to master

The bot must not push `master`. After `set-row` on a worktree checked out at (or rebased
onto) `origin/master`, index-fill commits only INDEX (and nothing else) on
`index-fill/<plan>-<version>`, pushes that branch, and opens a small **correction PR**
titled for INDEX fill — same master-safe pattern as land-prep drift correction. The
maintainer merges the correction PR (often trivial). If `gh pr create` fails, print the
branch name and recovery commands; the release tag already stands.

### D7 — Always `set-row` for the landed plan

Land fill always updates exactly one row via `set-row`. Full `plan-project index` regen
stays available for `repair`/`check` under a whole store only — not on the land hot path.

### D8 — plan-create never touches INDEX

No pending INDEX row at create time (not even a local uncommitted edit). Humans see the
plan file; INDEX gains the row at post-merge fill.

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean tree on latest master, record open bug IDs, and capture the live
store-vs-file completeness geometry.

### Prerequisites

Plan `2026-07-30-land-path-hardening` landed (`0.3.15`) and tag-by-SHA fix (#81) on master.

### Steps

1. `git status` clean; `git describe` reports an ancestor of `0.3.15` or later.
2. Confirm bugs open: `cf0d897`, `40837a2`, `3c9625e`, `081caaf`, `f948e53`.
3. Record store-vs-file counts (or last known partial geometry) in CHANGELOG notes.

### Checklist

- [x] Working tree clean; on assigned worktree branch
- [x] Five plan bugs confirmed open (or re-filed if store lost them)
- [x] Baseline completeness geometry noted
- [x] `shellcheck` / `shfmt` N/A if no scripts yet

---

## Phase 1 — Completeness denominator (`081caaf`)

### Goal

Make `gitbug_is_source` compare `kind:plan` count to the count of **schedulable** plan files
only (date-slug basenames), matching cutover/migrate.

### Interfaces

- **Consumes:** `_count_plan_files` / `gitbug_is_source` in `plan-index.sh`; `DATE_SLUG_RE` from
  `plan-labels.sh`.
- **Produces:** schedulable-only denominator; bats for design vs slug files.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Change `_count_plan_files` (or add `_count_schedulable_plan_files`) to count only basenames
   matching `DATE_SLUG_RE` (source `plan-labels.sh`).
2. Keep fail-safe non-numeric → never regen.
3. Bats: design/draft basename excluded; real slug included; partial vs whole fixtures updated.

### Checklist

- [x] Completeness denominator is schedulable-only
- [x] Design/non-slug `plans/*.md` no longer blocks whole-store
- [x] Verified by — `plan-index.bats` whole/partial cases
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 2 — Mode-aware banner + prose (`3c9625e`)

### Goal

INDEX and projector headers tell the truth: projection vs hybrid partial ledger.

### Interfaces

- **Consumes:** `plan-project.sh` index header; any file-path writers that leave INDEX without a note.
- **Produces:** mode-aware headers; skill/PROJECT.md notes.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. When writing INDEX as projection (whole store): keep “do not edit; regenerate from graph.”
2. When writing/editing under partial store: banner states hybrid mode + counts + “edit via
   plan-index only; resolve conflicts with merge-resolve / row union.”
3. Update `plan-archive` / land skill prose that currently implies always-generated.

### Checklist

- [x] Whole-store banner accurate
- [x] Hybrid/partial banner accurate and includes counts when known
- [x] Skills do not claim “never edit INDEX” without mode
- [x] Verified by — string assert in projector/index bats
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` / `markdown-review` as needed; findings fixed

---

## Phase 3 — Stop branch INDEX writes (`40837a2`, `cf0d897`)

### Goal

`plan-create` and `plan-land-prep` no longer stage or require INDEX mutations on the feature
branch.

### Interfaces

- **Consumes:** plan-create Step 5; `plan-land-prep.sh` Step 4 (`set-row`).
- **Produces:** create without INDEX; land-prep without INDEX; bats that INDEX is clean after
  land-prep / create.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. plan-create: remove `plan-index add` (D8). Document that INDEX is filled post-merge. Plan
   file still created; plan-bug create unchanged if already used.
2. plan-land-prep: remove INDEX `set-row` from the branch commit; still stamp `Landed:` on the
   plan file, history, squash as today. Do **not** require a pre-existing INDEX row.
3. Update bats: land-prep does not dirty INDEX; create does not require INDEX row for success.
4. Transition note: in-flight PRs that already touch INDEX are fine; new work does not.

### Checklist

- [x] plan-create does not stage INDEX
- [x] plan-land-prep does not stage INDEX
- [x] Verified by — land-prep / plan-create bats
- [x] Skills updated for new registration/land sequence
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 4 — Post-merge index-fill (`40837a2`)

### Goal

After squash-merge and tag, fill the landed plan’s INDEX row via `set-row` and ship it to
master through a **correction PR** (D6/D7) — never a `master` branch push.

### Interfaces

- **Consumes:** `plan-tag-on-merge.sh` after successful tag; `plan-index set-row`; `gh` for
  correction PR.
- **Produces:** `plan-index-fill-on-land.sh` (or equivalent); index-fill correction branch + PR;
  tag still succeeds if fill/PR warns.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Add `plan-index-fill-on-land.sh` taking `--plan <label> --version <X.Y.Z>` (tag URL derived
   from version + repo convention).
2. Ensure a row exists for the plan (insert pending row if missing — **only** in this post-merge
   script, never on feature branches), then `set-row` to complete+version+tag (D7). Never call
   whole-file `plan-project index` on this path.
3. If INDEX is dirty vs `origin/master`: commit **only** `plans/INDEX.md` on
   `index-fill/<plan>-<version>`, push the branch, open a correction PR. Do not push `master`.
4. Invoke from `plan-tag-on-merge` after tag push, independent of cutover (before or after
   cutover; cutover timeout must not skip fill).
5. On fill or PR failure: warn + print recovery commands; do not untag.
6. Bats: fill updates the correct row without wiping others; no `master` push refspec; correction
   branch naming; tag path still green when fill is stubbed to fail.

### Checklist

- [x] Post-merge fill runs from land path with PLAN_LABEL + version
- [x] Always `set-row` (D7); partial store: no wipe
- [x] INDEX reaches master only via correction PR (D6); no `master` push
- [x] Tag success independent of fill / cutover / PR failure
- [x] Verified by — plan-tag-on-merge / fill bats
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 5 — merge-resolve bridge (`f948e53`)

### Goal

Deterministic union-merge for conflicted `plans/INDEX.md` during transition and accidents.

### Interfaces

- **Consumes:** conflicted INDEX (or two sides as files).
- **Produces:** `plan-index.sh merge-resolve` (or dedicated script) + bats.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Implement union by plan link/slug; prefer complete+semver over pending for same slug.
2. Stable sort (existing index order rules).
3. Never call whole-file gitbug regen inside merge-resolve.
4. Document in plan-archive / conflict recovery notes.

### Checklist

- [x] merge-resolve unions rows without drop
- [x] Same-slug preference rules tested
- [x] No partial-store regen path
- [x] Verified by — bats with two-sided fixtures
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Skill/reference docs, CHANGELOG, close fixed bugs. Exports N/A (bash-only tooling/meta plan).

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. **Exports (all N/A — bash-only, recorded explicitly):** no public Swift symbols (no
   doc-comment requirement); no new skills requiring `skill-creator` (script updates only);
   CLAUDE.md reference-document overview table unchanged; no stale skill references to remove.
2. Update `PROJECT.md` master-safe land spine: INDEX fill post-merge + correction PR (D6);
   create/land-prep never stage INDEX.
3. Update `plan-create`, `land-branch`, `gh-pr-merge`, `plan-archive` skill prose (including
   “merged” → tag + index-fill + optional correction PR).
4. `/context-review` (or inline equivalent for tooling); Must-fix resolved.
5. CHANGELOG entries for all phases; Evolution series overall-progress table row.
6. Close bugs under store flock: `cf0d897`, `40837a2`, `3c9625e`, `081caaf`, `f948e53`.

### Checklist

- [x] Exports N/A recorded: no public Swift symbols; no new skills; CLAUDE.md reference table N/A
- [x] CLAUDE.md reference-document overview table: no change required (N/A)
- [x] No stale skill references to remove (N/A)
- [x] Skills/PROJECT.md reflect master-only INDEX + correction PR transport
- [x] `/context-review` run; Must-fix items resolved
- [x] CHANGELOG entries added for all phases; Evolution progress table updated
- [x] Five bugs closed with resolving comments
- [x] `markdown-review` skill run; lint clean

---

## Phase 7 — Commit & Tag

### Goal

Land as the next computed **patch** tag via master-safe spine; STOP at merge-ready PR.
(Dogfood: land-prep must not stage INDEX; post-merge path fills INDEX.)

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Clean tree; run `plan-land-prep` (prospective version from origin max + patch). Assert
   `plans/INDEX.md` is **not** in the land-prep commit.
2. Push; open plan-final PR; STOP for maintainer merge (no `master` push).
3. After merge: `plan-tag-on-merge` (tag-by-SHA + index-fill + correction PR if INDEX dirty).

### Checklist

- [x] Working tree clean
- [x] Land-prep squash / prospective version recorded; INDEX not in land-prep commit
- [ ] Merge-ready PR opened; STOP (no master push)
- [ ] Post-merge tag + index-fill (+ correction PR) verified when told “merged”

---

## Open Questions

- **OQ1** — Move `*-design*.md` out of `plans/` in a follow-up, or leave denominator-only fix
  forever? (This plan: denominator-only per D3; file moves deferred.)

Resolved by decision log: create never touches INDEX (D8); land fill always `set-row` (D7);
INDEX reaches master via correction PR (D6).

---

## Assumptions (conservative)

1. Medium-term means **D1 post-merge INDEX only**, not untracking INDEX.
2. Release kind **patch** (tooling only).
3. Post-merge fill is mandatory on the “merged” skill path; cutover remains best-effort.
4. In-flight PRs that already edit INDEX are out of band; merge-resolve covers residual pain.
5. Maintainer is willing to merge small INDEX correction PRs after plan-final merges (D6).

---

## Implementation History

- `d28b968` Plan 2026-07-30-index-master-only-land-fill · Phase 0 — Housekeeping
- `657e64e` Plan 2026-07-30-index-master-only-land-fill · Phase 1 — Completeness denominator
- `4ac5e31` Plan 2026-07-30-index-master-only-land-fill · Phase 2 — Mode-aware banner
- `7d72628` Plan 2026-07-30-index-master-only-land-fill · Phase 3 — Stop branch INDEX writes
- `39350f0` Plan 2026-07-30-index-master-only-land-fill · Phase 4 — Post-merge index-fill
- `61d6f72` Plan 2026-07-30-index-master-only-land-fill · Phase 5 — merge-resolve bridge
- `3f4ce56` Plan 2026-07-30-index-master-only-land-fill · Phase 6 — Exports, Docs, CHANGELOG
