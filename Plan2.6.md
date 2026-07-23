# Plan 2.6 — Standalone GitHub Wiki Repo

> **Version target:** `0.2.6`
> **Depends on:** `0.2.5`

---

## Overview

Plan 2.6 converts `wiki/` from a subdirectory tracked by the `wt/wiki` branch into a
standalone git repository whose `origin` remote is the GitHub project wiki
(`git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`). No files move. The existing
Obsidian vault, `llm-wiki.yml` tooling, and all markdown content continue to work at
their current filesystem paths. After this plan, wiki changes are published by running
`push-wiki.sh` inside `wiki/`; the GitHub **Wiki** tab shows the full content.

### Delivered vs. deferred

| | Before Plan 2.6 | After Plan 2.6 |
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

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Prerequisite Gate | GitHub wiki repo exists and is clone-able |
| 2 | Relativize Config | `llm-wiki.yml` paths made relative; committed to standalone repo |
| 3 | Untrack & Initialize | `wiki/` removed from parent tracking; standalone repo initialized with initial commit |
| 4 | Connect Remote & First Push | `origin` set to GitHub wiki; `Home.md` added; push succeeds; GitHub tab shows content |
| 5 | Script, Docs & CHANGELOG | `push-wiki.sh`, `wiki/README.md`; CHANGELOG entry; parent branch changes committed |
| 6 | Commit & Tag | `0.2.6` annotated tag on master |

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

### D2 — `Home.md` as GitHub-only landing page

GitHub wiki renders `Home.md` as the landing page when a visitor clicks the Wiki tab.
Renaming `index.md` to `Home.md` would break all existing Obsidian internal links
(`[[index]]`). Instead, `Home.md` is a single-sentence file that says "See [[index]] for
the full wiki" — it satisfies GitHub's requirement without touching any existing content.

### D3 — Relativize `llm-wiki.yml`, commit it

`llm-wiki.yml` drives the obsidian-cli and LLM wiki tooling. Its two paths:

- `wiki_path` — can be expressed as `.` (the directory containing the yml file)
- `memory_path` — points to Claude Code's memory directory; expressed as `~/…` to
  eliminate the username prefix while keeping the project-specific path segment

The file contains no credentials. Committing it lets the tooling work correctly from
any clone without requiring a setup step.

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

Plan 2.5 Phase 7 (Commit & Tag) complete `[x]`.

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

- [ ] GitHub wiki page created via UI (manual)
- [ ] `git clone git@github.com:rvsrvs/InductiveKeyPaths.wiki.git /tmp/wiki-probe` exits 0
- [ ] `/tmp/wiki-probe` removed

---

## Phase 2 — Relativize Config

### Goal

Replace absolute filesystem paths in `llm-wiki.yml` with relative equivalents so the
file can be committed to the standalone repo without embedding machine-specific paths.

### Interfaces

- **Consumes:** `wiki/llm-wiki.yml` (current absolute-path form)
- **Produces:** `wiki/llm-wiki.yml` with `wiki_path: .` and `memory_path: ~/…`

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

2. Confirm the obsidian-cli tool still resolves the vault correctly (open Obsidian or
   run the relevant cli command against the updated yml; the vault at the same filesystem
   path should open without error).

### Checklist

- [ ] `llm-wiki.yml` contains no `/Users/` prefix paths
- [ ] `wiki_path: .` present
- [ ] `memory_path` uses `~/` prefix
- [ ] Obsidian vault resolves correctly with updated config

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

   ```
   /wiki/
   ```

4. Commit the parent branch changes:

   ```bash
   git add .gitignore
   git commit -m "Plan 2.6 · Phase 3 — Untrack wiki/ from parent index

   wiki/ is now a standalone git repo; parent .gitignore entry added.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>"
   ```

5. Initialize the standalone repo inside `wiki/`:

   ```bash
   cd /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/wiki/wiki
   git init
   ```

6. Create the standalone `.gitignore`:

   ```
   .obsidian/workspace.json
   ```

7. Stage all content and create the initial commit:

   ```bash
   git add .
   git commit -m "Initial commit — InductiveKeyPaths wiki

   All markdown content migrated from wt/wiki branch tracking.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>"
   ```

### Checklist

