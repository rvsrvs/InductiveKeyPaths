---
name: wiki-ingest
description: This skill should be used when asked to ingest, add, capture, or file a source — a URL, file, or note — into the project wiki or forest (wiki-forest-classify.sh + wiki-forest-resolve-root.sh; live write if resolved, else staging; never clone a vault into the package worktree), or to import existing notes into it.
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

## Forest routing (classify + resolve write root)

**Contracts:**
[`2026-07-31-forest-ingest-contracts.md`](../../../docs/specs/2026-07-31-forest-ingest-contracts.md)
(write-root resolution supersedes the kit write-table / invent fallback from 0.3.22).

**Cache path (optional runtime aid):** `.claude/wiki-forest/wiki-forest.json`
(gitignored; install with `wiki-forest-sync.sh --cache-only`). Cache absence is a
**warn**, not a force to invent `$PKG/wiki`.

### Missing-cache sequence (D5)

If `.claude/wiki-forest/wiki-forest.json` is **absent**:

1. Run `wiki-forest-sync.sh --cache-only` **once** (best-effort).
2. **Warn** if the cache is still missing (routing stubs may be thinner).
3. **Continue** — always classify, always resolve, write live or stage.
4. **Never** invent `$PKG/wiki` because the cache was missing.

### Always classify + always resolve

1. Build a short concern summary (title + tags + optional namespace hint).
2. **Classify** (pure; no path I/O — do not re-encode the matrix only in prose):

   ```bash
   ROOT="$(git rev-parse --show-toplevel)"
   DEST="$(/opt/homebrew/bin/bash \
     "$ROOT/.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh" \
     --text "$SUMMARY" [--namespace "$NS"] [--tags "$TAGS"])"
   ```

3. **Resolve** the write root for `$DEST` (D2 env-only + D6 KEY=value):

   ```bash
   eval "$(/opt/homebrew/bin/bash \
     "$ROOT/.claude/skills/wiki-maintenance/scripts/wiki-forest-resolve-root.sh" \
     --dest "$DEST")"
   # STATUS=resolved|unresolved|review
   # MODE=live|staging|   (empty when review)
   # ROOT=<abs path or empty>
   ```

4. Honor `STATUS` / `MODE` / `ROOT` (contracts §4 / D6):

| STATUS | MODE | Action |
|---|---|---|
| `resolved` | `live` | Write under vault at `ROOT` (namespaces as usual) |
| `unresolved` | `staging` | Write under staging `ROOT` (`$PKG/.claude/wiki-forest/staging/<Dest>/`, including IKP); add provenance; **no agent push** |
| `review` | *(empty)* | **No page write** — report for human; stop page ops for this source |

Env keys (existing directory only): `WIKI_ROOT_IKP`, `WIKI_ROOT_TypeTheory`,
`WIKI_ROOT_Tooling`, `WIKI_ROOT_Brain`. For IKP only, existing `$PKG/wiki` is a
live fallback when env is unset. Mkdir of staging `ROOT` is **ingest’s job**
(resolver does not create dirs by default; may pass `--mkdir-staging` or `mkdir -p`).

Cross-wiki links use reserved prefixes (`[[TypeTheory/…]]`, `[[Tooling/…]]`,
`[[Brain/…]]`, `[[IKP/…]]`). Concern → destination examples (classifier is source of
truth): subject/type-theory → TypeTheory; skills/agent harness → Tooling; people/hub →
Brain; project IKP design/impl → IKP; ambiguous → REVIEW.

### Hard bans (ingest recovery — D3)

Do **not** attempt any of the following to “make ingest work”:

- `git clone …wiki.git` (or any clone) into the package worktree / `$PKG/wiki`
- `wiki-forest-preflight.sh` (any form) as ingest recovery
- `wiki-forest-sync.sh` **without** `--cache-only`
- Package-root `sync-github-wiki-slugs.sh` as a vault substitute when no live root
  is resolved

Write live if resolve returns `MODE=live`; otherwise stage. Foreign / sibling vaults
pointed at via `WIKI_ROOT_*` are valid live roots — still **no agent push** to foreign
remotes.

## Ingest (single source)

Five phases, at map altitude. Format details are in the `wiki-standards`
references named at each step.

### Phase 1 — Analyze

- Identify the source type: URL → delegate the fetch to
  [`obsidian-defuddle`](../obsidian-defuddle/SKILL.md); file path → read it; raw
  text → parse it directly.
