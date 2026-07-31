# Design — Wiki Federation: Brain Hub + TypeTheory & Tooling Topic Wikis

> **Status:** design (brainstorm output) — pending review, then `plan-create`
> **Date:** 2026-07-29 (revised 2026-07-29 — split TypeTheory from Tooling; Brain becomes the hub)
> **Author:** Van Simmons (brainstormed with Claude)
> **Release (anticipated):** minor — new tooling + repo topology, no library change

---

## 1. Background & motivation

Two sections of this project are candidates for extraction into reusable, cross-project
infrastructure:

1. The **`.claude/` tooling** (skills / workflows / scripts) — a general, self-improving kit.
2. The **wiki** — the accumulating research knowledge base (the "Karpathy brain").

This spec covers **only the wiki**, reprioritized to be the first plan. The `.claude/` kit
extraction is designed at a high level here for context but is **deferred** to later plans.

Today the wiki is a single Obsidian vault at repo-root `/wiki/` (gitignored), published to the
InductiveKeyPath GitHub wiki (`<repo>.wiki.git`) via `push-wiki.sh`, with nested namespaces
(`Optics/`, `Content/`, `TypeTheory/`, `Learning/`, `Reference/`, `Tooling/`, `People/`) and a
hyphen-slug alias layer (`obsidian-github-slugs.sh` hide/restore, `sync-github-wiki-slugs.sh`).

The problem, sharpened on review: the current wiki **conflates two different concerns**.
This project is *about* **Type Theory**, but it is *used to prove out* **tooling techniques**
(the `.claude` skills/workflows/scripts). Those are different bodies of knowledge with different
audiences and lifecycles, and they should live in different wikis. General knowledge (of either
kind) is also currently **siloed** inside this one project's wiki and should be shared.

---

## 2. The larger design (context for this plan)

Two halves, one organizing principle — **code pins; knowledge flows** — realized as follows.

### 2a. Kit half (DESIGN SCAFFOLD — install deferred)

> **Status (2026-07-31):** In-repo design scaffold owned by plan
> `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills`. Canonical detail:
> `docs/specs/2026-07-31-claude-kit-half-design.md`. Machine-wide install, `skill promote`
> **implementation**, full skill-set coalescing, and user-based migration remain **deferred**
> (handoff inventory in that doc). Project-local `.claude/` stays authoritative until a later
> install plan revises standing law.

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
  `/plan create|review|implement|archive|brainstorm|lifecycle`). One WHEN description per set.
  **Full coalesce deferred** (scaffold/mark only this land).
- **Promotion (third transform axis):** `skill-review` (detect general-enough) → **`skill promote`**
  (project → `~/.claude`, generalizing project vocabulary into the config interface as it lifts) →
  kit review. Vocabulary extraction is incremental at promotion time, not a big-bang pass.
  **`skill promote` is docs/spec only this land** — implement later.
- **Enabling interface:** generic kit skills read project vocabulary (namespaces, reference docs,
  acceptance-criteria preference, numbering specifics) from a **`PROJECT.md`-driven config**.

### 2b. Brain half — FEDERATION with a hub (this plan)

Superseding the earlier "one global vault + per-project bidirectional projections" model (which
required a painful 3-way reconcile), the brain is a **federation of independently-versioned wiki
projects** organized around a **hub**:

- **`Brain` (hub)** — a GitHub wiki of a `Brain` repo that *knows the forest*: it holds the
  machine-readable forest **registry**, a human-readable forest **index/map**, and cross-cutting
  pages (e.g. `People`). It is a hub, not a topic dumping ground.
- **Topic wikis** hang off the hub — starting with **`TypeTheory`** (the subject) and **`Tooling`**
  (the technique). The forest grows more leaves over time.
- **Project wikis** (e.g. the **IKP** wiki) hold only project-specific content and **link into**
  the topic wikis.
- Each wiki is **authoritative for its own content** and edited where it lives — **no projection,
  no reconcile.** The cross-cutting mechanism is **cross-wiki link resolution** (author-time +
  publish-time) plus **cross-wiki link-integrity checking**.

**Per-domain alignment of the organizing principle.** `TypeTheory` is the project's *subject*;
`Tooling` is the *technique* and is the **knowledge companion to the `.claude` kit** — the
*knowledge-flows* mirror of the *code-pins* kit. When the kit becomes its own `~/.claude` repo,
`Tooling.wiki` is its paired knowledge base (they travel together in spirit; a later plan may make
`Tooling` the kit repo's own wiki). Thus: kit code ↔ Tooling knowledge; project ↔ its own wiki;
subject ↔ TypeTheory.

> Note on submodules: dismissed for the *live self-improving kit* (pinned + detached HEAD fights
> liveness), but a legitimate tool for *embedding pinned read-only content*. Not used here because
> the wikis are GitHub wikis (see §4) and the resolver approach needs no embedding.

### 2c. Sequence

1. **Plan #1 — Brain hub + TypeTheory + Tooling wikis + four-way vault split + resolver** *(landed
   as `2026-07-30-wiki-federation-split-design` / **0.3.21**)*
