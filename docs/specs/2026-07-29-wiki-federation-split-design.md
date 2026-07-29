# Design — Wiki Federation: Split IKP Wiki, Stand Up Brain, Resolve Cross-Wiki Links

> **Status:** design (brainstorm output) — pending review, then `plan-create`
> **Date:** 2026-07-29
> **Author:** Van Simmons (brainstormed with Claude)
> **Release (anticipated):** minor — new tooling + repo topology, no library change

---

## 1. Background & motivation

Two sections of this project are candidates for extraction into reusable, cross-project
infrastructure:

1. The **`.claude/` tooling** (skills / workflows / scripts) — a general, self-improving kit.
2. The **wiki** — the accumulating research knowledge base (the "Karpathy brain").

This spec covers **only the first, reprioritized plan**: the wiki. The `.claude/` kit
extraction is designed at a high level here for context but is **deferred** to later plans.

Today the wiki is a single Obsidian vault at repo-root `/wiki/` (gitignored), published to the
InductiveKeyPath GitHub wiki (`<repo>.wiki.git`) via `push-wiki.sh`, with nested namespaces
(`Optics/`, `Content/`, `TypeTheory/`, `Learning/`, `Reference/`, `Tooling/`, `People/`) and a
hyphen-slug alias layer (`obsidian-github-slugs.sh` hide/restore, `sync-github-wiki-slugs.sh`).

The problem: general knowledge (type theory, research) is currently **siloed** inside the
project's wiki. It should live in a shared knowledge base that many projects can reuse, while
project-specific pages stay with the project.

---

## 2. The larger design (context for this plan)

Two halves, one organizing principle — **code pins; knowledge flows** — realized as follows.

### 2a. Kit half (DEFERRED)

- **Distribution:** a general kit repo checked out at **`~/.claude`** (global-latest; updated by
  `git pull`) + a per-project **`<project>/.claude`** overlay. Claude Code natively merges both
  skill roots, so **no submodule / subtree / vendoring / overlay** is required. This consciously
  revises the prior "never `~/.claude`" preference — the *intent* (auditability) is preserved
  because the kit is its own git repo.
- **Trade-off accepted:** `~/.claude` is one version for all projects on the machine (no
  per-project pin). Acceptable because the kit is *authoring* tooling, not *build* tooling — the
  Swift product build/CI never touch it.
- **Skill-set coalescing:** ~51 skills collapse to ~22 "skill sets" — one skill, subcommands
  chosen by an **explicit arg** and dispatched by a **deterministic route script** (e.g.
  `/plan create|review|implement|archive|brainstorm|lifecycle`). One WHEN description per set
  (coarser auto-trigger, far fewer descriptions). Existing `route-verify` tests these dispatch
  contracts.
- **Promotion (third transform axis):** `skill-review` (detect general-enough) → **`skill promote`**
  (project → `~/.claude`, generalizing project vocabulary into the config interface as it lifts,
  landing either as a new subcommand of an existing set or a new unit — decided per promotion) →
  kit review (audit project-agnosticism). Vocabulary extraction is incremental at promotion time,
  not a big-bang pass.
- **Enabling interface:** generic kit skills read project vocabulary (namespaces, reference docs,
  acceptance-criteria preference, numbering specifics) from a **`PROJECT.md`-driven config**.

### 2b. Brain half — FEDERATION (this plan begins it)

Superseding the earlier "one global vault + per-project bidirectional projections" model (which
required a painful 3-way reconcile), the brain is a **federation of independently-versioned wiki
projects**:

- **`Brain`** plus, over time, a **forest of topic wikis** (TypeTheory, Swift, …).
- Each wiki is **authoritative for its own content** and edited where it lives — **no projection,
  no reconcile.**
- Projects hold their *own* project-specific wiki and **link into** the forest.
- The cross-cutting mechanism is **cross-wiki link resolution** (author-time + publish-time) plus
  **cross-wiki link-integrity checking**.

> Note on submodules: dismissed for the *live self-improving kit* (pinned + detached HEAD fights
> liveness), but a legitimate tool for *embedding pinned read-only content*. Not used in this
> plan because Brain is a GitHub wiki (see §4) and the resolver approach needs no embedding.

### 2c. Sequence

1. **Plan #1 — wiki split + Brain + resolver** *(this spec)*
2. Forest fan-out (separate topic wikis; registry migrates into Brain as the hub)
3. Kit half: two-layer `~/.claude` + coalescing + `skill promote`

---

## 3. Goals & non-goals (Plan #1)

### Goals

- Stand up a separate **Brain** knowledge base as the GitHub wiki of a new `Brain` repo.
- **Split** the current IKP wiki: general knowledge → Brain; project-specific → stays in IKP.
- Establish **IKP → Brain cross-wiki link resolution** that works in **both** Obsidian
  (authoring) and GitHub (published).
- Extend the `wiki-*` tooling to be forest-aware, including cross-wiki link-integrity linting.
- Preserve git history for migrated pages where feasible.

### Non-goals (deferred)

- The `.claude/` kit extraction, coalescing, and `skill promote` (§2a).
- Additional topic wikis beyond Brain (the forest fan-out). TypeTheory is a **namespace inside
  Brain** for now, not a separate wiki.
- Any bidirectional projection/reconcile machinery (eliminated by federation).

---

## 4. Decisions log (resolved during brainstorm)

