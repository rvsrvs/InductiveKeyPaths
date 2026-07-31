# Wiki Federation Split Design

> **Release:** patch
> **Landed:** 0.3.21
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [ ] not-started |
| phase-1 | [ ] not-started |
| phase-2 | [ ] not-started |
| phase-3 | [ ] not-started |
| phase-4 | [ ] not-started |
| phase-5 | [ ] not-started |
| phase-6 | [ ] not-started |
| phase-7 | [ ] not-started |
| phase-8 | [ ] not-started |

---

## Phase `phase-0` — [ ]

> **Depends on:** _none (root)_

Establish a clean, verified baseline before any classification or migration work begins.

- **Consumes:** none.
- **Produces:** a clean working tree on the assigned worktree branch; a confirmed nested-namespace
  baseline and current `wiki-*` tooling inventory.

Prior plan (`2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity`, tag `0.3.11`)
landed.

1. Run the mandatory worktree pre-flight:
   `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`.
2. `git status` — commit or set aside any leftover files unrelated to this plan.
3. Confirm the current IKP vault's seven nested namespaces (`Optics/`, `Content/`, `TypeTheory/`,
   `Learning/`, `Reference/`, `Tooling/`, `People/`) and the three publish/slug scripts
   (`push-wiki.sh`, `sync-github-wiki-slugs.sh`, `obsidian-github-slugs.sh`) exist as the baseline.
4. Confirm the design spec `docs/specs/2026-07-29-wiki-federation-split-design.md` is the source
   of record and note it in the plan's provenance.

- [ ] Worktree pre-flight passed on the assigned branch
- [ ] Working tree clean apart from this plan's own files
- [ ] Max tag is `0.3.11`
- [ ] Seven-namespace baseline + three publish/slug scripts confirmed present
- [ ] Design spec confirmed as source of record

---

---

## Phase `phase-1` — [ ]

> **Depends on:** phase-0

Produce a reviewed, page-level mapping of every current IKP-wiki page to exactly one of the four
destinations (TypeTheory / Tooling / Brain / IKP), and lock the reserved-prefix names and registry
schema that every later phase depends on.

- **Consumes:** the seven nested namespaces (Phase 0); the design §6 default routing table.
- **Produces:** `docs/specs/wiki-federation-page-map.md` — a per-page routing table with a
  destination and a one-line rationale for each page; the **locked reserved prefixes**
  `{TypeTheory, Tooling, Brain, IKP}`; the **`wiki-forest.json` schema** (fields: `url`,
  `slugStyle`).

Phase 0 checklist all `[x]`.

1. Enumerate every page in the current vault (assisted by `wiki-query`/`wiki-lint`) grouped by
   namespace.
2. Apply the §6 default routing, splitting mixed-concern namespaces per this rule set:
   - `TypeTheory/` → **TypeTheory**; `Tooling/` → **Tooling**; `People/` → **Brain**.
   - `Optics/` → **TypeTheory** for general theory; IKP-specific design/impl notes → **IKP**.
   - `Reference/`, `Content/`, `Learning/` → **split by concern**: theory → TypeTheory, technique
     → Tooling, project-specific → IKP.
3. For each ambiguous page, record the judgment call and default to the broader topic wiki, marking
   it `⚠ review` in the map.
4. Write `docs/specs/wiki-federation-page-map.md` with columns `Page | Current namespace |
   Destination | Rationale | Review?`.
5. Record the locked reserved prefixes and the `wiki-forest.json` schema in the same document.

- [ ] Every current vault page appears in the map with exactly one destination
- [ ] Mixed-concern `Reference/`/`Content/`/`Learning/` pages are split, not bulk-assigned
- [ ] Ambiguous pages flagged `⚠ review`
- [ ] Reserved prefixes `{TypeTheory, Tooling, Brain, IKP}` and `wiki-forest.json` schema locked in the doc
- [ ] `markdown-review` run on the page-map document; findings fixed

---

---

## Phase `phase-2` — [ ]

> **Depends on:** phase-1

Document the exact maintainer runbook for creating the three new repos and enabling their wikis,
and add a **verify-only** preflight that halts implementation with that runbook if any repo or
wiki is missing. Claude never runs `gh repo create`.

