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
- **Do not author knowledge pages at the vault root** to “help” GitHub. Short
  root names (`Lens.md`) and nested names (`Optics/Lens.md`) are two different
  layouts; pick nested for authoring so one slug-sync step serves GitHub. Meta
  exceptions at root: `Home` (root catalog), `index` (generated Home mirror),
  `log`.

## Root catalog: `Home` only (Obsidian + GitHub landing)

GitHub wiki **hard-requires** the landing page file to be named `Home.md`
(`/wiki` opens `Home`). Obsidian does **not** require `index.md`. This vault
**standardizes on `Home` for both surfaces** — Obsidian authors and opens
`Home.md` only.

| Role | File | Author? | In Obsidian File Explorer? |
| --- | --- | --- | --- |
| Root catalog | `Home.md` | Yes — single source of truth | Yes |
| Historical `[[index]]` / `/wiki/index` | `index.md` | No — **generated** full mirror of `Home` | No — hidden after slug-sync |

- Ingest / catalog updates edit **`Home.md` only**.
- New links: prefer `[[Home]]`. Historical `[[index]]` (e.g. in `log`) still
  resolves: on GitHub via the generated mirror; in Obsidian via
  `aliases: [index]` on `Home` once the mirror is hidden from the working tree.
- `sync-github-wiki-slugs.sh` regenerates `index.md` from `Home.md` (marker
  `<!-- github-wiki-mirror-of: Home.md -->`); `obsidian-github-slugs.sh hide`
  removes it from disk like other generated root files.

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

- `Home.md` — the wiki landing page (`/wiki`). **Also this vault’s root catalog**
  (shared convention with Obsidian — see [Root catalog: `Home` only](#root-catalog-home-only-obsidian--github-landing)).
- `_Sidebar.md` — navigation shown on every wiki page.
- `_Footer.md` — footer shown on every wiki page.

`Home` is authored like any other root meta page (full catalog content). Sidebar
and footer are GitHub-wiki-only chrome and stay at the root, not under a
namespace folder.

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
