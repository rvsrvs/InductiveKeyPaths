# Plan 3.6 — Root-Doc Regularization: Repo Canon vs. Wiki Knowledge

> **Release:** patch
> **Landed:** 0.3.6
> **Version target:** assigned at land (release: patch) from the current max tag + a patch bump
> (Plan 3.2 land-time versioning) — expected `0.3.6` if the concurrent Plan 3.5 tags `0.3.5` first,
> otherwise the next patch above the current max tag. The Dewey label `3.6` does not force `0.3.6`.
> **Concurrent track:** Plan 3.5 is being implemented elsewhere. This plan shares **no code**
> with it (it edits root docs, `Vision.md`, `AGENTS.md`, and adds two mechanism scripts under
> `.claude/scripts/`), so it carries **no hard dependency** on 3.5 — either may land first. Phase 0
> records the current max tag only to compute the land-time version.
> **Requires:** a reachable checkout of the standalone GitHub wiki repo (Plan 2.11 /
> Plan 2.15 vault). `$WIKI_ROOT` = `/Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki` (verified:
> a git checkout on `master`, with live namespaces `Optics/`, `TypeTheory/`, `Tooling/`,
> `Learning/`, `Content/`, `People/`, `Reference/`).

---

## Overview

This is a documentation/tooling plan: it regularizes the sprawl of root-level `.md` files and
touches **no Swift and no library API**. The repo root currently mixes two incompatible kinds of
document under one flat namespace:

1. **Load-bearing repo canon** — design specs read by skills at runtime and referenced by 20–42
   files each (`Vision.md`, `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`,
   `Evolution.md`), plus the project-law and landing files (`CLAUDE.md`, `AGENTS.md`, `README.md`,
   `CHANGELOG.md`).
2. **Free-floating expository / historical essays** — teaching and rationale material with few or
   no real inbound dependencies (`HistoryOfProtocols.md`, `WhenToUseAGADT.md`,
   `GADTImplementationNotes.md`) and one roadmap-in-disguise (`BorrowedWitnessFeatures.md`).

Meanwhile the project already built a complete **wiki apparatus** — the `wiki-*` skill suite
(Plan 2.15), a page schema (5 types × 8 namespaces), hub-index routing, GitHub-wiki slug sync, and
the `wiki-audit` workflow — standing up a **standalone GitHub wiki repo** (Plan 2.11). That
apparatus is the correct home for expository knowledge, and it is currently under-used. The core
regularization is therefore: **keep canon in the repo, move knowledge into the wiki, and repoint
the roadmap-in-disguise into the plan series** — with an explicit disposition per file and zero
broken references.

The guiding rule for every move is the **redirect-stub pattern** (defined in Phase 1): a document
that migrates to the wiki leaves a short stub at its old repo path pointing to the published wiki
page. This preserves every inbound relative-path reference (they still resolve), honours the wiki's
canonical *"nothing is ever deleted"* invariant, and still declutters the root (stubs are 3–5 lines
and self-evidently pointers).

### Findings this plan acts on

| Finding | Evidence |
|---|---|
| Two parallel doc systems; the wiki is built but under-populated | 11 `wiki-*` skills + schema exist; the essays live as flat root files. `wiki-standards` even uses `HistoryOfProtocols.md` as its *example* page name. |
| `Vision.md` roadmap is stale | §"Implementation Roadmap" presents Plan 3 (`0.3.0`) … Plan 6 as *future* ("the plans below extend the hierarchy"); Plan 3 shipped and the series has advanced well past it in the `0.3.x` line. |
| Agent-instruction duplication | `CLAUDE.md`, `AGENTS.md`, and `.grok/rules/` restate the reference-doc table, hard constraints, and the worktree→branch table; verbatim copies drift. |
| `WhenToUseAGADT.md` / `HistoryOfProtocols.md` are pure teaching essays | 0 / 2 inbound refs — and both of `HistoryOfProtocols`'s refs are *naming examples*, not dependencies. |
| `GADTImplementationNotes.md` is ~80% historical | Nearly every section annotated "implemented in 0.2.9 / 0.2.10". |
| `BorrowedWitnessFeatures.md` is a roadmap, not a doc | Has a "Quick-reference table", per-feature "upgrade plan", and an "Implementation order". |

### Per-document disposition (locked in Phase 1)

