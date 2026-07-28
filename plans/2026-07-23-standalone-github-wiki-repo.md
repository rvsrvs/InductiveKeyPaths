# Plan 2.11 — Standalone GitHub Wiki Repo

> **Landed:** 0.2.11
> **Version target:** `0.2.11`
> **Depends on:** `0.2.10` *(version lineage only — see Phase 1 Prerequisites)*

---

## Overview

Plan 2.11 converts `wiki/` from a subdirectory tracked by the `wt/wiki` branch into a
standalone git repository whose `origin` remote is the GitHub project wiki
(`git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`). No files move. The existing
Obsidian vault, `llm-wiki.yml` tooling, and all markdown content continue to work at
their current filesystem paths. After this plan, wiki changes are published by running
`push-wiki.sh` inside `wiki/`; the GitHub **Wiki** tab shows the full content.

### Delivered vs. deferred

| | Plan 2.10 state | Plan 2.11 end state |
|---|---|---|
| `wiki/` tracking | Subdirectory of `wt/wiki` branch | Standalone git repo |
| GitHub Wiki tab | "Create the first page" placeholder | Full wiki content |
| `llm-wiki.yml` paths | Absolute (`/Users/rvs/…`) | Relative (`./`, `~/…`) |
| Publish workflow | Manual copy or no mechanism | `push-wiki.sh` + documented README |
| GitHub Pages / DocC | — | Deferred (out of scope) |
| GitHub Actions CI push | — | Deferred (out of scope) |

### Unchanged behaviors

- All markdown files remain at their current filesystem paths under `wiki/`.
- Obsidian can be re-pointed at the same path; no content is moved or renamed.
- `wt/wiki` branch continues to build and compile clean (Swift package untouched).
- All existing Obsidian internal links and `llm-wiki.yml` namespaces are preserved.

---

## Non-Goals

- GitHub Pages / DocC HTML serving.
- GitHub Actions workflow for automated push on every commit.
- Restructuring or renaming wiki content.
- Making `wiki/` a git submodule of the parent repo.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| GitHub wiki repo not yet initialized — `git push` fails with "repository not found" | High (known current state) | Phase 1 is a hard gate; verify `git clone` succeeds before any other phase begins |
| `git rm --cached -r wiki/` removes files from index but leaves them on disk; accidental `git clean` afterwards deletes them | Low | Confirm working tree intact after `git rm --cached`; do not run `git clean` |
| `git init` inside an existing git worktree creates a nested repo that confuses git | Low | `git init` in `wiki/` is safe — nested repos without submodule registration only warn; the parent ignores `wiki/` after Phase 3 `.gitignore` entry |
| GitHub wiki `master` branch requirement conflicts with local default branch name `main` | Med | Phase 4 pushes with `git push -u origin HEAD:master` regardless of local branch name |

---

## Global Constraints

- No Swift source files are modified in any phase — `BuildProject` is not required.
- No changes to `Package.swift` or any target in this plan.
- `wt/wiki` branch must remain at a clean git state throughout.
- `wiki/` standalone repo must never contain machine-absolute paths in committed files.

---

> **Phase 0 omitted** — Plan 2.10 closed cleanly; `wt/wiki` branch is at a clean git state.

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Prerequisite Gate | GitHub wiki repo exists and is clone-able |
| 2 | Relativize Config & Seed | `llm-wiki.yml` paths made relative; `Plan2.11.md`, `.claude/`, `CLAUDE.md` seeded into `wiki/` |
| 3 | Untrack & Initialize | `wiki/` removed from parent tracking; standalone repo initialized with initial commit |
| 4 | Connect Remote & First Push | `origin` set to GitHub wiki; `Home.md` added; push succeeds; GitHub tab shows content |
| 5 | Exports, Docs, CHANGELOG | `push-wiki.sh`, `wiki/README.md`, `wiki-standards` skill; CHANGELOG entry; parent branch PR |
| 6 | Commit & Tag | `0.2.11` annotated tag on master |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Standalone repo, not submodule | Wiki already maintained independently; no need to track pointer from parent | Submodule (two-level commits), standalone (direct push), symlink (fragile) | Standalone: direct push to `*.wiki.git`, no ceremony |
| D2 | `Home.md` as GitHub-only landing page | GitHub wiki requires `Home.md`; Obsidian uses `index.md` as its dashboard | Rename `index.md` → `Home.md` everywhere; add `Home.md` redirect; keep both as separate files | B3: keep `index.md` unchanged; `Home.md` is a one-liner pointing readers to `index.md` |
| D3 | Relativize `llm-wiki.yml`, do not gitignore it | File contains absolute paths but is safe to share; should be committed | Gitignore + template file; relativize and commit | Relativize `wiki_path` to `.`; `memory_path` to `~/…` prefix; commit the file |

