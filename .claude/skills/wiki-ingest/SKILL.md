---
name: wiki-ingest
description: This skill should be used when asked to ingest, add, capture, or file a source — a URL, file, or note — into the project wiki or forest (route by concern via wiki-forest registry), or to import existing notes into it.
metadata:
  tier: pack
  pack: knowledge
  invocation: explicit
---

# Wiki Ingest

The content-in operation of the `wiki-*` suite: take a source (a URL, a file, or a
note) and distribute its knowledge across wiki pages, maintaining cross-references
and hub routing lines so the new knowledge is findable. All page schema, routing,
and format rules live in [`knowledge:wiki-standards`](../wiki-standards/SKILL.md) — this skill
navigates there rather than restating them.

Obsidian vault (authoring) + GitHub wiki (publishing) only; no Logseq.

## Preservation

The wiki preserves every piece of knowledge it gathers — nothing is ever deleted,
and ingest **never overwrites** an existing content block; it only appends. The
canonical statement of the invariant lives once in
[`knowledge:wiki-standards`](../wiki-standards/SKILL.md).

## L1/L2 routing (where knowledge lands)

Before writing to the wiki, classify the knowledge (decision D4):

- **Dangerous-if-wrong** — a quick rule, gotcha, identity fact, or credential that
  Claude must know *every* session → route to the existing `MEMORY.md` file-memory
  (L1), **not** the wiki. This project already has that memory system; do not build
  a second store. Credentials in particular must never enter the wiki (it is
  git-tracked).
- **Inconvenient-if-wrong** — projects, workflows, research, deep reusable
  knowledge → the wiki (L2).

The test: *"Would a mistake without this knowledge be dangerous or embarrassing?
→ L1. Merely inconvenient? → L2."*

## Forest routing (when a wiki-forest registry is present)

If `.claude/wiki-forest/wiki-forest.json` exists (refreshed by
`wiki-forest-sync.sh`), classify the ingest **destination wiki** by concern before
choosing a vault namespace:

| Concern | Destination wiki |
|---|---|
| Subject / type theory / optics theory | **TypeTheory** |
| Technique / skills / agent harness / tooling | **Tooling** |
| Cross-cutting people / hub | **Brain** |
| Project-specific IKP design/impl | **IKP** (local vault) |

Ambiguous sources → flag for review (do not guess). Cross-wiki links use reserved
prefixes (`[[TypeTheory/…]]`, `[[Tooling/…]]`, `[[Brain/…]]`, `[[IKP/…]]`).

## Ingest (single source)

Five phases, at map altitude. Format details are in the `knowledge:wiki-standards`
references named at each step.

### Phase 1 — Analyze

- Identify the source type: URL → delegate the fetch to
  [`knowledge:obsidian-defuddle`](../obsidian-defuddle/SKILL.md); file path → read it; raw
  text → parse it directly.
- Extract entities, facts, relationships, dates, and decisions.
- Assign forest destination (above) then a page `type` and namespace per
  [`wiki-standards/references/schema.md`](../wiki-standards/references/schema.md)
  (5 types, **7 vault namespaces**: Optics, TypeTheory, Content, People,
  Learning, Reference, Tooling). Never create knowledge pages at the vault root.
- **History bulk exports** (git-bug dumps, plan/spec packs): follow
  [references/history-archives.md](references/history-archives.md) — file the
  raw dump under `History/<Collection>/Sources/` first, then optionally split
  leaves. Every leaf must link back to its Sources export page.
- Run the L1/L2 routing test above; stop here for anything that belongs in
  `MEMORY.md`.

### Phase 2 — Scan

- Determine target pages from the namespace and topic; check whether each already
  exists in the vault.
- Read the existing target pages and their namespace `hub` so you know what to
  append to and where the routing line goes.
- Identify pages to create, pages to update, and cross-references to add.

### Phase 3 — Page operations

- **Create** new pages with every required property for their `type` (per
  [schema.md](../wiki-standards/references/schema.md)) and Obsidian syntax per
  [`knowledge:obsidian-markdown`](../obsidian-markdown/SKILL.md).
- **Update** existing pages by **appending** new facts as new blocks — never
  overwrite existing content. Set the `updated` frontmatter date on every modified
  page; never touch `created`.
- **Set the hub routing line** for every created or updated active page in its
  namespace hub's `### Index`, in the exact format from
  [`hub-index-routing.md`](../wiki-standards/references/hub-index-routing.md)
  (`[[NS/Page]] -- description #tags`). A new page appends a line; a refocused page
  refreshes its description. A page with no routing line is unroutable.
- **`Home.md` is spine-only.** Do not add leaf pages to Home. Link new knowledge
  from the **namespace hub** only. Touch Home only when introducing a **new
  namespace hub** (one row) or updating the short active-research line. GitHub
  wiki will not reliably render a bloated Home — see
  [`github-wiki.md`](../wiki-standards/references/github-wiki.md).