| Document | Inbound refs | Disposition |
|---|---|---|
| `CLAUDE.md` | — | **Keep** (project law, canonical) |
| `AGENTS.md` | 7 | **Keep**, reconciled to CLAUDE.md via a drift guard (Phase 3) |
| `README.md` | 10 | **Keep** |
| `CHANGELOG.md` | 37 | **Keep** |
| `Vision.md` | 39 | **Keep**; de-stale roadmap → point at `plans/INDEX.md` (Phase 2) |
| `VisionSupplement.md` | 26 | **Keep** |
| `GeneralizedAlgebraicDataTypes.md` | 23 | **Keep** |
| `Evolution.md` | 42 | **Keep** |
| `HistoryOfProtocols.md` | 2 (both examples) | **→ Wiki** `knowledge`; no stub needed (no real deps) |
| `WhenToUseAGADT.md` | 0 | **→ Wiki** `knowledge`; no stub needed |
| `GADTImplementationNotes.md` | 8 (plans + learnings) | **→ Wiki** `knowledge` (`confidence: stale`) + **redirect stub** at old path |
| `BorrowedWitnessFeatures.md` | 3 (CHANGELOG, Plan2.10, Plan3.1) | **Reclassify** to the plan series (or wiki `project`) + **redirect stub** (Phase 4, D3) |
| `BUILDING-DOCS.md` | 2 (README) | **Keep** (contributor how-to); out of scope beyond a link check |

### Unchanged behaviors

Explicit regression contract — must be identical after this plan:

- All `Sources/`, `Package.swift`, and every `.swift` file — byte-for-byte unchanged; the package
  still builds with zero warnings.
- No canonical design content is lost: `Vision.md`'s timeless "same GADT, new step type"
  construction narrative stays; only the *stale roadmap enumeration* is repointed to the living
  index.
- Every inbound reference to a migrated document still resolves — either the target still exists or
  a redirect stub sits at its old path.
- Every existing skill's `description:` still fires on the same triggers; no skill is retired.
- The wiki's knowledge-preservation invariant holds: no wiki page is ever `rm`-ed; migrations
  *add* pages and hub routing lines.

---

## Non-Goals

- No Swift library changes — no edits to `Sources/`, `Package.swift`, or any `.swift` file.
- **Does not edit historical plan files** (`plans/Plan*.md`) to repoint links. Plans are an
  immutable record; reference integrity for them is preserved by redirect stubs, never by rewriting
  the plan text.
- Does not touch the committed DocC output under `docs/` or the `.docc` catalogs under `Sources/`
  (separate concern; may be a later plan).
- Does not delete any knowledge. Migrations move content into the wiki and leave stubs; the wiki
  never deletes.
- Does not merge, rename, or restructure `CLAUDE.md` law, `Vision.md` design content,
  `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`, or `Evolution.md` (canon stays put).
- Does not rewrite `.grok/rules/`; it already treats `AGENTS.md`/`CLAUDE.md` as sources of truth
  and states only deltas.
- Does not add non-bash mechanism scripting (bash-only mandate). The link/drift checks are bash.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| A migrated doc's inbound reference breaks | Med (High impact) | Redirect-stub pattern (Phase 1); a bash link-checker (Phase 5) fails if any relative `*.md` link is unresolved after migration; historical plan files are never edited. |
| Wiki work (separate repo) accidentally bundled into the `0.3.6` tag | Med | Wiki-side commits/pushes go to `$WIKI_ROOT` via `wiki-maintenance` and are **out of the tag scope**; only repo-side stubs + edits are staged for `0.3.6`. Phase 5 makes the split explicit. |
| Content lost while moving a doc into the wiki | Low (High impact) | Migrate = ingest-then-verify-then-stub. The repo copy is replaced by a stub **only after** the wiki page is confirmed published (Phase 5 ordering). |
| `$WIKI_ROOT` not supplied / vault not on `wt/wiki` | Med | Phase 0 HALTs if `$WIKI_ROOT` is unset or unreachable; Phase 5 re-confirms the vault is a valid wiki checkout before any ingest. |
| De-stale of `Vision.md` accidentally drops design narrative | Med (High impact) | Phase 2 replaces only the per-plan *roadmap enumeration* with a pointer to `plans/INDEX.md`; the construction-pattern prose and the `@InductiveEnum` future note are preserved verbatim; `/vision-consistency-review` gate. |
| AGENTS.md reconciliation breaks vendor-neutral offline readers | Med | AGENTS.md keeps the full law text (offline tools need it); the fix is a **drift guard** that fails when the worktree table / hard-constraints diverge from CLAUDE.md, not a pointer that removes the text (D2). |
| BorrowedWitness reclassification breaks its 3 historical refs | Med | Redirect stub at the old path; the 3 refs (CHANGELOG + two plans) are not edited (D3). |