2. Forest fan-out (further topic wikis as they arise) — still open
3. Kit half: two-layer `~/.claude` + coalescing + `skill promote` (Tooling wiki pairs with it)
   - **Design scaffold** for layout + promote **spec** + deferred coalesce: plan
     `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills` →
     `docs/specs/2026-07-31-claude-kit-half-design.md`
   - **Install / promote implement / full coalesce / user-based migration:** later plan(s)
     (handoff inventory in the kit-half design doc)
4. Same plan product track: **forest-ingest hardening** (pure classifier + staging write path) —
   contracts in `docs/specs/2026-07-31-forest-ingest-contracts.md`

---

## 3. Goals & non-goals (Plan #1)

### Goals

- Stand up three new GitHub-wiki projects: **Brain** (hub), **TypeTheory**, and **Tooling**.
- **Split** the current IKP wiki four ways — TypeTheory / Tooling / Brain / IKP — by *concern*.
- Establish **cross-wiki link resolution** across all forest members that works in **both**
  Obsidian (authoring) and GitHub (published).
- Extend the `wiki-*` tooling to be forest-aware, including cross-wiki link-integrity linting.
- Preserve git history for migrated pages where feasible.

### Non-goals (deferred)

- The `.claude/` kit extraction, coalescing, and `skill promote` (§2a).
- Making `Tooling` the kit repo's own wiki (the convergence is designed-for but deferred).
- Further topic wikis beyond TypeTheory and Tooling (later forest fan-out).
- Any bidirectional projection/reconcile machinery (eliminated by federation).

---

## 4. Decisions log (resolved during brainstorm)

| # | Decision | Choice | Rationale |
|---|---|---|---|
| D1 | Brain-half model | **Federation** (linked wiki repos), not projection | Each wiki authoritative for its own content; eliminates 3-way reconcile |
| D2 | Cross-wiki link resolution | **Neutral syntax + resolver + local stubs** | Most portable across the whole forest; reuses existing slug/alias tooling |
| D3 | Wiki form | **GitHub wiki of a repo** (per wiki) | Consistent with IKP's existing wiki shape, slug machinery, and `wiki-*` tooling |
| D4 | ~~Forest scope = Brain only~~ | **SUPERSEDED by D6/D7** | The Type-Theory-vs-Tooling seam made a single Brain wrong from the start |
| D5 | Prioritization | Wiki **before** the kit half | User priority; also the lower-risk half once reconcile is gone |
| D6 | Brain's role | **Forest hub** (registry + index/map + cross-cutting) | The hub *knows its children*; topic content lives in topic wikis |
| D7 | Plan #1 scope | **Hub + TypeTheory + Tooling, split the vault four ways now** | Most complete first step; the forest is genuinely federated from day one |
| D8 | Tooling ↔ kit | **Tooling wiki is the kit's knowledge companion** | Per-domain "code pins / knowledge flows"; convergence with the kit repo designed-for, deferred |

---

## 5. Cross-wiki link resolution — concrete mechanism

The practical realization of D2 (no Obsidian plugin required): **reserved top-level prefixes
backed by a generated stub tree.**

### 5a. Authoring syntax

Cross-wiki links are ordinary wikilinks whose top-level segment is a **registered wiki name**:

```text
[[TypeTheory/Optics/Yoneda]]
[[Tooling/Skills/VerificationLoops]]
[[Brain/People/Some-Person]]
```

The top segment (`TypeTheory/`, `Tooling/`, `Brain/`) is a registered wiki, not a real content
folder. Same-wiki links keep normal behavior.

### 5b. Registry (owned by the hub)

`wiki-forest.json` lives in the **Brain repo root** (machine-readable; the hub owns it); the
human-readable forest map is a page in the **Brain wiki**. It maps each wiki name → its GitHub
wiki base URL + slug style:

```json
{
  "Brain":      { "url": "https://github.com/<you>/Brain/wiki",      "slugStyle": "hyphen" },
  "TypeTheory": { "url": "https://github.com/<you>/TypeTheory/wiki", "slugStyle": "hyphen" },
  "Tooling":    { "url": "https://github.com/<you>/Tooling/wiki",    "slugStyle": "hyphen" },
  "IKP":        { "url": "https://github.com/<you>/InductiveKeyPaths/wiki", "slugStyle": "hyphen" }
}
```

Each member wiki references the registry from Brain to resolve links.

### 5c. Local stubs (Obsidian side)

`wiki-forest-sync.sh`, for **each registered prefix a vault links into**:

1. pulls that wiki's `*.wiki.git` and lists its pages (the target's page index),
2. generates a stub note per page under `<Prefix>/…` in the local vault,
3. hides the stub tree from the Obsidian file explorer — **the same hide/restore pattern as the
   existing `obsidian-github-slugs.sh` alias layer.**

Each stub body links to the live GitHub page (+ optional cached excerpt). Obsidian then resolves
`[[TypeTheory/Optics/Yoneda]]` to a real stub → graph, backlinks, and preview work. Stubs are
regenerable and gitignored.