### D1 — Standalone repo, not submodule

The submodule approach requires two git commits per wiki change (one inside the submodule,
one in the parent to update the pointer). Since the wiki is already maintained
independently and Obsidian vault path is not a constraint, a standalone repo is strictly
simpler. The parent repo adds `wiki/` to its `.gitignore` and never needs to know about
it again. Any worktree can push wiki changes by navigating to the `wiki/` filesystem path
directly.

```bash
# Standalone: direct push — no parent pointer commit needed per wiki change
git remote add origin git@github.com:rvsrvs/InductiveKeyPaths.wiki.git
git push -u origin HEAD:master
```

### D2 — `Home.md` as GitHub-only landing page

GitHub wiki renders `Home.md` as the landing page when a visitor clicks the Wiki tab.
Renaming `index.md` to `Home.md` would break all existing Obsidian internal links
(`[[index]]`). Instead, `Home.md` is a single-sentence file that says "See [[index]] for
the full wiki" — it satisfies GitHub's requirement without touching any existing content.

```markdown
See [[index]] for the full InductiveKeyPaths wiki.
```

### D3 — Relativize `llm-wiki.yml`, commit it

`llm-wiki.yml` drives the obsidian-cli and LLM wiki tooling. Its two paths:

- `wiki_path` — can be expressed as `.` (the directory containing the yml file)
- `memory_path` — points to Claude Code's memory directory; expressed as `~/…` to
  eliminate the `/Users/<name>/` prefix. The remaining slug
  (`-Users-rvs-tmp-Typesafety-InductiveKeyPath`) is derived from the checkout path and
  is checkout-specific. A collaborator cloning the wiki must update this value to match
  their own Claude Code memory directory.

The file contains no credentials. Committing it provides a working default for the
original checkout and a clear template for adapters of other checkouts.

```yaml
# Before (absolute, machine-specific)
wiki_path: /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/wiki
memory_path: /Users/rvs/.claude/projects/-Users-rvs-tmp-Typesafety-InductiveKeyPath/memory

# After (relative wiki_path; memory_path uses ~ but slug remains checkout-specific)
wiki_path: .
memory_path: ~/.claude/projects/-Users-rvs-tmp-Typesafety-InductiveKeyPath/memory
```

---

## Architectural Notes

### Two-repo structure

The `wt/wiki` worktree branch hosts the Swift package source and plan documents.
`wiki/` is a nested directory in that worktree that becomes a standalone git repo
pointing at `*.wiki.git`. After Phase 3, the parent repo ignores `wiki/` entirely;
the two repos share no git history.

### Publish model

`push-wiki.sh` encapsulates the full publish workflow: `git add -A`, `git commit`,
and `git push origin HEAD:master`. GitHub wiki repos require `master` as the branch
name on the remote; the local branch name is irrelevant.

### CLAUDE.md dual-homing

Both the parent `wt/wiki` branch and the standalone `wiki/` repo carry a `CLAUDE.md`.
The parent version configures Claude Code for Swift development; `wiki/CLAUDE.md`
(seeded in Phase 2) configures Claude Code for markdown-only wiki maintenance, with
all Swift tools explicitly prohibited.

---

## Phase 1 — Prerequisite Gate

### Goal

Confirm that the GitHub project wiki repo (`*.wiki.git`) has been initialized and is
accessible via SSH.

### Interfaces

- **Consumes:** GitHub repo settings (Wikis enabled); at least one page created via the
  GitHub UI
- **Produces:** Confirmed SSH access to `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`

### Prerequisites

None — this plan is self-contained and does not depend on Plan 2.10.

### Steps