- **Consumes:** reserved wiki names + owner `rvsrvs` (Phase 1 / E4).
- **Produces:** a provisioning runbook (in the page-map doc or a sibling `docs/specs/` note);
  `.claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh` — a read-only gate asserting
  each registered non-IKP repo exists and has its wiki initialized.

Phase 1 checklist all `[x]`.

1. Write the maintainer runbook — for each of `Brain`, `TypeTheory`, `Tooling`:

   ```bash
   gh repo create rvsrvs/<Name> --private --description "<forest role>"
   # enable Wikis in repo settings, then create the first wiki page (UI or first push)
   # so <Name>.wiki.git exists and is clonable.
   ```

2. Write `wiki-forest-preflight.sh` (brew bash-5, read-only): for each of the reserved non-IKP
   wiki names locked in Phase 1 (`Brain`, `TypeTheory`, `Tooling`) — not `wiki-forest.json`,
   which does not yet exist (Phase 4 creates it) — assert `gh repo view rvsrvs/<Name>` succeeds
   and `<Name>.wiki.git` is clonable; exit non-zero with the runbook text if any is missing.
3. Wire the preflight as the first step of Phase 3 (migration halts cleanly if repos are absent).
4. Do **not** run `gh repo create`; the maintainer runs the runbook out-of-band.

- [ ] Maintainer runbook documents `gh repo create` + enable-wiki + first-page-init for all three repos
- [ ] `wiki-forest-preflight.sh` is read-only (no repo/wiki creation), exits non-zero with the runbook when a repo/wiki is missing
- [ ] Preflight wired as Phase 3's first gate
- [ ] `shellcheck` clean; `shfmt -d` no diff on the new script
- [ ] `script-review` run on the new script; findings fixed

---

---

## Phase `phase-3` — [ ]

> **Depends on:** phase-2

Copy each classified page into its destination wiki's staging tree with a provenance frontmatter
line, and prune the migrated general pages from the IKP vault — a _move_ that preserves content in
its correct forest home. All work is local staging + rehearsal; the actual push to the new wikis is
a maintainer step (E3).

- **Consumes:** the page-map (Phase 1); `wiki-forest-preflight.sh` (Phase 2); the current IKP vault.
- **Produces:** per-target staging trees (`Brain`, `TypeTheory`, `Tooling` page sets) with
  provenance frontmatter; the IKP vault with migrated general pages removed (project-specific pages
  retained); a rehearsal log proving every pruned page exists in exactly one target.

Phase 2 checklist all `[x]`; `wiki-forest-preflight.sh` passes (the three repos+wikis exist).

1. Run `wiki-forest-preflight.sh`; halt with the runbook if it fails.
2. For each page in the map, copy it into its destination staging tree, stamping
   `migrated-from` / `migrated-on` frontmatter (D6/E2 shape) pointing to the IKP-wiki source
   path + current source commit SHA.
3. Cross-cutting `People/` pages go to the Brain staging tree; the human-readable forest map page
   is authored on Brain.
4. Verify: every migrated page exists in **exactly one** target; then prune those pages from the
   IKP vault (a move, not a delete — content preserved in the target).
5. Leave the actual `git push` to the three new wikis as a documented maintainer step; this phase
   stops at a verified local staging + rehearsal log.

- [ ] Every mapped page copied into exactly one destination staging tree
- [ ] Each migrated page carries `migrated-from` + `migrated-on` provenance frontmatter
- [ ] Rehearsal log shows every pruned IKP page exists in exactly one target before removal
- [ ] IKP vault retains project-specific pages; migrated general pages removed
- [ ] Actual push to new wikis documented as a maintainer step (not executed)
- [ ] `markdown-review` run on a sample of migrated pages; frontmatter valid
- [ ] Any migration/verification script written this phase (the copy/stamp/verify step is expected to be script-driven per the repeatable-process principle): `shellcheck` clean, `shfmt -d` no diff, `script-review` run; findings fixed

---

---

## Phase `phase-4` — [ ]

> **Depends on:** phase-3

Create the forest registry and the two-sided resolver: author-time Obsidian stubs and a
publish-time GitHub-URL rewrite, reusing the existing slug and hide/restore machinery; then rewrite
existing cross-references into the reserved-prefix form.

- **Consumes:** the registry schema (Phase 1); the staged trees (Phase 3); the existing
  `obsidian-github-slugs.sh` (hide/restore) and `sync-github-wiki-slugs.sh` (nested→hyphen).
