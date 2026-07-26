# GitHub Wiki Nuances

The wiki has two surfaces: the Obsidian vault (authoring) and the GitHub project
wiki (publishing). This doc captures every place GitHub's wiki differs from the
vault, so authored pages resolve to the right URLs after publishing.

## Two repositories

The GitHub wiki lives in a **separate** repository — `<repo>.wiki.git`, distinct
from the code repo. Publishing copies vault pages into it. Do not confuse it with
the main repo; the publish path (`wiki-maintenance`'s `push-wiki.sh`) handles the
sync — never hand-copy.

## Folder → hyphen-slug flattening

Obsidian uses folders (`Optics/Foo.md`). GitHub wiki URLs flatten the path with
hyphens:

```text
Optics/Foo.md   →   /wiki/Optics-Foo   →   root file Optics-Foo.md
```

- **Nested path is the source of truth.** A nested file alone does **not** appear
  at its `/wiki/Namespace-Page` URL.
- **Root hyphen slugs are generated**, never hand-authored. `slug_for` in
  `sync-github-wiki-slugs.sh` maps `NS/Page.md` → `NS-Page` (replace `/` with `-`,
  drop `.md`). The generated root file's first line is the marker
  `<!-- github-wiki-slug-of: NS/Page.md -->`; do not edit generated aliases.
- After adding or moving nested pages, run `wiki-maintenance` (sync or publish)
  before assuming GitHub links work.

## `[[wikilink]]` rendering — three contexts

The same `[[NS/Page]]` link renders differently depending on where it is viewed:

| Context | `[[NS/Page]]` resolves to |
|---|---|
| Obsidian vault | the nested file `NS/Page.md` (folder-aware) |
| GitHub wiki | the flattened page `/wiki/NS-Page` (must exist as a root slug) |
| Plain-repo markdown | **not rendered** — GitHub renders `[[…]]` only inside the wiki, not in normal repo `.md` files |

Author for the vault; rely on the slug-sync step to make GitHub-wiki links
resolve. Do not use `[[…]]` in ordinary repo docs — use standard markdown links.

## Special pages

GitHub wiki recognizes three reserved root pages:

- `Home.md` — the wiki landing page (`/wiki`).
- `_Sidebar.md` — navigation shown on every wiki page.
- `_Footer.md` — footer shown on every wiki page.

These are GitHub-wiki-only conventions; they have no Obsidian counterpart and are
managed at the root, not under a namespace folder.

## Slug-collision handling

Because flattening replaces `/` with `-`, two distinct nested paths can map to the
same root slug (e.g. `A/B-C.md` and `A/B/C.md` both flatten toward `A-B-C`). When
diagnosing a wrong or empty `/wiki/…` URL, prefer `sync-github-wiki-slugs.sh
--list` and search for the leaf name rather than assuming the slug is unique.
Resolve a genuine collision by renaming one nested page so its flattened slug is
distinct — the publish path links by slug, so a unique slug is required.

The full publish, sync, check, list, and diagnose procedures live in the
`wiki-maintenance` skill; this doc is the format reference it and the operation
skills navigate to.