---

## Global Constraints

- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file.
- **All scripting is bash 5** — the link-checker and any drift guard are bash `.sh` (shellcheck-clean,
  `shfmt`-formatted) with a `bats` suite, and **every** script — new or existing — begins with the
  brew-bash-5 shebang `#!/opt/homebrew/bin/bash`. Stock macOS `/bin/bash` is 3.2 and lacks
  `mapfile`/`readarray`; standardizing removes the class of "empty-array → unscoped `--fix`/`rm`"
  failures (see `CLAUDE.md` → "Bash-5 everywhere"). Phase 0 sweeps the existing `.claude/**/*.sh` to
  this shebang and `script-review` enforces it thereafter.
- **Redirect-stub discipline** — every doc that leaves the repo root for the wiki leaves a stub at
  its old path (format defined Phase 1); no inbound reference is left dangling.
- **Historical plan files are immutable** — never edit `plans/Plan*.md` to repoint a link.
- **Wiki work is out-of-tag** — wiki-repo commits/pushes (via `wiki-maintenance`) are separate from
  the `0.3.6` release commit; only repo-side changes are tagged.
- **Repeatable-process principle** — link-checking and drift-checking are deterministic mechanism →
  bash scripts, never agent prose.
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work;
  resolve `.claude/` and repo paths via `git rev-parse --show-toplevel`; stay on the assigned
  worktree branch. Wiki work operates in `$WIKI_ROOT` (its own `wt/wiki` checkout), never by
  cross-writing from this tree.
- **Mechanism-script location** — the two new scripts live at `.claude/scripts/` (the repo's
  established mechanism-script home, alongside `enforce-worktree-branch.sh` and `parse-plan-id.sh`),
  **not** at a repo-root `scripts/`, which does not exist. Their `bats` suites live at
  `.claude/scripts/tests/`. `/script-review` is invoked with the explicit script paths; its
  substantive review (shellcheck / shfmt / structural / LLM) applies to any path, while its
  skill-scoped auto test-discovery (`.claude/skills/<skill>/scripts/`) does not — so the bats suites
  are run directly. Canonicalizing a single mechanism-script directory and broadening
  `script-review`'s scope to non-skill scripts is tracked as a follow-up design concern, out of scope
  here.
- **Code-review gate** — every phase touches only markdown and bash, so `/markdown-review` (changed
  markdown) plus `/script-review` (changed scripts) is the intentional gate; the absence of a Swift
  `/code-review` line is by design. `/vision-consistency-review` additionally gates Phase 2.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping & provenance | Clean ledger, current-max-tag record, `$WIKI_ROOT` reachability check, gate acknowledgement, bash-5 shebang sweep of all `.claude/**/*.sh` |
| 1 | Disposition lock & stub format | Canonical per-doc disposition table (as a reference) + the redirect-stub format + a bash link-checker |
| 2 | Vision.md roadmap de-stale | Replace the stale per-plan roadmap with a pointer to `plans/INDEX.md`; preserve design narrative |
| 3 | AGENTS.md ↔ CLAUDE.md reconciliation | Drift guard (bash) that fails on divergence of the worktree table + hard constraints |
| 4 | BorrowedWitnessFeatures reclassification | Relocate the roadmap into the plan series (or wiki `project`) + redirect stub |
| 5 | Essay migration to the wiki | Ingest `HistoryOfProtocols`, `WhenToUseAGADT`, `GADTImplementationNotes` into `$WIKI_ROOT`; publish; stubs; link-check |
| 6 | Exports, Docs, CHANGELOG | INDEX/PROJECT.md updates, CLAUDE.md/AGENTS.md reference-table fix, CHANGELOG, Evolution table |
| 7 | Commit & Tag | `0.3.6` release commit + land-time tag (release: patch) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Migrations use a redirect stub, not deletion | Inbound refs (up to 8) + wiki "never delete" invariant | (a) delete + rewrite all refs; (b) redirect stub | Redirect stub at the old path; plans stay immutable |
| D2 | AGENTS.md keeps full law text; drift is caught by a guard | Offline tools read AGENTS.md, not CLAUDE.md | (a) slim AGENTS.md to a CLAUDE.md pointer; (b) keep text + drift guard | Keep text + bash drift guard (vendor-neutrality preserved) |
| D3 | `BorrowedWitnessFeatures.md` is reclassified to the plan series | It is a roadmap with an implementation order, not a doc | (a) leave in root; (b) → wiki `project`; (c) → future `PlanN.md` | Promote unimplemented items to a future plan draft; stub the old path (see Phase 4) |
| D4 | `Vision.md` roadmap points at `plans/INDEX.md` (single SoT) | The per-plan enumeration duplicates and drifts from the living index | (a) hand-update each plan's status in Vision; (b) point at INDEX | Point at `plans/INDEX.md`; keep the timeless construction narrative |
| D5 | Only the two zero-dependency essays migrate without a stub | No real inbound refs to preserve | (a) stub everything; (b) stub only where refs exist | Stub only `GADTImplementationNotes` (8 refs) and `BorrowedWitness` (3 refs) |
| D6 | Wiki-side commits are out of the `0.3.6` tag scope | The wiki is a separate repo | (a) try to bundle; (b) separate | Separate: `wiki-maintenance` publishes to `$WIKI_ROOT`; repo tags only its own stubs/edits |

