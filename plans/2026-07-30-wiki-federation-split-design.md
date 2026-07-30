# Wiki Federation Split Design

> **Release:** minor
> **Landed:** _assigned at land_

---

## Overview

Federate the single InductiveKeyPath (IKP) wiki into a **forest of independently-versioned
GitHub wikis** organized around a **Brain hub**. Today the wiki is one Obsidian vault at
repo-root `/wiki/` (a standalone git repo whose origin is `rvsrvs/InductiveKeyPaths.wiki.git`,
per Plan 2.11) that **conflates two bodies of knowledge**: the project's _subject_ (Type Theory)
and the _technique_ it proves out (the `.claude` tooling). This plan splits that vault four ways
by concern and stands up three new wikis — **Brain** (hub: registry + forest map + cross-cutting
pages), **TypeTheory** (subject), and **Tooling** (technique, the knowledge companion to the
`.claude` kit) — leaving the **IKP** wiki holding only project-specific content that _links into_
the topic wikis. Cross-wiki references use a **neutral reserved-prefix wikilink syntax** resolved
two ways: local Obsidian stubs at authoring time, and a publish-time Markdown-URL rewrite on
GitHub. The `wiki-*` tooling becomes forest-aware, including a cross-wiki link-integrity lint.

This is a **tooling/wiki plan**: it touches only `.claude/` skills/scripts, the wiki vault, and
markdown — **no Swift library sources, no `Package.swift`**. Its source of record is the
brainstorm design spec `docs/specs/2026-07-29-wiki-federation-split-design.md` (decisions D1–D8);
four execution decisions (E1–E4) were locked at `plan-create` time. The organizing principle is
**code pins; knowledge flows**: this plan realizes the _knowledge-flows_ half; the paired
_code-pins_ half (a two-layer `~/.claude` kit + `skill promote`) is designed-for but **deferred**.

### Delivered vs. deferred

| | Current state (pre-plan) | This plan's end state |
|---|---|---|
| Wiki topology | One IKP vault, seven nested namespaces | Federation: **Brain** hub + **TypeTheory** + **Tooling** + **IKP**, each authoritative for its own content |
| Cross-wiki links | None (single vault) | Reserved-prefix `[[TypeTheory/…]]` / `[[Tooling/…]]` / `[[Brain/…]]` / `[[IKP/…]]`, resolved in Obsidian (stubs) **and** GitHub (URL rewrite) |
| Registry | None | `wiki-forest.json` in the **Brain repo root** (owns the forest); human forest map is a Brain wiki page |
| `wiki-*` tooling | Single-wiki (ingest/query/lint/maintenance/standards) | Forest-aware: concern-routing ingest, forest-spanning query, cross-wiki integrity lint |
| History of migrated pages | Lives in IKP wiki repo | **Fresh copy + provenance frontmatter** in the target wiki (E2); no git-history carry |
| Repo provisioning | 1 repo (IKP) | 3 new repos (Brain/TypeTheory/Tooling) — created by the **maintainer** as a precondition (E1) |
| `.claude` kit extraction | In-repo | **Deferred** (§2a of the design; a later plan) |

### Unchanged behaviors

Explicit regression contract — these must behave identically after this plan:

- **Same-wiki `[[links]]` are untouched** — only links whose top segment is a _registered wiki
  name_ (`TypeTheory/`, `Tooling/`, `Brain/`, `IKP/`) are treated as cross-wiki.
- `sync-github-wiki-slugs.sh`'s nested→hyphen slug function is **reused, not replaced** — the
  publish-time cross-wiki rewrite computes target GitHub slugs via that existing function.
- `obsidian-github-slugs.sh` `hide`/`restore` behavior is preserved; the new stub-tree hide
  **composes** with the existing alias hide/restore (no double-hide, no churn).
- The **knowledge-preservation invariant** holds: nothing is deleted. Pruning migrated pages from
  the IKP vault is a _move_ — the content is preserved in the destination wiki, with a provenance
  pointer back to its IKP-wiki origin. `wiki-lint` prune still only demotes routing lines.
