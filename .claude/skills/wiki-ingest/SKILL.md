---
name: wiki-ingest
description: This skill should be used when asked to ingest, add, capture, or file a source — a URL, file, or note — into the project wiki, or to import existing notes into it.
---

# Wiki Ingest

The content-in operation of the `wiki-*` suite: take a source (a URL, a file, or a
note) and distribute its knowledge across wiki pages, maintaining cross-references
and hub routing lines so the new knowledge is findable. All page schema, routing,
and format rules live in [`wiki-standards`](../wiki-standards/SKILL.md) — this skill
navigates there rather than restating them.

Obsidian vault (authoring) + GitHub wiki (publishing) only; no Logseq.

## Preservation

The wiki preserves every piece of knowledge it gathers — nothing is ever deleted,
and ingest **never overwrites** an existing content block; it only appends. The
canonical statement of the invariant lives once in
[`wiki-standards`](../wiki-standards/SKILL.md).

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

## Ingest (single source)

Five phases, at map altitude. Format details are in the `wiki-standards`
references named at each step.

### Phase 1 — Analyze

- Identify the source type: URL → delegate the fetch to
  [`obsidian-defuddle`](../obsidian-defuddle/SKILL.md); file path → read it; raw
  text → parse it directly.
- Extract entities, facts, relationships, dates, and decisions.
- Assign a page `type` and namespace per
  [`wiki-standards/references/schema.md`](../wiki-standards/references/schema.md)
  (5 types, 8 namespaces).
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
  [`obsidian-markdown`](../obsidian-markdown/SKILL.md).
- **Update** existing pages by **appending** new facts as new blocks — never
  overwrite existing content. Set the `updated` frontmatter date on every modified
  page; never touch `created`.
- **Set the hub routing line** for every created or updated active page in its
  namespace hub's `### Index`, in the exact format from
  [`hub-index-routing.md`](../wiki-standards/references/hub-index-routing.md)
  (`[[NS/Page]] -- description #tags`). A new page appends a line; a refocused page
  refreshes its description. A page with no routing line is unroutable.
- **Add `[[cross-references]]`** between all affected pages (every page needs ≥ 1).

### Phase 4 — Quality gate

Confirm before reporting:

- Every new page has its type's required properties.
- Every affected page has ≥ 1 `[[cross-reference]]`.
- Every new/updated active page has a routing line in its hub `### Index`.
- No credentials or secrets landed in wiki content.
- Page-touch count is sane (warn if < 5 or > 20 touches for one ingest).

### Phase 5 — Report and sync

- Summarize pages created, pages updated, and cross-references added; list any
  warnings or skipped items.
- If nested pages were added or moved, finish by running the slug-sync step so the
  GitHub-wiki URLs resolve — invoke
  [`wiki-maintenance`](../wiki-maintenance/SKILL.md) (which owns
  `sync-github-wiki-slugs.sh`). Never hand-copy to the wiki repo or build a bespoke
  publish; the folder→slug mechanics are in
  [`github-wiki.md`](../wiki-standards/references/github-wiki.md).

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
4. **Verify** — run `wiki-lint` over the imported set, report pages imported and
   issues found, then run the Phase-5 slug-sync.

Everything else — page types, routing-line format, cross-reference rules, GitHub
slug flattening — is defined once in
[`wiki-standards`](../wiki-standards/SKILL.md) and its references; consult them
rather than re-deriving.