- [ ] `git ls-files wiki/` in parent returns empty (nothing tracked)
- [ ] `wiki/` entry present in parent `.gitignore`
- [ ] Parent branch committed clean (`git status` clean in worktree root)
- [ ] `wiki/.git/` directory exists
- [ ] `wiki/.gitignore` contains `.obsidian/workspace.json`
- [ ] `git log --oneline` inside `wiki/` shows initial commit
- [ ] `git status` inside `wiki/` is clean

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
   git commit -m "Add Home.md — GitHub wiki landing page"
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

- [ ] `git remote -v` inside `wiki/` shows `origin git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`
- [ ] `Home.md` committed in standalone repo
- [ ] `git push` exits 0
- [ ] GitHub wiki tab at `https://github.com/rvsrvs/InductiveKeyPaths/wiki` shows content
- [ ] `Home.md` renders as landing page on GitHub

---

## Phase 5 — Script, Docs & CHANGELOG

### Goal

Provide `push-wiki.sh` for one-command publishing; document the workflow in
`wiki/README.md`; update `CHANGELOG.md` in the parent repo; commit all remaining
changes.

### Interfaces

- **Consumes:** Connected standalone repo (Phase 4)
- **Produces:** `wiki/push-wiki.sh`; `wiki/README.md`; CHANGELOG entry; parent branch
  PR on `wt/wiki`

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

   ```markdown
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

   1. Copy `llm-wiki.yml.template` → `llm-wiki.yml` and adjust `memory_path` if needed.
   2. Open Obsidian and set the vault to this directory.
   3. Add the remote: `git remote add origin git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`

   ## Obsidian

   Open Obsidian with this directory as the vault. `workspace.json` is gitignored to
   avoid noisy commits from pane/scroll state changes.
   ```

3. Commit `push-wiki.sh` and `README.md` to the standalone repo:

   ```bash
   cd wiki/
   git add push-wiki.sh README.md
   git commit -m "Add push-wiki.sh and README"
   git push origin HEAD:master
   ```

4. Add a CHANGELOG entry to `CHANGELOG.md` in the parent worktree root:

   ```markdown
   ## [Plan 2.6 — Phase 5] — 2026-07-18

   ### Context
   **Plan series:** Plan 2.6 (Standalone GitHub Wiki Repo).
   **Phase goal:** Script, docs, and CHANGELOG for wiki standalone repo migration.

   ### Added
   - `wiki/push-wiki.sh` — one-command publish script; stages, commits, and pushes to GitHub wiki
   - `wiki/README.md` — documents setup and push workflow
   - `wiki/Home.md` — GitHub wiki landing page (points to `index.md`)
   - `wiki/.gitignore` — ignores `.obsidian/workspace.json`

   ### Changed
   - `wiki/llm-wiki.yml` — `wiki_path` relativized to `.`; `memory_path` uses `~/` prefix
   - `.gitignore` (parent `wt/wiki` branch) — added `/wiki/` entry
   ```

5. Commit the CHANGELOG and open a PR on `wt/wiki` for the parent branch changes (the
   `git rm --cached` commit from Phase 3 and the CHANGELOG commit). Use `/gh-pr-create`.

### Checklist

- [ ] `wiki/push-wiki.sh` exists and is executable (`-rwxr-xr-x`)
- [ ] `wiki/README.md` exists with setup and publish instructions
- [ ] `push-wiki.sh` and `README.md` committed and pushed to GitHub wiki
- [ ] CHANGELOG entry added covering Phases 1–5
- [ ] Parent `wt/wiki` branch PR opened via `/gh-pr-create`
- [ ] `git status` clean in both repos

---

## Phase 6 — Commit & Tag

### Goal

Merge the `wt/wiki` branch PR and create the `0.2.6` annotated tag on master.

### Prerequisites

Phase 5 checklist all `[x]`; PR CI passing.

### Steps

1. Merge the PR using `/gh-pr-merge` (creates annotated tag `0.2.6` on the master merge
   commit).

2. Confirm tag:

   ```bash
   git fetch --tags
   git describe --tags origin/master
   ```

   Expected: `0.2.6`.

### Checklist

- [ ] PR merged to master
- [ ] Tag `0.2.6` present on master merge commit
- [ ] `git describe --tags origin/master` == `0.2.6`

---

## Open Questions

None — all interview groups A–G resolved before writing this plan.