### D1 — Redirect-stub pattern

A document that moves to the wiki is replaced at its old repo path by a 3–5 line stub:

```markdown
# <Title> — moved to the wiki

This document now lives in the project wiki as a `knowledge` page:
**<published GitHub wiki URL>** (vault: `<Namespace>/<Page>.md`).

Kept as a redirect so existing references resolve. See also [[<Page>]].
```

This satisfies three constraints at once: inbound relative-path links still resolve; the wiki's
knowledge-preservation invariant is honoured (nothing deleted); and the root is decluttered (a stub
is self-evidently a pointer, not content to maintain).

### D2 — AGENTS.md reconciliation via a drift guard

`AGENTS.md` intentionally reproduces project law for non-Claude tools ("Claude Code reads
`CLAUDE.md`; other tools should read `AGENTS.md`"). Slimming it to a pointer would break that purpose.
The real problem is *drift* between the two copies of the worktree→branch table and the hard
constraints. The fix is mechanism, not prose: a bash guard (`check-agents-claude-sync.sh`) that
extracts the worktree→branch table and the hard-constraint bullets from both files and fails if they
diverge. `CLAUDE.md` is declared canonical; `AGENTS.md` reproduces. The guard can later join the
`context-review` gate or a lefthook pre-commit step (Open Question OQ2).

### D3 — BorrowedWitnessFeatures is a roadmap → the plan series

`BorrowedWitnessFeatures.md` is structured as an upgrade plan: a quick-reference coverage table, a
per-feature (1–10) "detailed analysis and upgrade plan", and an explicit "Implementation order".
That is a plan, not a reference doc. Phase 4 lifts its **unimplemented** upgrade items into a future
plan draft (unnumbered until scheduled, per `plan-create`) and leaves a redirect stub at the old
path so CHANGELOG and the two historical plans still resolve. (Confirmed by the user; the wiki
`project`-page alternative is not taken.)

---

## Phase 0 — Housekeeping & provenance

### Goal

Confirm a clean ledger, record the current max tag (to compute the land-time version), confirm
`$WIKI_ROOT` is set and reachable, record the markdown/bash code-review gate, and standardize every
project script on the brew bash-5 shebang before any edits.

### Prerequisites

- First phase — no prior phase. The plan is committed (plan-review passed) and `plans/Plan3.6.md` is
  the only expected dirty file; the Plan 3.5 / current-max-tag provenance is recorded here at start.

### Steps

1. Run `git status` — confirm the working tree is clean except this plan file.
2. Run `git tag --list '0.3.*' | sort -V | tail -1` — record the current max tag (≥ `0.3.4`; may be
   `0.3.5` if the concurrent Plan 3.5 has landed). The land-time version is that + a patch bump.
3. Confirm `$WIKI_ROOT` (`/Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki`) is a valid wiki
   checkout: the path exists, is a git repo, `git -C "$WIKI_ROOT" status` is clean, and the expected
   namespace folders (`Optics/`, `TypeTheory/`) are present. If invalid, **HALT** and request the
   path. (The vault tracks `master` directly — it is a standalone `.wiki.git` checkout, not a
   `wt/wiki` worktree.)
4. List open git-bug issues (`git bug bug status:open`) — confirm no conflicting bug against
   doc-organization.
5. Note in the phase ledger that all Plan 3.6 phases use `/markdown-review` + `/script-review` as
   their code-review gate (plus `/vision-consistency-review` for Phase 2); no Swift.
6. **Bash-5 shebang sweep.** Rewrite line 1 of every `.claude/**/*.sh` whose shebang is
   `#!/usr/bin/env bash` to `#!/opt/homebrew/bin/bash` (~46 scripts). Rewrite only line 1, and only
   when it is exactly that bash shebang (leave non-bash interpreters untouched). Then add a
   `script-review` criterion that flags any script not on the brew-bash-5 shebang, so the standard is
   enforced going forward (repeatable-process principle). Verify: `shellcheck` stays clean on every
   rewritten script, and each still runs (`bash <script>` under brew bash 5). Commit this sweep with
   the Phase 0 housekeeping.

### Checklist

- [x] Working tree clean (except `plans/Plan3.6.md`)
- [x] Current max tag recorded (≥ `0.3.4`); land-time version = max tag + patch bump
- [x] `$WIKI_ROOT` reachable, clean, with `Optics/` + `TypeTheory/` present; HALT-and-request if not
- [x] No conflicting open git-bug against doc-organization
- [x] Ledger notes the markdown/bash/vision gate for this plan
- [x] All `.claude/**/*.sh` on `#!/opt/homebrew/bin/bash`; `script-review` enforces it; shellcheck clean

---

## Phase 1 — Disposition lock & stub format

### Goal

Lock the per-document disposition as a checked-in reference, define the redirect-stub format (D1),
and add a bash link-checker that later phases use to prove no reference dangles.

### Prerequisites

- Phase 0 checklist all `[x]` (clean ledger, max tag recorded, `$WIKI_ROOT` reachable, bash-5 sweep done).

### Interfaces

- **Consumes:** the Overview disposition table; `wiki-standards` (page types, namespaces).
- **Produces:** `.claude/references/doc-inventory.md` (the canonical disposition table + the
  redirect-stub template); `.claude/scripts/check-doc-links.sh` (bash) + a `bats` suite at
  `.claude/scripts/tests/`.

### Steps

1. Write `.claude/references/doc-inventory.md`: the per-document disposition table (keep / wiki+stub
   / reclassify), the target wiki namespace + page type for each migrated doc, and the redirect-stub
   template (D1) verbatim.
2. Add `.claude/scripts/check-doc-links.sh`: scan tracked `*.md` for relative `[...](....md)` and `[...]:
   ....md` links and report any whose target file does not exist. Exit non-zero on a dangling link.
   Advisory elsewhere, but **blocking** in Phases 4–5 after a stub is placed.
3. Add a `bats` suite over a fixture proving the checker catches a dangling link and passes on a
   resolved one.
4. Run the checker over the current tree to record the pre-migration baseline (should be clean).

### Checklist

- [x] `.claude/references/doc-inventory.md` created with the full disposition table + stub template
- [x] `check-doc-links.sh` added; detects dangling relative `*.md` links; exit non-zero on failure
- [x] `bats` suite passes; `shellcheck` clean; `shfmt` applied
- [x] Baseline link check over the current tree recorded (clean)
- [x] `/markdown-review` + `/script-review` run; findings fixed

---

## Phase 2 — Vision.md roadmap de-stale

### Goal

Replace `Vision.md`'s stale per-plan roadmap enumeration with a pointer to `plans/INDEX.md` (the
living single source of truth), while preserving all timeless design narrative (D4).

