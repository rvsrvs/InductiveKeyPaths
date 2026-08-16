---
name: wiki-maintenance
description: This skill should be used when asked to publish or push the project wiki to GitHub, sync or check the GitHub root hyphen slugs for nested pages, list the nested-to-slug map, or diagnose a missing or empty /wiki/Namespace-Page URL.
metadata:
  tier: pack
  pack: knowledge
  invocation: discovered
---

# Wiki Maintenance

Invoke as `/knowledge:wiki-maintenance`. Operates only on this wiki repo (no Swift tooling).

**Path discipline:** resolve the vault root via `wiki-root.sh` (works from any slot worktree):

```bash
source "$(harness exec --path lib/wiki-root.sh)"
# $WIKI_ROOT — vault path (.worktrees/wiki), correct from any context
# $MAIN_ROOT — main repo root
```

All wiki file operations use `$WIKI_ROOT`; all `.claude/` paths use `$MAIN_ROOT`.

**Sibling clone path (legacy / alternative):** if you have a separate `<repo>.wiki.git` clone
on disk (e.g. `InductiveKeyPath_wiki/` next to the main repo), configure its path so scripts
can find it without hardcoding:

```bash
# Persistent (repo-local git config):
git config wiki.siblingPath /path/to/InductiveKeyPath_wiki

# Or one-shot via env var:
export WIKI_SIBLING_PATH=/path/to/InductiveKeyPath_wiki
```

Scripts source `lib/wiki-sibling-path.sh` to read `$WIKI_SIBLING_PATH` (empty if not
configured); callers decide whether a missing value is fatal. Nested markdown under namespace folders is
the **source of truth**. Root `Namespace-Page.md` files are **generated** for
GitHub wiki URL resolution.

This skill publishes only. It does not author, answer, or lint wiki content —
defer those to the operation skills:

| Need | Skill |
| --- | --- |
| Page conventions (naming, frontmatter, links, types, namespaces) | `knowledge:wiki-standards` |
| Ingest a URL / file / note; batch import | `knowledge:wiki-ingest` |
| Answer a question from wiki knowledge | `knowledge:wiki-query` |
| Lint, prune, or health-check the wiki | `knowledge:wiki-lint` |
| Obsidian syntax | `knowledge:obsidian-markdown` |
| Local commit without publishing | `vcs:git-commit` (wiki: skip Swift steps) |

---

## Scripts (canonical)

Live under this skill:

| Script | Role |
| --- | --- |
| `.claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh` | Generate / check / list root hyphen aliases |
| `.claude/skills/wiki-maintenance/scripts/push-wiki.sh` | Restore aliases → sync → commit → push → re-hide for Obsidian |
| `.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh` | `hide` / `restore` generated root aliases in the working tree |
| `.claude/skills/wiki-maintenance/scripts/dual-target-wikilinks.sh` | Toggle wikilink form between Obsidian (slash) and GitHub (hyphen); runs on Home.md/log.md |
| `.claude/skills/wiki-maintenance/scripts/audit-dual-target-links.sh` | Audit vault for wrong wikilink forms (nested pages must use slash, generated root slugs must use hyphen) |
| `.claude/skills/wiki-maintenance/scripts/lib/wiki-slug.sh` | Shared slug-generation library sourced by `push-wiki.sh` |

**Thin wrappers** (same behavior; convenient from vault root):

| Wrapper | Delegates to |
| --- | --- |
| `./push-wiki.sh` | skill `push-wiki.sh` |
| `./scripts/sync-github-wiki-slugs.sh` | skill `sync-github-wiki-slugs.sh` |
| `./scripts/obsidian-github-slugs.sh` | skill `obsidian-github-slugs.sh` |

### Obsidian File Explorer vs GitHub root aliases

Generated `Namespace-Page.md` files are required in the **GitHub wiki git tree**
for `/wiki/Namespace-Page` URLs, but they **must not remain** in the Obsidian
working tree after ingest/sync/publish — they pollute File Explorer every time.
CSS / Excluded files are **not** a reliable control; **delete + skip-worktree is**.

The same hide path covers the generated `index.md` mirror of `Home.md` (Obsidian
uses **only** `Home`).

- **`hide`** — **delete** every generated root alias + Home→index mirror from the
  working tree; `git update-index --skip-worktree` when tracked (remote/index
  unchanged). Explorer shows nested folders + root meta (`Home`, `log`) only —
  never `Optics-…`, `History-…`, or `index.md`.
- **`restore`** — undo that so sync/publish can write root slugs / the index mirror.
- **Default sync** ends with **hide**. `--keep-slugs` is **publish mid-flight only**;
  never leave a session with root aliases on disk.
- **Publish** always restore → sync `--keep-slugs` → commit → push → **hide**.
- **Dual-safe links** in Obsidian use nested frontmatter `aliases: [NS-Page]` (not
  root files on disk). See `wiki-standards/references/github-wiki.md`.

**Hard stop for agents:** after any slug-sync or ingest that creates/updates nested
pages, confirm root has no `Namespace-*.md` generated aliases (run `hide` if any
remain). Leaving them is a bug.

Do **not** invent alternate publish paths. Prefer the skill scripts (or their wrappers)
over bare `git push` or hand-copying root aliases.

Run skill scripts with bash from `$ROOT`, e.g.:

```bash
bash .claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh --check
bash .claude/skills/wiki-maintenance/scripts/push-wiki.sh "message"
```

---

## When to use which mode

