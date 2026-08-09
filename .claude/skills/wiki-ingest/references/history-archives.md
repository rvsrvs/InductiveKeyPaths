# History archives — export dumps and leaf cards

How to ingest **raw process archives** (git-bug exports, plan dumps, design-spec
bundles) into the `History` namespace without bloating hubs or Home, and without
publishing multi-hundred-KB dumps as GitHub wiki pages.

## When this applies

- A bulk export file (e.g. `closed-bugs-archive-YYYY-MM-DD.md` from git-bug)
- Future: landed-plan tarballs / multi-plan dumps; design-spec packs

Use this path instead of dumping thousands of routing lines onto
`History/_index` or listing every leaf on `Home`.

## Layout (Bugs example)

```text
History/_index.md                              # 3 collections only
History/Bugs/_index.md                         # months only (+ optional ## Sources)
History/Bugs/Sources/_index.md                 # export batches only (small; may publish)
History/Bugs/Sources/YYYY-MM-DD-git-bug-export.md   # full raw dump — VAULT ONLY
History/Bugs/YYYY-MM.md                        # month index → leaves
History/Bugs/YYYY-MM/YYYY-MM-DD-shortid.md              # normalized leaf card
```

Same shape for `History/Plans/` and `History/Specifications/` when those
exports arrive (`…-plan-export.md`, `…-spec-export.md`).

## Vault-only vs GitHub wiki

| Artifact | In vault git / Obsidian | GitHub wiki `/wiki/…` page |
| --- | --- | --- |
| Normalized leaves, month pages, hubs | Yes | Yes (slug-sync) |
| `Sources/_index.md` (catalog) | Yes | Yes (small index) |
| **Raw export dumps** (`Sources/*-export.md`) | **Yes — required** | **No** |

Raw dumps are **Obsidian + git preservation only**:

1. Keep them under `History/<Collection>/Sources/` in the vault repo so they are
   versioned and greppable.
2. Do **not** generate root hyphen aliases for them. `sync-github-wiki-slugs.sh`
   **skips** every path matching `History/*/Sources/*` except
   `History/*/Sources/_index.md`.
3. Set frontmatter `github-wiki: false` on each dump page (documentation + future
   tooling; path skip is the enforcement).
4. Do **not** link dumps with dual-safe `[[History-Bugs-Sources-…]]` targets that
   imply a GitHub page. Prefer nested wikilinks or a path callout (see leaf
   template below).
5. Never “fix” the dump into a published leaf or paste the full body onto Home.

GitHub may still hold nested blobs if the whole vault branch is pushed to
`.wiki.git`; what we guarantee is **no browsable oversized wiki page** and no
slug pollution. The durable authoring surface for dumps is Obsidian + this repo.

## Procedure

### 1. File the raw dump (always)

1. Move/copy the export under `History/<Collection>/Sources/`.
2. Name: `YYYY-MM-DD-<kind>-export.md` (e.g. `2026-08-07-git-bug-export.md`).
3. Wrap with frontmatter:

   ```yaml
   type: knowledge
   domain: ops
   tags: [history/bug, history/source, source/git-bug]
   confidence: high
   github-wiki: false    # vault/Obsidian only — not a /wiki page
   created: YYYY-MM-DD
   updated: YYYY-MM-DD
   ```

4. Short metadata table (export date, count, origin) **above** the raw body.
5. Do **not** hand-edit the raw body; a new store export → **new** Sources page.
6. Add a line on `History/<Collection>/Sources/_index.md` (newest first).
7. Link from the collection hub under `## Sources` (point at the nested path /
   Sources index — not a GitHub slug for the dump body).

**Never** leave the dump at the vault root (`closed-bugs-archive-….md`).

### 2. Optionally split leaves (cards)

Normalized cards are optional for full coverage; the Sources dump is the
preservation guarantee (vault-only).

For each leaf (or for a sample set first):

| Field | Convention |
| --- | --- |
| Path | `History/Bugs/YYYY-MM/YYYY-MM-DD-shortid.md` (opened-date month) |
| `type` | `feedback` (bugs) / `knowledge` or `project` (plans) as appropriate |
| Tags | `history/bug`, `area/*`, `class/*`, `source/git-bug` |
| Aliases | short id, full GitHub slug for the **leaf**, prior slugs if renamed |

Body template (bugs) — **Source** block:

```markdown
## Source

- Export dump (vault/Obsidian only, not a GitHub wiki page):
  [[History/Bugs/Sources/YYYY-MM-DD-git-bug-export|git-bug export YYYY-MM-DD]]
- Full hash: `…`
- Spine: [[History-_index|History]] · [[History-Bugs-_index|Bugs]] ·
  [[History-Bugs-Sources-_index|Sources]]
```

**Required:** every leaf links to the **Sources** export note it was split from.
Use a **nested** wikilink (`History/Bugs/Sources/…`) so Obsidian resolves without
a root slug; do not invent `[[History-Bugs-Sources-…-export]]` as a GitHub dual
target for dumps.

### 3. Month + collection indexes

1. Ensure `History/Bugs/YYYY-MM.md` lists new leaves (routing lines).
2. Ensure `History/Bugs/_index` lists the month (not the leaf).
3. Never add leaves to `History/_index` or `Home.md`.

### 4. Gate and hide

- Markdown-gate **normalized** pages and indexes.
- **Skip** prose/markdown-gate of multi-hundred-KB export bodies (do not “fix”
  raw dump prose).
- Slug-sync will **not** create root aliases for dump files; still run sync +
  **hide** after nested leaf/hub changes so Explorer stays clean.

## Full corpus vs scaffold

| Mode | Sources dump (vault-only) | Leaves (publishable) |
| --- | --- | --- |
| Scaffold / dual-surface review | Required | Few sample cards |
| Full closed-bug ingest | Required (same or new export) | All records as leaves + month pages |
| Audit only | Required | None — L3/search the export in Obsidian |

## Query tips

- Pattern mining across cards: month pages + leaf tags (`class/*`, `area/*`).
- Recover uncarded or full threads: open the vault Sources export in Obsidian;
  search short id or 64-char hash (not available as a GitHub wiki page).