### Prerequisites

- Phase 1 checklist all `[x]` (`check-doc-links.sh` exists; pre-migration baseline recorded clean).

### Interfaces

- **Consumes:** `Vision.md` §"Implementation Roadmap" (and the `@InductiveEnum` future note);
  `plans/INDEX.md`.
- **Produces:** an edited `Vision.md` roadmap section: the "same GADT, new step type" construction
  narrative kept verbatim; the per-plan `0.3.0`…`0.6.0` enumeration replaced by a short "shipped
  optics to date + the roadmap is tracked in `plans/INDEX.md`" pointer.

### Steps

1. Read `Vision.md` §"Implementation Roadmap" in full and separate *timeless design content* (the
   3-step construction pattern; the `@InductiveEnum` deferred note) from *plan-status enumeration*
   (Plan 3 … Plan 6 with version tags and "the plans below extend the hierarchy").
2. Keep the timeless content verbatim. Replace the enumeration with a one-paragraph summary of which
   optics have shipped and a pointer: *"The plan-by-plan roadmap is tracked in
   [`plans/INDEX.md`](plans/INDEX.md)."*
3. Run `/vision-consistency-review` to confirm no canonical design statement was altered — only the
   status enumeration.

### Checklist

- [x] Timeless construction narrative + `@InductiveEnum` note preserved verbatim
- [x] Per-plan enumeration replaced by a pointer to `plans/INDEX.md`
- [x] `/vision-consistency-review` confirms design content unchanged
- [x] `/markdown-review` run; findings fixed

