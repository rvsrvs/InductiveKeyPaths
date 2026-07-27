---
name: wiki-standards
description: This skill should be used when creating or reviewing a wiki page, or when checking a wiki page's naming, frontmatter, links, tags, page type, or namespace placement.
---

# Wiki Standards

The substrate for the `wiki-*` suite: the wiki's page schema and shared format
specs live here, so `wiki-ingest`, `wiki-query`, and `wiki-lint` navigate to this
one skill rather than each restating conventions. Obsidian vault (authoring) +
GitHub wiki (publishing) only; no Logseq.

## Knowledge-preservation invariant (canonical)

**The wiki preserves every piece of knowledge it gathers — nothing is ever
deleted.** `prune` demotes a page's routing line from a hub's `### Index` into its
`### Archive`; the file, its content, and every incoming `[[link]]` stay in place,
greppable as an L3 fallback and re-promotable on the next query hit. No wiki
operation ever calls `rm` on a page. This is the single canonical statement of
the invariant — other skills and references point here.

## Format references

Detailed specs live under `references/` (single source of truth):

| Reference | Covers |
| --- | --- |
| [references/schema.md](references/schema.md) | The 5 page types × required properties, the 7 vault namespaces |
| [references/hub-index-routing.md](references/hub-index-routing.md) | Routing-line format + the two-stage query contract |
| [references/access-log.md](references/access-log.md) | The LRU access-log line format + parsing rules |
| [references/github-wiki.md](references/github-wiki.md) | Folder→slug flattening, the `.wiki.git` repo, `[[link]]` rendering, special pages, collisions |

## Page naming

- Title Case for navigable pages (`HistoryOfProtocols.md`).
- kebab-case for attachment files (`diagram-lens-prism.png`).
- **Namespaces = folders** (`Optics/Profunctor-Optics.md`). The 7 vault
  namespaces are listed in [references/schema.md](references/schema.md)
  (`Optics`, `TypeTheory`, `Content`, `People`, `Learning`, `Reference`,
  `Tooling`). Never author knowledge pages at the vault root.
- Prefer full wikilinks `[[Optics/Lens]]` (not bare `[[Lens]]`) so lint and
  GitHub flattening stay aligned. Optional frontmatter `aliases` for short names
  in Obsidian only.
- GitHub wiki URLs flatten folders with hyphens — the nested path is the source
  of truth; root slugs are generated. See
  [references/github-wiki.md](references/github-wiki.md).

## Frontmatter

Required: `tags`, `created`, and `type`. Optional: `aliases`. Type-specific
required properties (`status`, `updated`, `confidence`) are defined per page type
in [references/schema.md](references/schema.md). No other keys without explicit
approval.

## Internal links

- `[[PageName]]` for same-vault pages.
- `[[PageName|display text]]` for aliased display.
- Bare markdown links (`[text](url)`) only for external URLs.

Rendering differs across Obsidian, GitHub wiki, and plain-repo markdown — see
[references/github-wiki.md](references/github-wiki.md).

## Tag taxonomy

Hierarchical with `/` separator, all lowercase (`optics/lens`,
`theory/category-theory`, `swift/generics`).

## Header conventions

- Single H1 per page, matching the filename (without `.md`).
- H2+ for sections; no level skipping.
- `hub` pages additionally carry `### Index` and `### Archive` routing sections —
  see [references/hub-index-routing.md](references/hub-index-routing.md).

## Cross-referencing

Prefer `[[wikilinks]]` over bare markdown links for all internal pages. Every new
page must be linked from at least one existing page and carry a routing line in
its namespace hub's `### Index` (else it is unroutable — findable only via L3
grep).

## Scope

All `.md` files in the wiki vault. Shell scripts (`wiki-maintenance` scripts and
wrappers) and config files are exempt. Obsidian-specific mechanics (backlinks,
embeds, canvas) delegate to `obsidian-markdown`; publishing to the GitHub wiki
delegates to `wiki-maintenance`.