| User intent | Mode |
| --- | --- |
| “Push the wiki” / “publish” | **Publish** (`push-wiki.sh`) |
| “Sync GitHub slugs” / after adding nested pages (no push) | **Sync** |
| “Are slugs up to date?” / CI / preflight | **Check** |
| “What maps to what?” | **List** |
| “Hide aliases for Obsidian” / after pull | **`obsidian-github-slugs.sh hide`** |
| “Why is `/wiki/Optics-Foo` empty?” | **Diagnose**, then Sync or Publish |

---

## Mode: Sync

Regenerate root aliases from nested sources. Does **not** commit or push.
By default, **hides** generated root aliases afterward (Obsidian File Explorer).
Pass `--keep-slugs` only when the caller must leave aliases on disk (publish).

```bash
./scripts/sync-github-wiki-slugs.sh
# or:
bash .claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh
# publish path keeps files on disk until after push:
bash .claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh --keep-slugs
```

Report the summary line (`created=… updated=… unchanged=… removed=…`).

**Rules:**

- Edit **nested** paths only (`Optics/Foo.md`, `Content/Bar.md`, …).
- Never hand-edit generated root files (first line is
  `<!-- github-wiki-slug-of: Nested/Path.md -->`).
- After Sync, if the user asked only for local consistency, stop. If they asked
  to publish, continue to **Publish**.

---

## Mode: Check

Fail if any nested page lacks a current root alias (or orphans exist):

```bash
./scripts/sync-github-wiki-slugs.sh --check
```

Exit 0 → report OK. Exit non-zero → run Sync (or Publish if they want remote
updated) and re-check.

Use before claiming GitHub wiki links work.

---

## Mode: List

Print nested source → GitHub root slug mapping (no writes):

```bash
./scripts/sync-github-wiki-slugs.sh --list
```

Useful when debugging a specific `/wiki/…` URL.

---

## Mode: Publish

**Default when the user asks to push or publish the wiki.**

The outer flow is three steps: **confirm intent → run the script → verify.**

**Step 1 — Confirm intent.** If the branch is `master`/`main` and the user has
not already asked to push in this turn, confirm first (this skill's publish *is*
that confirmation when they said “push” / “publish”).

**Step 2 — Run the script from vault root.** Pass a clear imperative summary of
the wiki change (not a generic “Wiki update” unless the user gave no detail):

```bash
./push-wiki.sh "describe your changes"
# or:
bash .claude/skills/wiki-maintenance/scripts/push-wiki.sh "describe your changes"
```

`push-wiki.sh` internally runs the full Sync, `git add -A`, exits 0 with
`Nothing to commit.` if nothing staged, otherwise commits and
`git push origin HEAD:master` (the vault's wiki remote — the code-repo
`block-master-push` hook allows `*.wiki` / `*.wiki.git` remotes).

**Dirty-vault preflight:** if the vault already has uncommitted work, the script
**HALTs** so a concurrent session's edits are not bundled into the publish. Fix
with commit/stash, or override:

```bash
# intentional full publish of a dirty tree
bash .claude/skills/wiki-maintenance/scripts/push-wiki.sh --allow-dirty "message"
# path-scoped publish (skips the clean-tree preflight; stages only listed paths)
bash .claude/skills/wiki-maintenance/scripts/push-wiki.sh "message" -- Content/Foo.md Home.md
```

Do **not** use bare `git push` (it skips slug sync), force-push, or amend
published commits unless the user explicitly requests it.

**Step 3 — Verify:**

```bash
git status
git log --oneline origin/master -3
```

Report the commit SHA and that the branch matches `origin/master`.

---

## Mode: Diagnose (missing GitHub wiki page)

If a URL like `https://github.com/…/wiki/Optics-Swift-Profunctor-Implementations`
looks empty or 404 while content “exists” in the vault:

1. Map URL slug → nested path: hyphens after the namespace are **not** always
   unique; prefer `--list` and search for the leaf name.
2. Confirm nested file exists (source of truth).
3. Confirm root file `Optics-Swift-Profunctor-Implementations.md` exists and
   starts with `<!-- github-wiki-slug-of: … -->`.
4. If missing or stale → **Sync**, then **Publish** if remote must update.
5. Remind: nested-only paths do not satisfy GitHub’s root-slug URL scheme.

---

## After content edits (agent checklist)

When creating or moving nested pages in this session:

1. Write nested page(s); update hubs / `Home.md` (root catalog) / `log.md` per `knowledge:wiki-ingest`
2. Run **Check** (or rely on Publish’s built-in Sync)
3. If publishing → **Publish** with a real message
4. Do not commit generated root aliases alone without nested source changes
   unless intentionally fixing drift

---

## Hard constraints (wiki repo)

- No Swift / Xcode / `swiftformat` / `swiftlint` / `BuildProject`
- Publish via skill `push-wiki.sh` (or `./push-wiki.sh` wrapper), not bare `git push`
- Nested = SoT; generated root slugs are not authoring surfaces
- `memory_path` in `llm-wiki.yml` is checkout-specific (not fixed by these scripts)

---

## Examples

**User:** “push the wiki”  
→ Publish with a message summarizing outstanding wiki work (inspect `git status` first).

**User:** “I added Optics/New-Page.md — make sure GitHub works”  
→ Sync (and Check). Publish only if they also want remote updated.

**User:** “are the GitHub wiki slugs current?”  
→ Check only.

**User:** “what root file is Content/Rocca-…?”  
→ List (or derive `Content-Rocca-….md` and verify with `ls`).

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
