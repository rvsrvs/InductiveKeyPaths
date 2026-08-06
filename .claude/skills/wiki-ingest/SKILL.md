---
name: wiki-ingest
description: This skill should be used when asked to ingest, add, capture, or file a source — a URL, file, or note — into the project wiki or forest (route by concern via wiki-forest registry), or to import existing notes into it.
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

Five phases, at map altitude. Format details are in the `wiki-standards`
references named at each step.

### Phase 1 — Analyze

- Identify the source type: URL → delegate the fetch to
  [`obsidian-defuddle`](../obsidian-defuddle/SKILL.md); file path → read it; raw
  text → parse it directly.
- Extract entities, facts, relationships, dates, and decisions.
- Assign forest destination (above) then a page `type` and namespace per
  [`wiki-standards/references/schema.md`](../wiki-standards/references/schema.md)
  (5 types, **7 vault namespaces**: Optics, TypeTheory, Content, People,
  Learning, Reference, Tooling). Never create knowledge pages at the vault root.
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
- If nested pages were added, moved, or renamed, finish with **slug-sync then
  hide** so GitHub URLs can be published later while Obsidian File Explorer stays
  clean. Resolve `$WIKI_ROOT` first, then invoke from any worktree:

  ```bash
  REPO=$(git rev-parse --show-toplevel)
  source "$REPO/.claude/scripts/lib/wiki-root.sh"
  /opt/homebrew/bin/bash "$REPO/.claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh"
  # default: regenerates root aliases under $WIKI_ROOT, then hides them from the working tree
  ```

  Invoke [`wiki-maintenance`](../wiki-maintenance/SKILL.md) to run
  `sync-github-wiki-slugs.sh`; never hand-copy aliases or invent a publish path. Folder→slug mechanics:
  [`github-wiki.md`](../wiki-standards/references/github-wiki.md).

- **Do not leave generated root `Namespace-Page.md` files on disk** after a
  non-publish ingest. The sync script hides them by default (`skip-worktree` +
  delete from WT). They remain in git for the next `push-wiki.sh`.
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
4. **Verify** — run `wiki-lint` over the imported set, report pages imported and
   issues found, then run the Phase-5 slug-sync (**including post-sync hide**).

Everything else — page types, routing-line format, cross-reference rules, GitHub
slug flattening — is defined once in
[`wiki-standards`](../wiki-standards/SKILL.md) and its references; consult them
rather than re-deriving.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