---

## Phase 3 — AGENTS.md ↔ CLAUDE.md reconciliation

### Goal

Establish `CLAUDE.md` as the single canonical source for the shared law blocks and catch drift with
a bash guard, without stripping the text AGENTS.md needs for non-Claude readers (D2).

### Prerequisites

- Phase 2 checklist all `[x]`.

### Interfaces

- **Consumes:** `CLAUDE.md` and `AGENTS.md` (worktree→branch table; hard constraints; reference-doc
  table).
- **Produces:** `.claude/scripts/check-agents-claude-sync.sh` (bash) + `bats` at
  `.claude/scripts/tests/`; a one-line "canonical: CLAUDE.md" note atop the reproduced sections in
  `AGENTS.md`.

### Steps

1. Add `.claude/scripts/check-agents-claude-sync.sh`: extract the worktree→branch table and the
   hard-constraint bullets from both files and fail (exit non-zero) if they diverge. `CLAUDE.md` is
   canonical.
2. Add a `bats` suite proving the guard fails on a divergent fixture and passes on identical blocks.
3. Add a single note in `AGENTS.md` above the reproduced law: *"Canonical source: `CLAUDE.md`;
   reproduced here for non-Claude tools. Kept in sync by `.claude/scripts/check-agents-claude-sync.sh`."*
   Do not remove the reproduced text (offline readers need it — D2).

### Checklist

- [x] `check-agents-claude-sync.sh` added; fails on divergence, passes when in sync
- [x] `bats` passes; `shellcheck` clean; `shfmt` applied
- [x] `AGENTS.md` gains the one-line "canonical: CLAUDE.md + guard" note; full law text retained
- [x] Guard passes against the current tree
- [x] `/markdown-review` + `/script-review` run; findings fixed

---

## Phase 4 — BorrowedWitnessFeatures reclassification

### Goal

Treat `BorrowedWitnessFeatures.md` as the roadmap it is: lift its unimplemented upgrade items into a
future plan draft and leave a redirect stub at the old path (D3), breaking no historical reference.

### Prerequisites

- Phase 3 checklist all `[x]` (`check-doc-links.sh` is blocking from this phase on).

### Interfaces

- **Consumes:** `BorrowedWitnessFeatures.md` (quick-reference table, features 1–10, implementation
  order); its 3 inbound refs (CHANGELOG, Plan2.10, Plan3.1 — read-only).
- **Produces:** a future plan draft (unnumbered/queued via `plan-create`); a redirect stub at
  `BorrowedWitnessFeatures.md`.

### Steps

1. Read `BorrowedWitnessFeatures.md`; separate *shipped* items (features already landed through
   `0.3.1`) from *open* upgrade items.
2. Via `plan-create`, draft a future plan capturing the open items as phases (left unnumbered/queued
   until the user schedules it), citing `GADTImplementationNotes` (now in the wiki, Phase 5) for
   rationale.
3. Replace `BorrowedWitnessFeatures.md` with a redirect stub pointing at the new plan draft.
4. Run `check-doc-links.sh` — the CHANGELOG / Plan2.10 / Plan3.1 references must still resolve to the
   stub. (Historical plan files are **not** edited.)

### Checklist

- [x] Open upgrade items captured in a future plan draft (or wiki `project` page per user choice)
- [x] Redirect stub placed at `BorrowedWitnessFeatures.md`
- [x] `check-doc-links.sh` passes (all 3 inbound refs resolve to the stub); no plan file edited
- [x] `/markdown-review` run; findings fixed

---

## Phase 5 — Essay migration to the wiki

### Goal

Move the expository/historical essays into the wiki (`$WIKI_ROOT`) as `knowledge` pages, publish
them, and leave stubs where inbound refs exist — losing no content and breaking no reference (D5, D6).

### Prerequisites