1. **Manual step (GitHub UI):** Navigate to
   `https://github.com/rvsrvs/InductiveKeyPaths/wiki`. If the page says "Create the
   first page", click it, type any placeholder content, and save. This initializes the
   `*.wiki.git` repository on GitHub's side.

2. Verify SSH access:

   ```bash
   git clone git@github.com:rvsrvs/InductiveKeyPaths.wiki.git /tmp/wiki-probe
   ```

   Expected: clone succeeds (may be empty or contain the placeholder page).

3. Remove the probe clone:

   ```bash
   rm -rf /tmp/wiki-probe
   ```

### Checklist

- [x] GitHub wiki page created via UI (manual)
- [x] `git clone git@github.com:rvsrvs/InductiveKeyPaths.wiki.git /tmp/wiki-probe` exits 0
- [x] `/tmp/wiki-probe` removed
- [x] *(Phase 1 is a manual verification gate — no files written by Claude; format/lint/code-review gate not applicable)*

---

## Phase 2 — Relativize Config & Seed

### Goal

Replace absolute filesystem paths in `llm-wiki.yml` with relative equivalents, then
seed `wiki/` with the plan file, skill tree, and a wiki-specific `CLAUDE.md` so that
a fresh clone of the standalone repo is fully resumable by Claude Code.

### Interfaces

- **Consumes:** `wiki/llm-wiki.yml` (current absolute-path form); `.claude/` and `Plan2.11.md` at worktree root
- **Produces:** `wiki/llm-wiki.yml` with `wiki_path: .` and `memory_path: ~/…`; `wiki/Plan2.11.md`; `wiki/.claude/`; `wiki/CLAUDE.md`

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Edit `wiki/llm-wiki.yml`. Replace:

   ```yaml
   wiki_path: /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/wiki
   memory_path: /Users/rvs/.claude/projects/-Users-rvs-tmp-Typesafety-InductiveKeyPath/memory
   ```

   With:

   ```yaml
   wiki_path: .
   memory_path: ~/.claude/projects/-Users-rvs-tmp-Typesafety-InductiveKeyPath/memory
   ```

2. Confirm the vault config is correct. From the worktree root, run:

   ```bash
   grep -E '^wiki_path:|^memory_path:' wiki/llm-wiki.yml
   ```

   Expected output:

   ```text
   wiki_path: .
   memory_path: ~/.claude/projects/-Users-rvs-tmp-Typesafety-InductiveKeyPath/memory
   ```

   If `obsidian-cli` is installed, also verify the vault resolves:

   ```bash
   obsidian-cli list --config wiki/llm-wiki.yml
   ```

   Expected: vault page list prints without error. If using Obsidian.app instead,
   open it and confirm the vault at the same filesystem path loads cleanly.

3. Copy the plan file into `wiki/` so it survives the split and is present in the
   GitHub wiki clone:

   ```bash
   cp /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/Plan2.11.md \
      /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/wiki/Plan2.11.md
   ```

4. Copy the `.claude/` tree into `wiki/`, excluding Swift-only skills that have no
   relevance to wiki maintenance:

   ```bash
   rsync -a \
     --exclude='skills/code-review' \
     --exclude='skills/coding-standards' \
     --exclude='skills/inductive-keypath' \
     --exclude='skills/law-verify' \
     --exclude='skills/package-standards-review' \
     --exclude='skills/vision-consistency-review' \
     /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/.claude/ \
     /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/wiki/.claude/
   ```

   Skills excluded: `code-review`, `coding-standards`, `inductive-keypath`,
   `law-verify`, `package-standards-review`, `vision-consistency-review` — all
   Swift/library-specific with no application to a markdown-only wiki repo.