### 5d. Publish-time rewrite

`push-wiki.sh` gains a pass that recognizes registered-prefix wikilinks (`TypeTheory/…`,
`Tooling/…`, `Brain/…`), looks each up in the registry, computes the target GitHub slug via the
**existing** nested→hyphen-slug function, and rewrites to a Markdown URL link:

```text
[[TypeTheory/Optics/Yoneda]]  →  [Yoneda](https://github.com/<you>/TypeTheory/wiki/Optics-Yoneda)
```

Same-wiki `[[links]]` are untouched.

### 5e. Integrity

`wiki-lint` gains a cross-wiki check: every registered-prefix link must resolve against that
wiki's page index from the registry. A dangling cross-wiki link is a lint failure — the forest's
referential-integrity guard.

**Summary:** the mechanism is three small extensions to tools already in use (sync/hide, slug
rewrite, lint) + one registry file owned by the hub — not a new subsystem. Adding TypeTheory and
Tooling as separate wikis is just more registry entries and more reserved prefixes.

---

## 6. Classification — four-way routing by concern (supersedes the earlier §6)

Route the seven current namespaces to four destinations, splitting a namespace where it mixes
concerns. The per-page pass is implementation work (assisted by `wiki-query`/`wiki-lint`); this is
the default routing to refine:

| Namespace | Destination |
|---|---|
| `TypeTheory/` | **TypeTheory** |
| `Optics/` | **TypeTheory** (general theory) · IKP-specific design/impl notes → **IKP** |
| `Tooling/` | **Tooling** |
| `Reference/`, `Content/` | **split by concern** — theory refs → TypeTheory; tooling refs → Tooling |
| `Learning/` | **split** — theory → TypeTheory; technique → Tooling; project-specific → IKP |
| `People/` | **Brain** (cross-cutting) |

The two-concern split of `Reference/`, `Content/`, and `Learning/` is where the judgment cost lies.

---

## 7. Phase sketch (for `plan-create` to formalize)

0. **Housekeeping** — leftover changes; confirm map/tooling baseline (includes the `slot2` map
   entry added earlier).
1. **Classify** every page across the four destinations per §6; produce the concrete page-level
   mapping (the judgment-heavy pass).
2. **Provision** three new GitHub repos (Brain, TypeTheory, Tooling) with wikis enabled — an
   explicit precondition (`gh repo create` + enable-wiki).
3. **Migrate** general content out of the IKP wiki into TypeTheory / Tooling / Brain,
   **preserving git history** (subtree / filter split per target).
4. **Registry + resolver** — `wiki-forest.json` in the Brain repo; `wiki-forest-sync.sh`
   (multi-prefix stub trees) + `push-wiki.sh` multi-prefix rewrite; rewrite existing
   cross-references to the reserved-prefix form.
5. **Forest-aware `wiki-*`** — `wiki-ingest` routes a source to the correct wiki by concern;
   `wiki-query` spans the forest; `wiki-lint` cross-wiki integrity (§5e).
6. **Verify & publish** — all four wikis published; links resolve in Obsidian (via stubs) **and**
   on GitHub (via rewrite); `wiki-lint` clean.

---

## 8. Risks & open items

- **Bigger up-front migration** — four-way split across three new repos (chosen: the
  complete-first-step path). The two-concern split of `Reference/Content/Learning` is the main
  judgment cost.
- **History-preserving split** (Phase 3) is the trickiest mechanic — `git subtree split` or
  `git filter-repo` per target; verify page history survives into each new wiki.
- **Repo provisioning** — creating three GitHub repos and enabling their wikis is a one-time
  manual/`gh` step; an explicit Phase 2 precondition.
- **Tooling↔kit convergence** is intentional but deferred — for now Tooling is its own `Tooling`
  repo wiki; the registry entry is designed so making it the kit repo's own wiki later is
  mechanical.
- **Stub visibility/regeneration** — confirm the multi-prefix hide mechanism composes with the
  existing alias hide/restore without double-hiding or churn.
- **Optics / cross-concern judgment** — the general-vs-project (Optics) and theory-vs-technique
  (Reference/Content/Learning) boundaries need per-page calls; budget review time in Phase 1.

---

## 9. Acceptance criteria

- Three repos exist — **Brain**, **TypeTheory**, **Tooling** — each with a populated GitHub wiki:
  Brain holds the registry + forest map + cross-cutting pages; TypeTheory and Tooling hold the
  migrated subject/technique content respectively.
- The IKP wiki no longer contains the migrated general pages; project-specific pages remain and
  link into the topic wikis.
- At least one real cross-wiki link (e.g. `[[TypeTheory/…]]` and `[[Tooling/…]]` from an IKP page):
  resolves to a stub in Obsidian, and renders as a working GitHub URL in the published wiki.
- `wiki-lint` reports zero dangling cross-wiki links and is wired into the wiki publish path.
- `wiki-forest.json` (in the Brain repo), `wiki-forest-sync.sh`, and the multi-prefix
  `push-wiki.sh` rewrite pass are committed and documented.