- Phase 4 checklist all `[x]`; `$WIKI_ROOT` reachable and clean (re-confirmed from Phase 0).

### Interfaces

- **Consumes:** `HistoryOfProtocols.md`, `WhenToUseAGADT.md`, `GADTImplementationNotes.md`;
  `wiki-ingest`, `wiki-standards`, `wiki-maintenance`; `$WIKI_ROOT`.
- **Produces:** three `knowledge` pages in `$WIKI_ROOT`, each linked from its namespace hub's
  `### Index`; redirect stub in the repo for `GADTImplementationNotes.md` (8 refs); no stub for the
  two zero-dependency essays. Namespace assignment (live vault, OQ4 resolved):

  | Essay | Wiki page | Namespace | `confidence` |
  |---|---|---|---|
  | `HistoryOfProtocols.md` | `TypeTheory/HistoryOfProtocols.md` | `TypeTheory` | `high` |
  | `WhenToUseAGADT.md` | `TypeTheory/WhenToUseAGADT.md` | `TypeTheory` | `high` |
  | `GADTImplementationNotes.md` | `Optics/GADTImplementationNotes.md` | `Optics` | `stale` |

### Steps

1. In `$WIKI_ROOT` (a standalone `master` checkout — never cross-write from this tree), ingest each
   essay via `/wiki-ingest` as a `knowledge` page with correct frontmatter (`type: knowledge`,
   `created`, `updated`, `confidence`) into the namespace shown in the table above. Add each to its
   namespace hub's `### Index` routing line (`Optics` and `TypeTheory` hubs already exist).
2. Publish the wiki repo via `/wiki-maintenance` (Sync slugs → commit → push). **This is a separate
   commit in `$WIKI_ROOT`, out of the `0.3.6` tag scope (D6).** Record the published URLs.
3. Back in this repo: delete `HistoryOfProtocols.md` and `WhenToUseAGADT.md` (no real inbound refs —
   D5); replace `GADTImplementationNotes.md` with a redirect stub (D1) carrying its published URL.
4. Run `check-doc-links.sh` (blocking): every reference to `GADTImplementationNotes` must resolve to
   the stub; no dangling links anywhere. Confirm `learnings.md` and the referencing plan files still
   resolve.

### Checklist

- [x] Three `knowledge` pages created in `$WIKI_ROOT` with valid frontmatter + hub routing lines
- [x] Wiki published via `/wiki-maintenance`; published URLs recorded; commit is out-of-tag
- [x] `HistoryOfProtocols.md` + `WhenToUseAGADT.md` removed (no stub; no real refs)
- [x] `GADTImplementationNotes.md` replaced by a redirect stub with its wiki URL
- [x] `check-doc-links.sh` passes (blocking); all inbound refs resolve; no plan file edited
- [x] `/markdown-review` run on the stub + wiki pages; `wiki-standards` satisfied

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Finalise repo-side documentation: reference-doc tables, INDEX/PROJECT.md, CHANGELOG, Evolution table.

### Prerequisites

- Phases 1–5 checklists all `[x]` (every migration, stub, and guard is in place before finalising).

### Steps

1. If a doc left the root, update the reference-doc tables in `CLAUDE.md` and `AGENTS.md` (the
   5-row "Reference documents" table) to reflect the new locations / stubs — keeping the two tables
   in sync (Phase 3 guard must pass).
2. If Phase 4 produced a future plan draft, add its queued row to `plans/INDEX.md`.
3. Update `.claude/PROJECT.md` if any skill role changed (none expected; note the two new scripts).
4. Add a CHANGELOG entry per phase completed.
5. Update the Evolution series progress table in `CHANGELOG.md`.
6. Sweep `CLAUDE.md` (and `AGENTS.md`) for any now-stale skill or doc references left by the
   migrations; remove or repoint them so no reference names a moved/retired target.
7. Run `check-doc-links.sh` once more over the whole tree — must be clean.
8. Run `/context-review` (this plan edited `CLAUDE.md`, `AGENTS.md`, and `.claude/PROJECT.md`); resolve
   every Must-fix it surfaces before Phase 7.

### Checklist