- `push-wiki.sh`'s existing publish path (restore aliases → sync `--keep-slugs` → commit → push)
  is preserved; the rewrite pass is an **added** stage, off unless registered prefixes appear.
- No Swift library, DocC, or `Package.swift` change.

---

## Non-Goals

- The `.claude/` kit extraction, `~/.claude` two-layer distribution, skill-set coalescing, and
  `skill promote` (design §2a) — deferred to a later plan.
- Making `Tooling` the kit repo's _own_ wiki (the convergence is designed-for; the registry entry
  is shaped so it is mechanical later, but it is deferred here — design D8).
- Further topic wikis beyond TypeTheory and Tooling (later forest fan-out).
- Any bidirectional projection / 3-way reconcile machinery — **eliminated** by the federation
  model (design D1); explicitly not built.
- Carrying per-line git history / blame into the new wikis (E2 chose provenance notes instead).
- Claude creating GitHub repos or pushing to the three new wikis — provisioning and the live
  publish are **maintainer steps** (E1, E3).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Two-concern split of `Reference/` `Content/` `Learning/` needs per-page judgment; mis-routing scatters related knowledge | High | Phase 1 produces a reviewed page-level map artifact **before** any move; `wiki-query`/`wiki-lint` assist; ambiguous pages default to the broader topic wiki and are flagged for review |
| Optics general-vs-project boundary blurs (theory → TypeTheory, IKP design notes → IKP) | Med | Phase 1 records the split rule per page; when in doubt, general theory → TypeTheory, impl/design notes → IKP |
| New stub-tree hide double-hides or churns against the existing alias hide/restore | Med | Phase 4 reuses the exact `obsidian-github-slugs.sh` skip-worktree pattern; a rehearsal check asserts each generated path is hidden exactly once |
| Registry `<you>` placeholder wrong → dead cross-wiki URLs | Med | Owner locked to `rvsrvs` (E4); Phase 6 integrity lint resolves every cross-wiki link against the live page index |
| The three target repos/wikis don't exist when Phase 3 runs | Med | Phase 2 is a **verify-only precondition gate** (`wiki-forest-preflight.sh`); implementation halts with the exact `gh repo create` runbook if any repo/wiki is missing |
| Live publish to external wikis fails under the non-admin bot identity | Low | E3: Claude only rehearses locally; actual pushes are a documented maintainer step, so a creds failure never blocks the plan |
| Pruning migrated pages reads as a preservation-invariant violation | Low | Treated as a _move_: content lands in the destination wiki with a provenance line; Phase 3 verifies every pruned page exists in exactly one target before removal from IKP |

---

## Global Constraints

- **No Swift / `Package.swift` change** — tooling/wiki only; the Swift build and CI never touch it.
- **Bash-5 everywhere** — every script starts with `#!/opt/homebrew/bin/bash` and `set -euo
  pipefail`; never `mapfile` in a raw Bash-tool (zsh) call — use `while IFS= read`; guard a
  non-empty list before any `--fix`/`rm`/`restore`.
- **Worktree discipline** — this work runs in a `.worktrees/*` tree on its assigned branch; run
  the `enforce-worktree-branch.sh --preflight` gate first; resolve the repo root with
  `git rev-parse --show-toplevel` before touching any `.claude/` file; never switch/rebase/reset.
- **Never push `master`; never merge a PR** — Claude commits/opens PRs as the non-admin bot
  `rvsrvs-reduced`; the land path ends at a merge-ready PR then STOPs; only the annotated tag ref
  is pushed post-merge.
- **Knowledge-preservation invariant** — nothing is deleted; migration is a move (content
  preserved in the destination + provenance pointer); prune demotes, never `rm`.
- **Reserved-prefix reservation (locked Phase 1, held to end)** — `TypeTheory/`, `Tooling/`,
  `Brain/`, `IKP/` are registered wiki names, never real content folders; same-wiki links keep
  normal behavior.