5. Create `wiki/CLAUDE.md` configured for the standalone wiki repo context:

   ````markdown
   # InductiveKeyPaths Wiki — CLAUDE.md

   This file configures Claude Code for the InductiveKeyPaths wiki repository.
   Read it before any work in this repo.

   ---

   ## Repository purpose

   Standalone GitHub wiki for the InductiveKeyPath project. Content is Obsidian
   markdown, `llm-wiki.yml` tooling, and shell publishing scripts.

   **This repo contains no Swift source files.** Do not use Xcode MCP tools,
   `BuildProject`, `swiftformat`, `swiftlint`, or `coding-standards` here.

   ---

   ## Active plan

   `Plan2.11.md` — see it for current phase status and remaining checklist items.
   Phases 1–3 were completed before this repo was split off from the parent project.

   Use `/phase-implement` for a single phase or `/plan-implement` for all remaining.

   ---

   ## Tools

   Use `Bash` for all file and git operations. Prefer skills over raw Bash.
   Invoke a skill with `/skill-name`. Skills are in `.claude/skills/`.

   **Path discipline:** Run `git rev-parse --show-toplevel` at the start of every
   session. Always read and write `.claude/` files using that root path.

   ---

   ## Skills

   | Skill | Purpose |
   |---|---|
   | `/plan-implement` | Implement all remaining plan phases unattended |
   | `/phase-implement` | Implement a single phase end-to-end |
   | `/phase-review` | Review a completed phase before marking done |
   | `/phase-ledger` | Track which phases are complete |
   | `/plan-review` | Review a plan for structural conformance |
   | `/plan-create` | Draft a new plan for future wiki work |
   | `/plan-brainstorm` | Explore options before writing a plan |
   | `/git-commit` | Commit with standard message format |
   | `/git-push` | Push commits to remote |
   | `/git-worktree` | Manage git worktrees |
   | `/gh-pr-create` | Open a pull request on the parent repo |
   | `/gh-pr-review` | Review a PR before merge |
   | `/gh-pr-merge` | Merge PR and create annotated tag |
   | `/wiki-standards` | Wiki page conventions — naming, frontmatter, links, tags *(not yet available — created in Phase 5)* |
   | `/obsidian-markdown` | Obsidian markdown conventions and link formats |
   | `/obsidian-cli` | obsidian-cli tooling for vault operations |
   | `/obsidian-defuddle` | Process and clean wiki content |
   | `/mermaid-diagram` | Create Mermaid diagrams for wiki pages |
   | `/context-review` | Review CLAUDE.md for staleness or violations |
   | `/skill-creator` | Create a new project-local skill |
   | `/skill-review` | Review a skill for quality and conformance |
   | `/scout` | Scout pattern for multi-document research before planning |
   | `/parallel-agents` | Fan out work across parallel agents |
   | `/for-each` | Apply a skill to a list of items |

   ---

   ## Publishing wiki changes

   ```bash
   ./push-wiki.sh "describe your changes"
   ```

   Stages all changes, commits, and pushes to `origin HEAD:master`.

   ---

   ## Constraints

   - No Swift, no Xcode, no `BuildProject`, no `swiftformat`, no `swiftlint`
   - `memory_path` in `llm-wiki.yml` is checkout-specific — update after fresh clone
   - Publish via `push-wiki.sh`, not bare `git push`
   - Checklist markers: `[ ]` not started · `[x]` complete · `[~]` in progress · `[!]` blocked

   ---

   ## Working guidelines

   - State assumptions explicitly. Ask rather than guess on content decisions.
   - Minimum changes for the task. Don't restructure unrelated pages.
   - Define "done" before starting any wiki editing session.
   ````

### Checklist

- [x] `llm-wiki.yml` contains no `/Users/` prefix paths
- [x] `wiki_path: .` present
- [x] `memory_path` uses `~/` prefix and slug matches current checkout
- [x] Obsidian vault resolves correctly with updated config (`obsidian-cli` or Obsidian app)
- [x] `wiki/Plan2.11.md` exists (copied from worktree root)
- [x] `wiki/.claude/skills/` contains all wiki-relevant skills and none of the six excluded Swift-only skills
- [x] `wiki/CLAUDE.md` exists and is configured for standalone wiki context
- [x] `grep -r '/Users/' wiki/llm-wiki.yml wiki/CLAUDE.md` returns no matches — no absolute paths committed
- [x] `/code-review` skill (low effort) run on `wiki/CLAUDE.md` and `wiki/llm-wiki.yml`; violations fixed

---

## Phase 3 — Untrack & Initialize Standalone Repo

### Goal

Remove `wiki/` from the parent repo's git index; add it to the parent `.gitignore`;
initialize a new standalone git repo inside `wiki/` with an initial commit of all
existing content.