- **Produces:** `wiki-forest.json` (Brain repo root); `wiki-forest-sync.sh` (multi-prefix stub
  trees); a multi-prefix rewrite pass added to `push-wiki.sh`; existing cross-references rewritten
  to `[[Prefix/…]]` form.

Phase 3 checklist all `[x]`.

1. Write `wiki-forest.json` in the Brain repo root with the four entries from D6 (owner `rvsrvs`).
2. Write `.claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh` (brew bash-5): for each
   registered prefix a vault links into — pull that wiki's `*.wiki.git`, list its pages, generate a
   stub note per page under `<Prefix>/…`, and hide the stub tree via the **same** skip-worktree
   pattern as `obsidian-github-slugs.sh`. Stubs are regenerable + gitignored; each stub body links
   to the live GitHub page.
3. Add a rewrite pass to `push-wiki.sh`: recognize registered-prefix wikilinks, look each up in
   `wiki-forest.json`, compute the target GitHub slug via the **existing** nested→hyphen function
   from `sync-github-wiki-slugs.sh`, and rewrite to a Markdown URL. Same-wiki `[[links]]` untouched.
4. Rewrite existing cross-references (surfaced in Phase 1/3) into the reserved-prefix form.
5. Add `bats`/script tests asserting: same-wiki links pass through unchanged; a registered-prefix
   link rewrites to the correct URL; stub generation hides each path exactly once.

- [ ] `wiki-forest.json` at the Brain repo root with all four entries (owner `rvsrvs`)
- [ ] `wiki-forest-sync.sh` generates multi-prefix stub trees, hidden via the existing skip-worktree pattern (each path hidden exactly once)
- [ ] `push-wiki.sh` rewrite pass converts registered-prefix links to URLs via the existing nested→hyphen function; same-wiki links untouched
- [ ] Existing cross-references rewritten to reserved-prefix form
- [ ] Verified by — script/`bats` tests: same-wiki pass-through, registered-prefix→URL rewrite, single-hide stub generation
- [ ] `shellcheck` clean; `shfmt -d` no diff on changed scripts
- [ ] `script-review` run on changed scripts; findings fixed

---

---

## Phase `phase-5` — [ ]

> **Depends on:** phase-4

Teach the `wiki-*` skills the forest: `wiki-ingest` routes a source to the correct wiki by concern,
`wiki-query` spans the forest, and `wiki-lint` gains the cross-wiki link-integrity check.

- **Consumes:** `wiki-forest.json` + resolver (Phase 4).
- **Produces:** updated `wiki-ingest` (concern-routing), `wiki-query` (forest span), and `wiki-lint`
  (cross-wiki integrity, design §5e) skills + their scripts.

Phase 4 checklist all `[x]`.

1. `wiki-ingest`: read the registry; route a new source to the destination wiki by concern
   (theory → TypeTheory, technique → Tooling, cross-cutting → Brain, project-specific → IKP),
   defaulting to a flagged review when ambiguous.
2. `wiki-query`: resolve the registry and search across all forest members (via each wiki's page
   index), not just the local vault.
3. `wiki-lint`: add a cross-wiki check — every registered-prefix link must resolve against the
   target wiki's page index from the registry; a dangling cross-wiki link is a lint **failure**.
   Wire the check into the publish path.
4. Extend the `wiki-lint` script tests with a dangling cross-wiki link fixture.

- [ ] `wiki-ingest` routes a source to the correct wiki by concern (registry-driven)
- [ ] `wiki-query` spans the forest via the registry, not only the local vault
- [ ] `wiki-lint` fails on a dangling cross-wiki link and is wired into the publish path
- [ ] Verified by — `wiki-lint` test with a dangling cross-wiki fixture reports the failure
- [ ] `shellcheck` clean; `shfmt -d` no diff on changed scripts
- [ ] `script-review` run on changed scripts; `skill-review` run on the three changed skills; findings fixed

---

---

## Phase `phase-6` — [ ]

> **Depends on:** phase-5

Prove every acceptance criterion locally via a dry-run, and document the maintainer publish step;
no live push to the external wikis (E3).

- **Consumes:** everything from Phases 3–5.
- **Produces:** a rehearsal report demonstrating each §9 acceptance criterion; a maintainer publish
  runbook (order of pushes across the four wikis).

Phase 5 checklist all `[x]`.