- **Registry ownership** — `wiki-forest.json` lives in the **Brain repo root** (the hub owns the
  forest); every member wiki resolves against it.
- **Repo provisioning is a maintainer precondition** — Claude never runs `gh repo create` (E1).
- **Live wiki pushes are a maintainer step** — Claude rehearses locally only (E3).

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean baseline; pre-flight; confirm map/tooling; design spec as reference |
| 1 | Classify | Reviewed per-page four-way routing map; locked reserved prefixes + registry schema |
| 2 | Provisioning precondition | `gh repo create` runbook + `wiki-forest-preflight.sh` verify-only gate (maintainer creates repos) |
| 3 | Migrate | Fresh-copy staged trees w/ provenance frontmatter; IKP vault pruned of migrated pages |
| 4 | Registry + resolver | `wiki-forest.json` (Brain root); `wiki-forest-sync.sh`; `push-wiki.sh` multi-prefix rewrite; cross-refs rewritten |
| 5 | Forest-aware `wiki-*` | Concern-routing `wiki-ingest`; forest-spanning `wiki-query`; cross-wiki integrity in `wiki-lint` |
| 6 | Verify & rehearse | Local dry-run of every acceptance criterion; maintainer publish runbook |
| 7 | Exports, Docs, CHANGELOG | `PROJECT.md`, `wiki-standards` refs, CHANGELOG, spec status, `wiki-*` skill WHEN updates |
| 8 | Commit & Tag | Plan-final PR; version computed at land (minor bump → `0.4.0`) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Brain-half model | Cross-project knowledge sharing | Projection+reconcile · Federation | **Federation** (linked wiki repos); each wiki authoritative; no reconcile |
| D2 | Cross-wiki link resolution | Portable across Obsidian + GitHub | Obsidian plugin · Neutral syntax + resolver | **Reserved-prefix wikilinks + resolver + local stubs** |
| D3 | Wiki form | Consistency with existing tooling | Standalone MkDocs · GitHub wiki per repo | **GitHub wiki of a repo**, per wiki |
| D6 | Brain's role | Avoid a topic dumping ground | Brain holds everything · Brain = hub | **Forest hub**: registry + forest map + cross-cutting (`People`) |
| D7 | Plan #1 scope | Completeness of first step | Brain only · Hub + both topics + 4-way split | **Hub + TypeTheory + Tooling, split vault four ways now** |
| D8 | Tooling ↔ kit | Per-domain organizing principle | Tooling in kit repo now · Tooling standalone | **Tooling wiki = kit's knowledge companion**; convergence deferred |
| E1 | Repo provisioning | Bot is non-admin on `rvsrvs` | Claude via `gh` · Maintainer precondition · Pre-exist | **Maintainer precondition**; plan documents commands; Claude verifies only |
| E2 | History-preserving split | Trickiest §8 mechanic | `filter-repo` · `subtree split` · Fresh copy + provenance | **Fresh copy + provenance frontmatter** (lowest risk; retires the history-split risk) |
| E3 | Live publish boundary | Non-admin identity + never-push-master | Full end-to-end · Tooling + rehearsal | **Tooling + local rehearsal**; actual pushes are a maintainer step |
| E4 | Forest owner + names | Registry `<you>` must be concrete | — | `rvsrvs`: `rvsrvs/{Brain,TypeTheory,Tooling}` + `rvsrvs/InductiveKeyPaths` (IKP) |

### D1 — Federation, not projection

Each wiki is its own GitHub-wiki repo, authoritative for its own content, edited where it lives.
The earlier "one global vault + per-project bidirectional projections" model required a painful
3-way reconcile; federation eliminates it entirely. The only cross-wiki mechanism is **link
resolution** (author-time + publish-time) plus **link-integrity checking** — no content sync.

### D2 — Reserved-prefix wikilinks + resolver + local stubs