- Extract entities, facts, relationships, dates, and decisions.
- Assign forest destination via `wiki-forest-classify.sh`, then resolve via
  `wiki-forest-resolve-root.sh` (Forest routing above). On `STATUS=review` stop
  before page ops. Then assign a page `type` and namespace per
  [`wiki-standards/references/schema.md`](../wiki-standards/references/schema.md)
  (5 types, **7 vault namespaces**: Optics, TypeTheory, Content, People,
  Learning, Reference, Tooling). Never create knowledge pages at the vault root
  of the chosen write target.
- Run the L1/L2 routing test above; stop here for anything that belongs in
  `MEMORY.md`.

### Phase 2 — Scan

- Determine target pages from the namespace and topic; check whether each already
  exists under the resolved write root (`ROOT` from resolve).
- Read the existing target pages and their namespace `hub` so you know what to
  append to and where the routing line goes.
- Identify pages to create, pages to update, and cross-references to add.

### Phase 3 — Page operations

Write root is exactly `ROOT` from resolve:

- `MODE=live` → write under the live vault at `ROOT`.
- `MODE=staging` → write under staging `ROOT` (create the directory if needed).
- `STATUS=review` → skip this phase for the source (no write).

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
- **Staging provenance:** when `MODE=staging`, include brief ingest provenance
  (source URL/path + date + destination) so maintainer publish can audit.

### Phase 4 — Quality gate

Confirm before reporting:

- Every new page has its type's required properties.
- Every affected page has ≥ 1 `[[cross-reference]]`.
- Every new/updated active page has a routing line in its hub `### Index`.
- No credentials or secrets landed in wiki content.
- Page-touch count is sane (warn if < 5 or > 20 touches for one ingest).
- Write path matched resolve (`MODE`/`ROOT`); no clone or forbidden recovery used.

### Phase 5 — Report and sync

- Summarize pages created, pages updated, and cross-references added; list any
  warnings or skipped items; report `DEST`, `STATUS`, `MODE`, and `ROOT`.
- **Slug-sync only when `MODE=live` and `ROOT` is set.** Run from the **resolved
  vault root** (or its wrappers), never from the package code tree as a fake vault:

  ```bash
  # Prefer vault-local wrappers when present:
  #   cd "$ROOT" && ./scripts/sync-github-wiki-slugs.sh
  # Or the package skill script with an explicit vault cwd:
  cd "$ROOT" && bash /path/to/package/.claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh
  # default: regenerates root aliases, then hides them from the working tree
  ```

  Invoke [`wiki-maintenance`](../wiki-maintenance/SKILL.md) only against the
  **resolved** live vault; never hand-copy aliases or invent a publish path.
  Folder→slug mechanics:
  [`github-wiki.md`](../wiki-standards/references/github-wiki.md).

- **Do not** run package-root slug-sync as a substitute when `MODE=staging` or
  `STATUS=review` — staging has no GitHub wiki publish path from ingest.
- **Do not leave generated root `Namespace-Page.md` files on disk** after a
  non-publish ingest on a live vault. The sync script hides them by default
  (`skip-worktree` + delete from WT). They remain in git for the next
  `push-wiki.sh`.
- **Publish is separate:** only when the user asks to push/publish **and**
  `MODE=live`, run `push-wiki.sh` from the resolved vault (restore → sync
  `--keep-slugs` → commit → push → hide). Never agent-push foreign remotes as part
  of ingest.
- Confirm no new knowledge `.md` at vault root (lint check `root-knowledge-page`)
  when writing live.

## Batch import (import mode)

The former `import` operation is a batch mode of this skill — same five-phase
contract applied to many files at once, not a second workflow:

1. **Inventory** — scan the source directory for markdown files; classify each by
   type and map it to a namespace (per
   [schema.md](../wiki-standards/references/schema.md)).
2. **Classify** — for each file, run the L1/L2 routing test; only L2 material
   enters the wiki. Forest dest + resolve-root as in Forest routing above.
3. **Convert** — write each as a flat-markdown Obsidian page with required
   properties and `[[cross-references]]` under the resolved `ROOT`; create the
   namespace `hub` pages first, then the content pages, then set each hub
   `### Index` routing line.
4. **Verify** — run `wiki-lint` over the imported set, report pages imported and
   issues found, then run Phase-5 slug-sync **only if `MODE=live`** (including
   post-sync hide).

Everything else — page types, routing-line format, cross-reference rules, GitHub
slug flattening — is defined once in
[`wiki-standards`](../wiki-standards/SKILL.md) and its references; consult them
rather than re-deriving.