| # | Decision | Choice | Rationale |
|---|---|---|---|
| D1 | Brain-half model | **Federation** (linked wiki repos), not projection | Each wiki authoritative for its own content; eliminates 3-way reconcile |
| D2 | Cross-wiki link resolution | **Neutral syntax + resolver + local stubs** | Most portable across the whole forest; reuses existing slug/alias tooling |
| D3 | Brain form | **GitHub wiki of a `Brain` repo** | Consistent with IKP's existing wiki shape, slug machinery, and `wiki-*` tooling |
| D4 | Forest scope for Plan #1 | **Brain only** (TypeTheory as a namespace) | Smallest first step; proves federation once; forest grows later |
| D5 | Prioritization | Wiki **before** the kit half | User priority; also the lower-risk half once reconcile is gone |

---

## 5. Cross-wiki link resolution — concrete mechanism

The practical realization of D2 (no Obsidian plugin required): **reserved top-level prefixes
backed by a generated stub tree.**

### 5a. Authoring syntax

Cross-wiki links are ordinary wikilinks whose top-level segment is a **registered wiki name**:

```text
[[Brain/TypeTheory/Yoneda]]
```

`Brain/` is a registered wiki, not a real content folder. Same-wiki links keep normal behavior.

### 5b. Registry

`wiki-forest.json` maps a wiki name → its GitHub wiki base URL + slug style:

```json
{
  "Brain": { "url": "https://github.com/<you>/Brain/wiki", "slugStyle": "hyphen" }
}
```

- **Starts** in the IKP wiki repo (Brain entry only).
- **Migrates to Brain** as the forest hub in a later plan (the root knows its children).

### 5c. Local stubs (Obsidian side)

`wiki-forest-sync.sh`:

1. pulls `Brain.wiki.git` and lists its pages (Brain's page index),
2. generates a stub note per page under `Brain/…` in the IKP vault,
3. hides the stub tree from the Obsidian file explorer — **the same hide/restore pattern as the
   existing `obsidian-github-slugs.sh` alias layer.**

Each stub body links to the live Brain GitHub page (+ optional cached excerpt). Obsidian now
resolves `[[Brain/TypeTheory/Yoneda]]` to a real stub → graph, backlinks, and preview work. Stubs
are regenerable and gitignored.

### 5d. Publish-time rewrite

`push-wiki.sh` gains a pass that recognizes registered-prefix wikilinks (`Brain/…`), looks up the
wiki in the registry, computes the target GitHub slug via the **existing** nested→hyphen-slug
function, and rewrites to a Markdown URL link:

```text
[[Brain/TypeTheory/Yoneda]]  →  [Yoneda](https://github.com/<you>/Brain/wiki/TypeTheory-Yoneda)
```

### 5e. Integrity

`wiki-lint` gains a cross-wiki check: every `Brain/…` link must resolve against Brain's page index
from the registry. A dangling cross-wiki link is a lint failure — the forest's referential-
integrity guard.

**Summary:** the "most machinery" option is three small extensions to tools already in use
(sync/hide, slug rewrite, lint) + one new registry file — not a new subsystem.

---

## 6. Namespace classification (proposed default)

The per-page pass is implementation work (assisted by `wiki-query`/`wiki-lint`); this is the
default routing to refine:

| Namespace | Destination | Note |
|---|---|---|
| `TypeTheory` | **Brain** | the motivating migration |
| `Reference`, `Content` | **Brain** | general research/sources (per-page check) |
| `People` | **Brain** | cross-project |
| `Optics` | **split** | general optics theory → Brain; IKP's design/impl notes → IKP |
| `Learning`, `Tooling` | **split** | general → Brain; project-specific → IKP |

---

## 7. Phase sketch (for `plan-create` to formalize)

0. **Housekeeping** — leftover changes; confirm map/tooling baseline (includes the `slot2` map
   entry added during this brainstorm).
1. **Classify** current namespaces → Brain vs IKP per §6; produce the concrete page-level mapping.
2. **Stand up Brain** repo + its GitHub wiki; migrate the general namespaces, **preserving git
   history** (subtree / filter split).
3. **Build the resolver** — `wiki-forest.json` (Brain entry) + `wiki-forest-sync.sh` (stub tree,
   hidden) + `push-wiki.sh` rewrite pass; rewrite existing cross-references to the reserved-prefix
   form.
4. **Forest-aware `wiki-*`** — `wiki-ingest` routes a source to the correct wiki; `wiki-query`
   spans the forest; `wiki-lint` cross-wiki integrity (§5e).
5. **Verify & publish** — both wikis published; links resolve in Obsidian (via stubs) **and** on
   GitHub (via rewrite); `wiki-lint` clean.

---

## 8. Risks & open items

- **History-preserving split** (Phase 2) is the trickiest mechanic — `git subtree split` or
  `git filter-repo` on the wiki repo; verify page history survives into Brain.
- **Registry home** — starts in IKP; the migration to Brain-as-hub is a later-plan concern, but
  design the registry path so that move is mechanical.
- **Stub visibility/regeneration** — confirm the hide mechanism composes with the existing alias
  hide/restore without double-hiding or churn.
- **Optics split judgment** — the general-vs-project boundary for `Optics/` needs a per-page call;
  budget review time in Phase 1.
- **`Brain` repo provisioning** — creating the GitHub repo + enabling its wiki is a one-time
  manual/`gh` step; note it as an explicit Phase 2 precondition.

---

## 9. Acceptance criteria

- A `Brain` repo exists with a populated GitHub wiki containing the migrated general namespaces.
- The IKP wiki no longer contains the migrated general pages; project-specific pages remain.
- At least one real `[[Brain/…]]` link in an IKP page: resolves to a stub in Obsidian, and
  renders as a working GitHub URL in the published IKP wiki.
- `wiki-lint` reports zero dangling cross-wiki links and is wired into the wiki publish path.
- `wiki-forest.json`, `wiki-forest-sync.sh`, and the `push-wiki.sh` rewrite pass are committed and
  documented.