A cross-wiki link is an ordinary wikilink whose top-level segment is a registered wiki name:

```text
[[TypeTheory/Optics/Yoneda]]      # subject theory in the TypeTheory wiki
[[Tooling/Skills/VerificationLoops]]
[[Brain/People/Some-Person]]      # cross-cutting page on the hub
```

The top segment is a registered wiki, not a real folder. Three small extensions to tools already
in use realize it — no new subsystem:

- **Author-time (Obsidian):** `wiki-forest-sync.sh` pulls each linked wiki's `*.wiki.git`, lists
  its pages, generates a hidden stub note per page under `<Prefix>/…`, so Obsidian resolves the
  link to a real stub (graph, backlinks, preview all work). Stubs are regenerable + gitignored;
  hidden via the **same** git skip-worktree pattern as `obsidian-github-slugs.sh`.
- **Publish-time (GitHub):** `push-wiki.sh` gains a pass that rewrites registered-prefix links to
  Markdown URLs, computing the target slug via the **existing** nested→hyphen function:

  ```text
  [[TypeTheory/Optics/Yoneda]]  →  [Yoneda](https://github.com/rvsrvs/TypeTheory/wiki/Optics-Yoneda)
  ```

- **Integrity:** `wiki-lint` fails on any registered-prefix link that doesn't resolve against the
  target wiki's page index (from the registry) — the forest's referential-integrity guard.

### D6 — Brain is the hub, not a topic wiki

`wiki-forest.json` lives in the **Brain repo root** (machine-readable; the hub owns the forest);
the human-readable forest map is a page **in the Brain wiki**. Cross-cutting pages that belong to
no single topic (e.g. `People`) live on Brain. Topic content lives in the topic wikis.

```json
{
  "Brain":      { "url": "https://github.com/rvsrvs/Brain/wiki",              "slugStyle": "hyphen" },
  "TypeTheory": { "url": "https://github.com/rvsrvs/TypeTheory/wiki",         "slugStyle": "hyphen" },
  "Tooling":    { "url": "https://github.com/rvsrvs/Tooling/wiki",            "slugStyle": "hyphen" },
  "IKP":        { "url": "https://github.com/rvsrvs/InductiveKeyPaths/wiki",  "slugStyle": "hyphen" }
}
```

### E2 — Fresh copy + provenance, not history-preserving split

Rather than `git filter-repo`/`subtree split` (the design's §8 "trickiest mechanic"), migrated
pages are **copied** into the destination wiki, each stamped with a provenance frontmatter line
pointing back to its IKP-wiki origin. This is the lowest-risk mechanic, retires the history-split
risk entirely, and satisfies the preservation invariant (the content still exists, now in its
correct forest home, traceable to where it came from):

```yaml
---
# …existing frontmatter…
migrated-from: "InductiveKeyPaths.wiki : TypeTheory/Optics/Yoneda.md @ <source-commit-sha>"
migrated-on: 2026-07-30
---
```

---

## Phase 0 — Housekeeping

### Goal

Establish a clean, verified baseline before any classification or migration work begins.

### Interfaces

- **Consumes:** none.
- **Produces:** a clean working tree on the assigned worktree branch; a confirmed nested-namespace
  baseline and current `wiki-*` tooling inventory.

### Prerequisites

Prior plan (`2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity`, tag `0.3.11`)
landed.

### Steps

1. Run the mandatory worktree pre-flight:
   `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`.
2. `git status` — commit or set aside any leftover files unrelated to this plan.
3. Confirm the current IKP vault's seven nested namespaces (`Optics/`, `Content/`, `TypeTheory/`,
   `Learning/`, `Reference/`, `Tooling/`, `People/`) and the three publish/slug scripts
   (`push-wiki.sh`, `sync-github-wiki-slugs.sh`, `obsidian-github-slugs.sh`) exist as the baseline.
4. Confirm the design spec `docs/specs/2026-07-29-wiki-federation-split-design.md` is the source
   of record and note it in the plan's provenance.