### Interfaces

- **Consumes:** `wiki/` directory as tracked subtree of `wt/wiki` branch
- **Produces:** `wiki/` as a standalone git repo (untracked by parent); parent
  `.gitignore` entry for `wiki/`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. From the `wt/wiki` worktree root, remove `wiki/` from the parent index (files remain
   on disk):

   ```bash
   cd /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki
   git rm --cached -r wiki/
   ```

2. Confirm all files are still present on disk:

   ```bash
   ls wiki/
   ```

   Expected: full directory listing unchanged.

3. Add `wiki/` to the parent worktree's `.gitignore`:

   Append to `/Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/.gitignore`:

   ```text
   /wiki/
   ```

4. Commit the parent branch changes:

   ```bash
   git add .gitignore
   git commit -m "Plan 2.11 · Phase 3 — Untrack wiki/ from parent index

   wiki/ is now a standalone git repo; parent .gitignore entry added.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>"
   ```

5. Initialize the standalone repo inside `wiki/`:

   ```bash
   cd /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/wiki
   git init
   ```

6. Create the standalone `.gitignore`:

   ```bash
   echo '.obsidian/workspace.json' > .gitignore
   ```

7. Stage all content and create the initial commit:

   ```bash
   git add .
   git commit -m "Initial commit — InductiveKeyPaths wiki

   All markdown content migrated from wt/wiki branch tracking.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>"
   ```

### Checklist

- [x] From worktree root: `git ls-files wiki/` returns empty (nothing tracked)
- [x] `wiki/` entry present in parent `.gitignore`
- [x] Parent branch committed clean (`git status` clean in worktree root)
- [x] `wiki/.git/` directory exists
- [x] `wiki/.gitignore` contains `.obsidian/workspace.json`
- [x] `git log --oneline` inside `wiki/` shows initial commit
- [x] `git status` inside `wiki/` is clean
- [x] No Swift or markdown source files created in this phase — no format/lint/code-review gate applicable; git state verified above

---

## Phase 4 — Connect Remote & First Push

### Goal

Wire the standalone repo to the GitHub wiki remote; add `Home.md` as the GitHub landing
page; push successfully; confirm the GitHub Wiki tab shows content.

### Interfaces

- **Consumes:** Initialized standalone repo (Phase 3); GitHub wiki repo (Phase 1)
- **Produces:** `origin` remote set; `Home.md` present; all content visible on GitHub
  wiki tab

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Add the GitHub wiki as `origin`:

   ```bash
   cd /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/wiki
   git remote add origin git@github.com:rvsrvs/InductiveKeyPaths.wiki.git
   ```

2. Create `Home.md` (GitHub wiki landing page):

   ```markdown
   See [[index]] for the full InductiveKeyPaths wiki.
   ```

3. Commit `Home.md`:

   ```bash
   git add Home.md
   git commit -m "Plan 2.11 · Phase 4 — Add Home.md GitHub wiki landing page

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>"
   ```

4. Push to the GitHub wiki remote. GitHub wiki repos use `master` as their default
   branch regardless of local branch name:

   ```bash
   git push -u origin HEAD:master
   ```

   If the remote has a placeholder commit from step 1 of Phase 1, use `--force` on this
   first push only (the placeholder content is intentionally discarded):

   ```bash
   git push -u origin HEAD:master --force
   ```

5. Navigate to `https://github.com/rvsrvs/InductiveKeyPaths/wiki` and confirm the Wiki
   tab shows the content (Home page visible; sidebar shows page list).

### Checklist

- [x] `git remote -v` inside `wiki/` shows `origin git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`
- [x] `Home.md` committed in standalone repo
- [x] `git push` exits 0
- [x] GitHub wiki tab at `https://github.com/rvsrvs/InductiveKeyPaths/wiki` shows content
- [x] `Home.md` renders as landing page on GitHub
- [x] `Home.md` content matches Decision D2 — single-sentence pointer to `[[index]]`
- [x] `/code-review` skill (low effort) run on `wiki/Home.md`; violations fixed

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Provide `push-wiki.sh` for one-command publishing; document the workflow in
`wiki/README.md`; update `CHANGELOG.md` in the parent repo; commit all remaining
changes.