- **`History` is hierarchical.** Closed bugs → `History/Bugs/YYYY-MM/YYYY-MM-DD-shortid.md`;
  update that **month** page's index and ensure the month is listed on
  `History/Bugs/_index` (not on `History/_index`). Same for Plans and
  Specifications. Never add individual bug/plan/spec routing lines to the
  History spine or to a collection hub — months only above the leaf.
  **Raw export dumps** → `History/Bugs/Sources/YYYY-MM-DD-…-export.md` (see
  [references/history-archives.md](references/history-archives.md)); list them
  on Sources `_index` / collection `## Sources`, not as months.
- **Add `[[cross-references]]`** between all affected pages (every page needs ≥ 1).

### Phase 4 — Quality gate

Lint every changed markdown page before reporting. Pass the touched pages to the
shared markdown gate — markdownlint-cli2 `--fix` (structure, re-staged) then vale
error-level (prose); a blocking finding aborts the ingest. From vault root:

```bash
harness exec markdown-gate.sh <changed-page.md> [more.md …]
```

Then confirm:

- Every new page has its type's required properties.
- Every affected page has ≥ 1 `[[cross-reference]]`.
- Every new/updated active page has a routing line in its hub `### Index`.
- No credentials or secrets landed in wiki content.
- Page-touch count is sane (warn if < 5 or > 20 touches for one ingest).

For a vault-wide health check (all content, not just this ingest's pages), run
the report-only full pass — see [`knowledge:wiki-lint`](../wiki-lint/SKILL.md):

```bash
bash .claude/skills/wiki-lint/scripts/markdown-lint-all.sh
```

### Phase 5 — Report and sync

- Summarize pages created, pages updated, and cross-references added; list any
  warnings or skipped items.
- If nested pages were added, moved, or renamed, finish with **slug-sync then
  hide** so GitHub URLs can be published later while Obsidian File Explorer stays
  clean. Resolve `$WIKI_ROOT` first, then invoke from any worktree:

  ```bash
  source "$(harness exec --path lib/wiki-root.sh)"
  harness exec sync-github-wiki-slugs.sh
  # default: regenerates root aliases under $WIKI_ROOT, then hides them from the working tree
  ```

  Invoke [`knowledge:wiki-maintenance`](../wiki-maintenance/SKILL.md) to run
  `sync-github-wiki-slugs.sh`; never hand-copy aliases or invent a publish path. Folder→slug mechanics:
  [`github-wiki.md`](../wiki-standards/references/github-wiki.md).

- **Hard stop — File Explorer pollution:** after slug-sync, the vault root must
  **not** show generated `Namespace-Page.md` aliases (`Optics-…`, `History-…`,
  `Content-…`, `index.md`, …). Default sync already **hides** (delete +
  skip-worktree). If any remain (e.g. after a manual `--keep-slugs` or a
  forced rebuild), run:

  ```bash
  bash .claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh hide
  ```

  Leaving root aliases on disk after ingest is a **failed ingest**. CSS snippets
  are not a substitute. Dual-safe `[[NS-Page|Title]]` links resolve in Obsidian
  via nested frontmatter `aliases: [NS-Page]`, not via root files.
- **Publish is separate:** only when the user asks to push/publish, run
  `push-wiki.sh` (restore → sync `--keep-slugs` → commit → push → hide).
- Confirm no new knowledge `.md` at vault root (lint check `root-knowledge-page`).

## Batch import (import mode)

The former `import` operation is a batch mode of this skill — same five-phase
contract applied to many files at once, not a second workflow:

1. **Inventory** — scan the source directory for markdown files; classify each by
   type and map it to a namespace (per
   [schema.md](../wiki-standards/references/schema.md)).
2. **Classify** — for each file, run the L1/L2 routing test; only L2 material
   enters the wiki.
3. **Convert** — write each as a flat-markdown Obsidian page with required
   properties and `[[cross-references]]`; create the namespace `hub` pages first,
   then the content pages, then set each hub `### Index` routing line.
4. **Verify** — run `knowledge:wiki-lint` over the imported set, report pages imported and
   issues found, then run the Phase-5 slug-sync (**including post-sync hide**).
   Confirm zero generated root `Namespace-*.md` aliases remain on disk before
   reporting done.

### History archive mode (git-bug / plan / spec dumps)

Specialized batch path for process archives — **not** theory Content pages:

1. **File the dump** under `History/<Bugs|Plans|Specifications>/Sources/` with
   frontmatter + metadata table and **`github-wiki: false`**; never leave it at
   vault root. Dumps are **Obsidian + vault git only** — not GitHub wiki pages
   (`sync-github-wiki-slugs.sh` skips `History/*/Sources/*` except
   `Sources/_index.md`).
2. **Link** from Sources `_index` and the collection hub `## Sources` using
   nested paths / Sources index (not dual-safe root slugs for dump bodies).
3. **Optionally** split leaves into `…/YYYY-MM/<id>.md` with month indexes; every
   leaf's `## Source` must wikilink the export **via nested path**.
4. **Gate** cards and indexes only; do not prose-lint multi-hundred-KB dumps.
5. **Slug-sync + hide** as in Phase 5 (dumps will not get root aliases).

Full procedure: [references/history-archives.md](references/history-archives.md).

Everything else — page types, routing-line format, cross-reference rules, GitHub
slug flattening — is defined once in
[`knowledge:wiki-standards`](../wiki-standards/SKILL.md) and its references; consult them
rather than re-deriving.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