### Checklist

- [ ] Worktree pre-flight passed on the assigned branch
- [ ] Working tree clean apart from this plan's own files
- [ ] Max tag is `0.3.11`
- [ ] Seven-namespace baseline + three publish/slug scripts confirmed present
- [ ] Design spec confirmed as source of record

---

## Phase 1 — Classify (per-page four-way routing map)

### Goal

Produce a reviewed, page-level mapping of every current IKP-wiki page to exactly one of the four
destinations (TypeTheory / Tooling / Brain / IKP), and lock the reserved-prefix names and registry
schema that every later phase depends on.

### Interfaces

- **Consumes:** the seven nested namespaces (Phase 0); the design §6 default routing table.
- **Produces:** `docs/specs/wiki-federation-page-map.md` — a per-page routing table with a
  destination and a one-line rationale for each page; the **locked reserved prefixes**
  `{TypeTheory, Tooling, Brain, IKP}`; the **`wiki-forest.json` schema** (fields: `url`,
  `slugStyle`).

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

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

### Checklist

- [ ] Every current vault page appears in the map with exactly one destination
- [ ] Mixed-concern `Reference/`/`Content/`/`Learning/` pages are split, not bulk-assigned
- [ ] Ambiguous pages flagged `⚠ review`
- [ ] Reserved prefixes `{TypeTheory, Tooling, Brain, IKP}` and `wiki-forest.json` schema locked in the doc
- [ ] `markdown-review` run on the page-map document; findings fixed

---

## Phase 2 — Provisioning precondition (maintainer gate)

### Goal

Document the exact maintainer runbook for creating the three new repos and enabling their wikis,
and add a **verify-only** preflight that halts implementation with that runbook if any repo or
wiki is missing. Claude never runs `gh repo create`.

### Interfaces

- **Consumes:** reserved wiki names + owner `rvsrvs` (Phase 1 / E4).
- **Produces:** a provisioning runbook (in the page-map doc or a sibling `docs/specs/` note);
  `.claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh` — a read-only gate asserting
  each registered non-IKP repo exists and has its wiki initialized.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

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

### Checklist

- [ ] Maintainer runbook documents `gh repo create` + enable-wiki + first-page-init for all three repos
- [ ] `wiki-forest-preflight.sh` is read-only (no repo/wiki creation), exits non-zero with the runbook when a repo/wiki is missing
- [ ] Preflight wired as Phase 3's first gate
- [ ] `shellcheck` clean; `shfmt -d` no diff on the new script
- [ ] `script-review` run on the new script; findings fixed

---

## Phase 3 — Migrate (fresh copy + provenance)

### Goal

Copy each classified page into its destination wiki's staging tree with a provenance frontmatter
line, and prune the migrated general pages from the IKP vault — a _move_ that preserves content in
its correct forest home. All work is local staging + rehearsal; the actual push to the new wikis is
a maintainer step (E3).

### Interfaces

- **Consumes:** the page-map (Phase 1); `wiki-forest-preflight.sh` (Phase 2); the current IKP vault.
- **Produces:** per-target staging trees (`Brain`, `TypeTheory`, `Tooling` page sets) with
  provenance frontmatter; the IKP vault with migrated general pages removed (project-specific pages
  retained); a rehearsal log proving every pruned page exists in exactly one target.

### Prerequisites

Phase 2 checklist all `[x]`; `wiki-forest-preflight.sh` passes (the three repos+wikis exist).

### Steps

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

### Checklist

- [ ] Every mapped page copied into exactly one destination staging tree
- [ ] Each migrated page carries `migrated-from` + `migrated-on` provenance frontmatter
- [ ] Rehearsal log shows every pruned IKP page exists in exactly one target before removal
- [ ] IKP vault retains project-specific pages; migrated general pages removed
- [ ] Actual push to new wikis documented as a maintainer step (not executed)
- [ ] `markdown-review` run on a sample of migrated pages; frontmatter valid
- [ ] Any migration/verification script written this phase (the copy/stamp/verify step is expected to be script-driven per the repeatable-process principle): `shellcheck` clean, `shfmt -d` no diff, `script-review` run; findings fixed