### Interfaces

- **Consumes:** Connected standalone repo (Phase 4)
- **Produces:** `wiki/push-wiki.sh`; `wiki/README.md`; `wiki/.claude/skills/wiki-standards`; CHANGELOG entry; parent branch PR on `wt/wiki`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Create `wiki/push-wiki.sh`:

   ```bash
   #!/usr/bin/env bash
   # Commit and push all wiki changes to the GitHub project wiki.
   # Usage: ./push-wiki.sh "commit message"
   set -euo pipefail
   SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
   cd "$SCRIPT_DIR"
   MSG="${1:-Wiki update}"
   git add -A
   git diff --cached --quiet && echo "Nothing to commit." && exit 0
   git commit -m "$MSG"
   git push origin HEAD:master
   echo "Pushed to GitHub wiki."
   ```

   Make it executable:

   ```bash
   chmod +x wiki/push-wiki.sh
   ```

2. Create `wiki/README.md` documenting the setup and publish workflow:

   ````markdown
   # InductiveKeyPaths Wiki

   This directory is a standalone git repository whose `origin` remote is the
   [GitHub project wiki](https://github.com/rvsrvs/InductiveKeyPaths/wiki).

   ## Publishing changes

   ```bash
   cd wiki/
   ./push-wiki.sh "describe your changes"
   ```

   This stages all changes, commits, and pushes to the GitHub wiki.

   ## Setup (fresh clone)

   1. Update `memory_path` in `llm-wiki.yml` to match your Claude Code memory directory
      (the committed value encodes the original checkout path as a slug).
   2. Open Obsidian and set the vault to this directory.
   3. Add the remote: `git remote add origin git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`

   ## Obsidian

   Open Obsidian with this directory as the vault. `workspace.json` is gitignored to
   avoid noisy commits from pane/scroll state changes.
   ````

3. Create the `wiki-standards` skill using `/skill-creator`. The skill should cover:

   - **Page naming:** Title Case for navigable pages (e.g. `HistoryOfProtocols.md`),
     kebab-case for attachment files (e.g. `diagram-lens-prism.png`)
   - **Frontmatter:** required fields are `tags` and `created`; optional `aliases`
   - **Internal links:** `[[PageName]]` for same-vault pages; `[[PageName|display text]]`
     for aliased links; bare markdown links only for external URLs
   - **Tag taxonomy:** hierarchical with `/` separator (e.g. `optics/lens`,
     `theory/category-theory`, `swift/generics`); all lowercase
   - **Header conventions:** single H1 per page matching the filename (without `.md`);
     H2+ for sections; no skipping levels
   - **Cross-referencing:** prefer `[[wikilinks]]` over bare markdown links for all
     internal pages; every new page must be linked from at least one existing page
   - **Scope:** all `.md` files in the wiki vault; `push-wiki.sh` and other scripts are
     exempt
   - **Delegates** Obsidian-specific mechanics (backlinks, embeds, canvas) to
     `/obsidian-markdown`

   The resulting `wiki/.claude/skills/wiki-standards/SKILL.md` must follow this structure:

   ````markdown
   ---
   description: "Check wiki pages for naming, frontmatter, link, and tag convention violations. Use when creating or reviewing any .md page in the wiki vault."
   ---

   # Wiki Standards

   ## Page naming
   - Title Case for navigable pages (e.g. `HistoryOfProtocols.md`)
   - kebab-case for attachment files (e.g. `diagram-lens-prism.png`)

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
   All `.md` files in the wiki vault. Shell scripts (`push-wiki.sh`) and config files exempt.
   Delegates Obsidian-specific mechanics (backlinks, embeds, canvas) to `/obsidian-markdown`.
   ````

   After creating the skill, immediately run `/wiki-standards` against this phase's wiki
   deliverables (`wiki/README.md`, `wiki/Home.md`) and fix any violations before
   continuing.

4. Commit `push-wiki.sh`, `README.md`, the `wiki-standards` skill, and any
   wiki-standards-driven changes to `Home.md` to the standalone repo:

   ```bash
   cd wiki/
   git add push-wiki.sh README.md .claude/skills/wiki-standards Home.md
   git commit -m "Plan 2.11 · Phase 5 — Add push-wiki.sh, README, and wiki-standards skill

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>"
   git push origin HEAD:master
   ```

5. Add a CHANGELOG entry to `CHANGELOG.md` in the parent worktree root. Use today's date
   in place of `YYYY-MM-DD`:

   ```markdown
   ## [Plan 2.11 — Phase 5] — YYYY-MM-DD

   ### Context
   **Plan series:** Plan 2.11 (Standalone GitHub Wiki Repo).
   **Phase goal:** Exports, docs, wiki-standards skill, and CHANGELOG.

   ### Added
   - `wiki/push-wiki.sh` — one-command publish script; stages, commits, and pushes to GitHub wiki
   - `wiki/README.md` — documents setup and push workflow
   - `wiki/Home.md` — GitHub wiki landing page (points to `index.md`)
   - `wiki/.gitignore` — ignores `.obsidian/workspace.json`
   - `wiki/.claude/skills/wiki-standards` — wiki page conventions skill (naming, frontmatter, links, tags)

   ### Changed
   - `wiki/llm-wiki.yml` — `wiki_path` relativized to `.`; `memory_path` uses `~/` prefix
   - `.gitignore` (parent `wt/wiki` branch) — added `/wiki/` entry
   ```

6. Stage and commit the CHANGELOG entry to the parent branch using `/git-commit`:

   ```bash
   cd /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki
   git add CHANGELOG.md
   ```

   Then invoke `/git-commit` to create the commit with the standard message format.

7. Open a PR on `wt/wiki` covering the `git rm --cached` commit from Phase 3 and the
   CHANGELOG commit from this step. Use `/gh-pr-create`.

### Checklist

- [x] `wiki/push-wiki.sh` exists and is executable (`-rwxr-xr-x`)
- [x] `wiki/README.md` exists with setup and publish instructions
- [x] `push-wiki.sh` and `README.md` committed and pushed to GitHub wiki
- [x] `README.md` and `push-wiki.sh` pages visible at `https://github.com/rvsrvs/InductiveKeyPaths/wiki`
- [x] `wiki/README.md` Setup section documents that `memory_path` slug is checkout-specific and must be updated after fresh clone
- [x] CHANGELOG entry added covering Phases 1–5
- [x] CHANGELOG entries verified for all prior phases (1–4); no phase left without an entry
- [x] Reference documents listed in `CLAUDE.md` overview table reflect current wiki tooling (no stale paths or names)
- [x] `wiki-standards` skill created via `/skill-creator`; SKILL.md covers page-naming, frontmatter, link format, tag taxonomy, and header conventions
- [x] `/wiki-standards` run against `wiki/README.md` and `wiki/Home.md`; violations fixed
- [x] `wiki-standards` committed to `wiki/.claude/skills/wiki-standards` and pushed to GitHub wiki
- [x] `wiki/CLAUDE.md` Skills table updated — `/wiki-standards` row no longer annotated "*(not yet available — created in Phase 5)*"
- [x] `/code-review` skill (low effort) run on `wiki/push-wiki.sh` and `wiki/.claude/skills/wiki-standards/SKILL.md`; violations fixed
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] Overall-progress tables in CHANGELOG.md updated
- [x] Parent `wt/wiki` branch PR opened via `/gh-pr-create`
- [x] `git status` clean in both repos

---

## Phase 6 — Commit & Tag

### Goal

Merge the `wt/wiki` branch PR and create the `0.2.11` annotated tag on master.

### Interfaces

- **Consumes:** Open PR on `wt/wiki` branch (Phase 5)
- **Produces:** `0.2.11` annotated tag on master merge commit

### Prerequisites

Phase 5 checklist all `[x]`; PR CI passing.

### Steps

1. Merge the PR using `/gh-pr-merge` (creates annotated tag `0.2.11` on the master merge
   commit).

2. Confirm tag:

   ```bash
   git fetch --tags
   git describe --tags origin/master
   ```

   Expected: `0.2.11`.

### Checklist

- [ ] PR merged to master
- [ ] Tag `0.2.11` present on master merge commit
- [ ] `git describe --tags origin/master` == `0.2.11`

---

## Open Questions

None — all interview groups A–G resolved before writing this plan.