1. Regenerate stubs with `wiki-forest-sync.sh`; confirm at least one real cross-wiki link (e.g.
   `[[TypeTheory/…]]` and `[[Tooling/…]]` from an IKP page) resolves to a stub in Obsidian.
2. Run `push-wiki.sh`'s rewrite pass in dry-run; confirm those links render as working GitHub URLs
   computed against the registry page index.
3. Run `wiki-lint`; confirm **zero** dangling cross-wiki links.
4. Confirm the IKP vault no longer contains the migrated general pages and that its
   project-specific pages link into the topic wikis.
5. Write the maintainer publish runbook: the order to push Brain (registry + map first),
   TypeTheory, Tooling, then IKP.

- [ ] Cross-wiki link resolves to a stub in Obsidian (author-time)
- [ ] Same link rewrites to a working GitHub URL in the dry-run (publish-time)
- [ ] `wiki-lint` reports zero dangling cross-wiki links
- [ ] IKP vault holds only project-specific pages; they link into the topic wikis
- [ ] Verified by — rehearsal report enumerating each §9 acceptance criterion with its evidence
- [ ] Maintainer publish runbook documented (push order across the four wikis)
- [ ] `markdown-review` run on the rehearsal report and publish runbook; findings fixed

---

---

## Phase `phase-7` — [ ]

> **Depends on:** phase-6

Finalize documentation: `.claude/PROJECT.md`, the `wiki-standards` references, the CHANGELOG, the
design-spec status, and the `wiki-*` skill WHEN descriptions changed by this plan.

Phase 6 checklist all `[x]`.

1. Update `.claude/PROJECT.md`: describe the forest topology, the registry ownership (Brain root),
   and the new `wiki-forest-sync.sh` / `wiki-forest-preflight.sh` scripts and their owning skill.
2. Update `wiki-standards` references: reserved-prefix cross-wiki link syntax, the
   `wiki-forest.json` schema, and the provenance-frontmatter convention.
3. Add CHANGELOG entries for each phase; update any Evolution/progress table.
4. Update the design spec header status to reflect that it has been formalized into this plan.
5. Update the `wiki-ingest` / `wiki-query` / `wiki-lint` / `wiki-maintenance` skill `description:`
   WHEN lines where forest-awareness changed their trigger conditions.
6. Review `CLAUDE.md` itself: its reference-documents overview table and any skill references, for
   staleness introduced by this plan; update or confirm N/A (this plan adds no new reference doc
   and renames/removes no skill — it only edits existing `wiki-*` skills).
7. Run `/context-review`; resolve all Must-fix items (CLAUDE.md stays a ≤100-line map; skill
   descriptions WHEN-only, ≤500 chars).

- [ ] `.claude/PROJECT.md` documents the forest topology, registry ownership, and new scripts
- [ ] `wiki-standards` references cover cross-wiki syntax, registry schema, provenance frontmatter
- [ ] CHANGELOG entries added for all phases; progress table updated
- [ ] Design spec `docs/specs/2026-07-29-wiki-federation-split-design.md` header status updated to note it was formalized into this plan
- [ ] Changed `wiki-*` skill `description:` WHEN lines updated
- [ ] `CLAUDE.md` reference-documents overview table + skill references reviewed for staleness; updated or confirmed N/A
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] `markdown-review` run on changed docs; `skill-review` on changed skills; findings fixed

---

---

## Phase `phase-8` — [ ]

> **Depends on:** phase-7

Land the plan as a merge-ready PR; the concrete version is computed at land from the declared
`patch` release kind (land-time computed; this land is `0.3.21`).

Phase 7 checklist all `[x]`.

1. `git status` — confirm the working tree is clean.
2. Ensure every phase is committed; open the plan-final PR as the bot `rvsrvs-reduced`.
3. Gate to merge-ready via `gh-pr-review` (CI + code-review); **stop at merge-ready** — the
   maintainer merges.
4. After the maintainer merges, the annotated version tag ref is pushed on the master merge commit
   (`plan-tag-on-merge.sh`); the version is computed from the `minor` bump, not the plan label.

- [ ] Working tree clean; all phases committed
- [ ] Plan-final PR opened by the non-admin bot; never pushed to `master`, never self-merged
- [ ] `gh-pr-review` gate green (CI + code-review); PR merge-ready
- [ ] Version computed at land from `minor` bump on `0.3.11` (`0.4.0`); tag stamped post-merge only

---