---

## Phase 4 — Registry + resolver

### Goal

Create the forest registry and the two-sided resolver: author-time Obsidian stubs and a
publish-time GitHub-URL rewrite, reusing the existing slug and hide/restore machinery; then rewrite
existing cross-references into the reserved-prefix form.

### Interfaces

- **Consumes:** the registry schema (Phase 1); the staged trees (Phase 3); the existing
  `obsidian-github-slugs.sh` (hide/restore) and `sync-github-wiki-slugs.sh` (nested→hyphen).
- **Produces:** `wiki-forest.json` (Brain repo root); `wiki-forest-sync.sh` (multi-prefix stub
  trees); a multi-prefix rewrite pass added to `push-wiki.sh`; existing cross-references rewritten
  to `[[Prefix/…]]` form.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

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

### Checklist

- [ ] `wiki-forest.json` at the Brain repo root with all four entries (owner `rvsrvs`)
- [ ] `wiki-forest-sync.sh` generates multi-prefix stub trees, hidden via the existing skip-worktree pattern (each path hidden exactly once)
- [ ] `push-wiki.sh` rewrite pass converts registered-prefix links to URLs via the existing nested→hyphen function; same-wiki links untouched
- [ ] Existing cross-references rewritten to reserved-prefix form
- [ ] Verified by — script/`bats` tests: same-wiki pass-through, registered-prefix→URL rewrite, single-hide stub generation
- [ ] `shellcheck` clean; `shfmt -d` no diff on changed scripts
- [ ] `script-review` run on changed scripts; findings fixed

---

## Phase 5 — Forest-aware `wiki-*`

### Goal

Teach the `wiki-*` skills the forest: `wiki-ingest` routes a source to the correct wiki by concern,
`wiki-query` spans the forest, and `wiki-lint` gains the cross-wiki link-integrity check.

### Interfaces

- **Consumes:** `wiki-forest.json` + resolver (Phase 4).
- **Produces:** updated `wiki-ingest` (concern-routing), `wiki-query` (forest span), and `wiki-lint`
  (cross-wiki integrity, design §5e) skills + their scripts.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. `wiki-ingest`: read the registry; route a new source to the destination wiki by concern
   (theory → TypeTheory, technique → Tooling, cross-cutting → Brain, project-specific → IKP),
   defaulting to a flagged review when ambiguous.
2. `wiki-query`: resolve the registry and search across all forest members (via each wiki's page
   index), not just the local vault.
3. `wiki-lint`: add a cross-wiki check — every registered-prefix link must resolve against the
   target wiki's page index from the registry; a dangling cross-wiki link is a lint **failure**.
   Wire the check into the publish path.
4. Extend the `wiki-lint` script tests with a dangling cross-wiki link fixture.

### Checklist

- [ ] `wiki-ingest` routes a source to the correct wiki by concern (registry-driven)
- [ ] `wiki-query` spans the forest via the registry, not only the local vault
- [ ] `wiki-lint` fails on a dangling cross-wiki link and is wired into the publish path
- [ ] Verified by — `wiki-lint` test with a dangling cross-wiki fixture reports the failure
- [ ] `shellcheck` clean; `shfmt -d` no diff on changed scripts
- [ ] `script-review` run on changed scripts; `skill-review` run on the three changed skills; findings fixed

---

## Phase 6 — Verify & rehearse

### Goal

Prove every acceptance criterion locally via a dry-run, and document the maintainer publish step;
no live push to the external wikis (E3).

### Interfaces

- **Consumes:** everything from Phases 3–5.
- **Produces:** a rehearsal report demonstrating each §9 acceptance criterion; a maintainer publish
  runbook (order of pushes across the four wikis).

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Regenerate stubs with `wiki-forest-sync.sh`; confirm at least one real cross-wiki link (e.g.
   `[[TypeTheory/…]]` and `[[Tooling/…]]` from an IKP page) resolves to a stub in Obsidian.
