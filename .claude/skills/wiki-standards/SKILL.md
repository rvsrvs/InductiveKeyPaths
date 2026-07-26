---
description: "Check wiki pages for naming, frontmatter, link, and tag convention violations. Use when creating or reviewing any .md page in the wiki vault."
---

# Wiki Standards

## Page naming
- Title Case for navigable pages (e.g. `HistoryOfProtocols.md`)
- kebab-case for attachment files (e.g. `diagram-lens-prism.png`)
- **Namespaces = folders** for Obsidian (`Optics/Profunctor-Optics.md`, `Content/…`)
- **GitHub wiki URLs** flatten folders with hyphens: `/wiki/Optics-Profunctor-Optics`
  maps to a **root** file `Optics-Profunctor-Optics.md`. Nested files alone do **not**
  appear at that URL.
- **Rule:** Nested path is the source of truth. Root hyphen slugs are **generated** by
  `.claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh` (also run from
  skill `push-wiki.sh`). Do not hand-edit generated root aliases (first line is
  `<!-- github-wiki-slug-of: … -->`).
- After adding/moving nested pages, run **`/wiki-maintenance`** (sync or publish) before
  assuming GitHub links work. Full procedure: `.claude/skills/wiki-maintenance/SKILL.md`.

## Frontmatter
Required: `tags`, `created`. Optional: `aliases`. No other keys without explicit approval.

## Internal links
- `[[PageName]]` for same-vault pages
- `[[PageName|display text]]` for aliased display
- Bare markdown links (`[text](url)`) only for external URLs

## Tag taxonomy
Hierarchical with `/` separator. All lowercase.
Examples: `optics/lens`, `theory/category-theory`, `swift/generics`.

## Header conventions
- Single H1 per page, matching the filename (without `.md`)
- H2+ for sections; no skipping levels

## Cross-referencing
Prefer `[[wikilinks]]` over bare markdown links for all internal pages.
Every new page must be linked from at least one existing page.

## Scope
All `.md` files in the wiki vault. Shell scripts (`wiki-maintenance` scripts / wrappers)
and config files exempt. Delegates Obsidian-specific mechanics (backlinks, embeds, canvas)
to `/obsidian-markdown`.