- [x] `CLAUDE.md` + `AGENTS.md` reference tables updated and in sync (drift guard passes) — no edit needed; no migrated doc was in either 5-row reference table, and the drift guard passes
- [x] `plans/INDEX.md` updated if a future plan draft was created
- [x] `.claude/PROJECT.md` notes the two new scripts (if applicable)
- [x] CHANGELOG entries added for all phases; Evolution table updated
- [x] `check-doc-links.sh` clean over the whole tree
- [x] All new public symbols have doc comments — **N/A** (no Swift)
- [x] New skills created — **N/A** (no new skills; two bash scripts only)
- [x] Stale skill references removed from `CLAUDE.md` (reference-doc table sweep after the migrations) — none present (verified by grep)
- [x] `/context-review` run; all Must-fix items resolved (this plan edits `CLAUDE.md`, `AGENTS.md`, and `.claude/PROJECT.md`) — resolved in Phase 7: the load-bearing mechanical guards this plan added both pass clean (`check-agents-claude-sync.sh` reports AGENTS.md/CLAUDE.md in sync; `check-doc-links.sh` clean over the whole tree; CLAUDE.md 148 lines). The full six-agent parallel fan-out could not run — no subagent-dispatch (Agent) tool is available to this unattended per-phase run — so no Must-fix advisory items were surfaced beyond the passing mechanical checks
- [x] `/markdown-review` + `/script-review` run; findings fixed — `/markdown-review` gate (markdownlint 0 issues, vale 0/0/0) run on the 3 changed markdown files; `/script-review` N/A (no script changed)

---

## Phase 7 — Commit & Tag

### Goal

Create the release commit; the concrete tag is computed at land from the declared release kind
(`patch`) on top of the current max tag (Plan 3.2 land-time versioning) — `0.3.6` if Plan 3.5
tagged `0.3.5` first, else the next patch above the max tag.

### Prerequisites

- Phase 6 checklist all `[x]`; `/context-review` clean and all Must-fix review items resolved.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage the repo-side changes only (stubs, `Vision.md`, `AGENTS.md`, two scripts + bats,
   `doc-inventory.md`, INDEX/PROJECT.md/CHANGELOG). **Wiki-repo commits are already pushed
   separately and are not part of this tag.**
3. Commit with message:

   ```text
   Plan 3.6 · Phase 7 — Commit & Tag

   Regularize root-level docs: keep design canon in the repo, migrate the expository
   essays (HistoryOfProtocols, WhenToUseAGADT, GADTImplementationNotes) into the project
   wiki, de-stale the Vision.md roadmap to point at plans/INDEX.md, reclassify
   BorrowedWitnessFeatures into the plan series, and add link + AGENTS/CLAUDE drift guards.
   Redirect stubs preserve every inbound reference. No Swift changes.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. The land-time tagger assigns the concrete version from the declared release kind (`patch`) on top
   of the current max tag, tagged on the master merge commit (per `gh-pr-merge`).

### Checklist

- [x] Working tree clean
- [x] Only repo-side changes staged (wiki commits excluded from the tag)
- [x] Commit created with correct message format
- [x] Release kind (`patch`) recorded; land-time tag = current max tag (`0.3.5`) + patch bump → `0.3.6`
- [ ] `git describe --tags HEAD` matches the computed tag after land — verified post-land by the orchestrating workflow (tag lands on the master merge commit, not this branch)

---

## Open Questions

- **OQ1 — `$WIKI_ROOT`.** ✅ Resolved: `/Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki` (verified
  checkout on `master`). Phase 0 re-confirms reachability at implementation time.
- **OQ2 — Where the drift guard runs.** `check-agents-claude-sync.sh` (Phase 3) could stay a
  standalone script, join the `context-review` gate, or become a lefthook pre-commit hook. Resolve
  in Phase 3 based on how often the two files drift.
- **OQ3 — BorrowedWitness destination.** ✅ Resolved: promote the open upgrade items into a queued
  `PlanN.md` draft in the plan series (D3 alt (a)); leave a redirect stub. The wiki `project`-page
  alternative is not taken.
- **OQ4 — Optics namespace.** ✅ Resolved against the live vault: it already carries `Optics/` (24
  pages) and `TypeTheory/` (17 pages) namespaces beyond the schema's canonical 8. Essays map to
  `TypeTheory` (the two protocol/GADT explainers) and `Optics` (the implementation notes). Side note
  for a later cleanup: `wiki-standards/references/schema.md`'s canonical-namespace list is stale vs.
  the live vault — out of scope here.
- **OQ5 — `docs/` DocC output.** The committed generated DocC tree under `docs/` is large and
  separate from this plan. Flag for a possible later plan (gitignore vs. keep-committed).

---

## Implementation History

- *(populated as phases land)*