2. Run `push-wiki.sh`'s rewrite pass in dry-run; confirm those links render as working GitHub URLs
   computed against the registry page index.
3. Run `wiki-lint`; confirm **zero** dangling cross-wiki links.
4. Confirm the IKP vault no longer contains the migrated general pages and that its
   project-specific pages link into the topic wikis.
5. Write the maintainer publish runbook: the order to push Brain (registry + map first),
   TypeTheory, Tooling, then IKP.

### Checklist

- [ ] Cross-wiki link resolves to a stub in Obsidian (author-time)
- [ ] Same link rewrites to a working GitHub URL in the dry-run (publish-time)
- [ ] `wiki-lint` reports zero dangling cross-wiki links
- [ ] IKP vault holds only project-specific pages; they link into the topic wikis
- [ ] Verified by — rehearsal report enumerating each §9 acceptance criterion with its evidence
- [ ] Maintainer publish runbook documented (push order across the four wikis)
- [ ] `markdown-review` run on the rehearsal report and publish runbook; findings fixed

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Finalize documentation: `.claude/PROJECT.md`, the `wiki-standards` references, the CHANGELOG, the
design-spec status, and the `wiki-*` skill WHEN descriptions changed by this plan.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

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

### Checklist

- [ ] `.claude/PROJECT.md` documents the forest topology, registry ownership, and new scripts
- [ ] `wiki-standards` references cover cross-wiki syntax, registry schema, provenance frontmatter
- [ ] CHANGELOG entries added for all phases; progress table updated
- [ ] Design spec `docs/specs/2026-07-29-wiki-federation-split-design.md` header status updated to note it was formalized into this plan
- [ ] Changed `wiki-*` skill `description:` WHEN lines updated
- [ ] `CLAUDE.md` reference-documents overview table + skill references reviewed for staleness; updated or confirmed N/A
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] `markdown-review` run on changed docs; `skill-review` on changed skills; findings fixed

---

## Phase 8 — Commit & Tag

### Goal

Land the plan as a merge-ready PR; the concrete version is computed at land from the declared
`minor` release kind (max tag `0.3.11` → `0.4.0`).

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Ensure every phase is committed; open the plan-final PR as the bot `rvsrvs-reduced`.
3. Gate to merge-ready via `gh-pr-review` (CI + code-review); **stop at merge-ready** — the
   maintainer merges.
4. After the maintainer merges, the annotated version tag ref is pushed on the master merge commit
   (`plan-tag-on-merge.sh`); the version is computed from the `minor` bump, not the plan label.

### Checklist

- [ ] Working tree clean; all phases committed
- [ ] Plan-final PR opened by the non-admin bot; never pushed to `master`, never self-merged
- [ ] `gh-pr-review` gate green (CI + code-review); PR merge-ready
- [ ] Version computed at land from `minor` bump on `0.3.11` (`0.4.0`); tag stamped post-merge only

---

## Open Questions

- **OQ1 — IKP wiki repo name in the registry.** The registry uses `rvsrvs/InductiveKeyPaths`
  (plural, matching the current wiki origin `git@github.com:rvsrvs/InductiveKeyPaths.git`). If the
  canonical project repo is singular elsewhere, confirm the wiki repo slug during Phase 1 before
  the registry is committed.
- **OQ2 — Forest map page vs. `People` placement on Brain.** The design places `People` on Brain
  as cross-cutting; confirm during Phase 1 whether any other current namespace page is genuinely
  cross-cutting (belongs on Brain) rather than topic-owned.
- **OQ3 — Stub excerpt caching.** The design allows an optional cached excerpt in each stub body.
  Decide in Phase 4 whether to cache excerpts (freshness cost) or link-only (simpler); default is
  link-only unless a query use-case needs the excerpt.
