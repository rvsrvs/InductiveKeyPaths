# Design — Wiki as `wt/wiki` Orphan Branch with Artifact Archival Pipeline

> **Status:** design — approved, pending `plan-create`
> **Date:** 2026-08-03
> **Author:** Van Simmons (brainstormed with Claude)
> **Release (anticipated):** minor — new topology + skill updates, no library change

---

## 1. Background & motivation

The wiki for InductiveKeyPath lives at `InductiveKeyPath_wiki/` — a completely separate git
repository cloned from `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`. Wiki skills are
project-local (`.claude/skills/wiki-*/`), but they assume they are invoked from within the wiki
repo's directory (their path discipline uses `git rev-parse --show-toplevel` expecting the wiki
root). The result: wiki work requires a **separate Claude session** rooted in the wiki repo.

Two problems compound this:
1. Completed artifacts — landed plans, closed bugs, consumed design specs — accumulate in the main
   repo indefinitely. There is no archival path.
2. The pattern is ad hoc. There is no reusable standard for wiki-in-project setup.

This design establishes a **standard pattern** applicable across all projects:

- The project wiki lives on a **`wt/wiki` orphan branch** of the main repo, accessed via a
  pinned worktree at `.worktrees/wiki/`.
- All wiki skills resolve the wiki root via a shared helper, enabling single-session operation
  from any slot worktree.
- Completed artifacts (plans, bugs, specs) flow into the wiki via an **archival pipeline** and
  are eventually purged from the main repo.

This design supersedes the earlier wiki-federation split design
(`2026-07-29-wiki-federation-split-design.md`) for the IKP-local wiki topology. The Brain
hub / forest federation (cross-wiki linking) is not changed.

---

## 2. Repository topology

```
InductiveKeyPath/
  .git/                         ← shared object store + ref namespace
  .git/config                   ← wiki-github remote added here
  .worktrees/
    slot1/   ← wt/slot1         ← code plan work
    slot2/   ← wt/slot2         ← code plan work
    slot3/   ← wt/slot3
    slot4/   ← wt/slot4
    wiki/    ← wt/wiki          ← wiki content (NEW; already in CLAUDE.md table)
  plans/                        ← in-flight plans only (after Phase B)
  docs/specs/                   ← active specs only (after Phase B)
  ...
```

`wt/wiki` is an **orphan branch** — it shares the `.git` store but has zero commit ancestry
with `master` or any `wt/slot*` branch, exactly like `gh-pages`. Wiki commits never appear in
code branch history or PRs.

The GitHub wiki remote is registered once in the shared `.git/config`:

```
[remote "wiki-github"]
    url = git@github.com:rvsrvs/InductiveKeyPaths.wiki.git
    fetch = +refs/heads/*:refs/remotes/wiki-github/*
```

Publish from any context: `git push wiki-github wt/wiki:master`

---

## 3. Wiki root resolution — `lib/wiki-root.sh`

A single sourced helper replaces the `git rev-parse --show-toplevel` vault-root assumption in
all wiki skills. It works correctly from the main repo root **and** from any slot worktree:

```bash
#!/opt/homebrew/bin/bash
# lib/wiki-root.sh
# when: sourced by any wiki skill to locate the wt/wiki worktree
# usage: source lib/wiki-root.sh; echo "$WIKI_ROOT"
# approved: yes

GIT_COMMON_DIR=$(git rev-parse --git-common-dir)
if [[ "$GIT_COMMON_DIR" == ".git" ]]; then
    MAIN_ROOT="$(git rev-parse --show-toplevel)"
else
    MAIN_ROOT="$(dirname "$GIT_COMMON_DIR")"
fi
WIKI_ROOT="$MAIN_ROOT/.worktrees/wiki"
if [[ ! -d "$WIKI_ROOT" ]]; then
    echo "ERROR: wiki worktree not found at $WIKI_ROOT" >&2
    echo "Run: git worktree add .worktrees/wiki wt/wiki" >&2
    exit 1
fi
export WIKI_ROOT MAIN_ROOT
```

`git rev-parse --git-common-dir` returns `.git` (relative) from the main repo and an
absolute path to the shared `.git` directory from any worktree. `dirname` of that absolute
path is always the main repo root.

All wiki skills are updated to source this helper and use `$WIKI_ROOT` where they previously
used the git root. Git operations on wiki content use `git -C "$WIKI_ROOT"`.

---

## 4. Migration from the separate sibling repo

One-time setup (run in the main repo root):

```bash
# 1. Register the GitHub wiki as a named remote
git remote add wiki-github git@github.com:rvsrvs/InductiveKeyPaths.wiki.git

# 2. Fetch the existing wiki history as the wt/wiki branch
git fetch wiki-github master:wt/wiki

# 3. Create the pinned worktree
git worktree add .worktrees/wiki wt/wiki

# 4. Verify
ls .worktrees/wiki/   # should show Home.md, Content/, Optics/, etc.

# 5. Archive or delete InductiveKeyPath_wiki/
# (After verifying the worktree is correct)
```

Step 2 imports the full existing wiki commit history. The branch is unrelated to code branches
(orphan semantics preserved). The `InductiveKeyPath_wiki/` sibling repo is retired after
verification.

**CLAUDE.md update:** the `.worktrees/wiki` → `wt/wiki` row already exists in the worktree
table; no change needed there.

---

## 5. Archival pipeline

Completed artifacts flow into `.worktrees/wiki/` and are committed on `wt/wiki`. They never
touch code branches.

### 5.1 Artifact → wiki destination mapping

| Artifact | Archive trigger | Wiki namespace | Source deletion |
|---|---|---|---|
| `plans/*.md` with `> **Landed:**` | Plan lands (tag pushed) | `Reference/Plans/` | Phase B |
| `docs/specs/*.md` | Implementing plan lands | `Reference/Specs/` | Phase B |
| git-bug `kind:bug` (closed) | Bug transitions to closed | `Reference/Bugs/` | Phase B |

### 5.2 Atomic archival sequence

Because source deletion is irreversible, the archival step is ordered to never lose data:

```
1. Copy artifact to $WIKI_ROOT/<namespace>/<name>.md
2. git -C "$WIKI_ROOT" add <file>
3. git -C "$WIKI_ROOT" commit -m "Archive <kind>: <name>"
4. git push wiki-github wt/wiki:master        ← only after successful commit
5. [Phase B only] Delete source artifact from main repo + purge from git-bug
```

If step 4 fails, the archive commit is in `wt/wiki` locally but not pushed. The source
artifact is still intact. Re-running the archival step is idempotent (step 1 is a copy, not a
move; step 3 is a no-op if the file is already committed and unchanged).

Step 5 runs only after step 4 succeeds. This guarantees the wiki is the authoritative copy
before the source is destroyed.

**Partial Phase B failure:** if step 4 succeeds but step 5 (purge) fails, the artifact exists
in both the wiki and the source. This is the safe side of the failure: no data loss, just a
duplicate. Re-running the archival script detects the existing wiki commit (idempotent), skips
steps 1–4, and retries only the purge. Scripts must check for this condition before re-archiving.

### 5.3 Plan archival hook

`plan-tag-on-merge.sh` gains an optional archival step after the tag push:
- Archive `plans/<slug>.md` → `Reference/Plans/`
- Scan the plan file for a spec reference header (exact header format TBD at implementation time
  based on the current plan template); if a spec is referenced, archive it too
- Push the wiki

This is best-effort non-blocking (same pattern as the existing INDEX fill step).

### 5.4 Bug archival

A new `wiki-archive-bug.sh` script (invoked via `/wiki-ingest` or manually) takes a git-bug
ID, exports the bug as Markdown, writes it to `$WIKI_ROOT/Reference/Bugs/`, commits, and
pushes. Phase B adds the git-bug purge step after successful push.

---

## 6. Phase B — purge integration and `SOURCE=wiki` route (deferred)

Phase A (this plan's immediate scope) establishes the wiki worktree and archival pipeline as
**write-only**: artifacts are copied to the wiki and pushed, but sources are not yet deleted.

Phase B (a follow-on plan) adds:

1. **Source deletion after push** — `git rm plans/<slug>.md` on the current worktree branch
   after a successful wiki push; `git bug delete <id>` after successful bug archival.

2. **`SOURCE=wiki` in `plan-resolve.sh`** — a third route alongside `SOURCE=gitbug` and
   `SOURCE=file`. An archived plan resolves to its wiki page URL. Skills that currently read
   from git-bug or `plans/*.md` need a wiki read path.

3. **Skill audit** — every skill that reads plans, bugs, or specs must be evaluated:
   - Does it only read in-flight artifacts? (No change needed.)
   - Does it ever need to read completed/archived artifacts? (Needs SOURCE=wiki fallback.)
   - Skills in scope: `plan-resolve.sh`, `plan-project.sh`, `plan-lifecycle`, `phase-ledger`,
     `plan-implement.js`, `plan-archive`, `plan-land-prep.sh`, `plan-tag-on-merge.sh`.

Phase B is explicitly out of scope for the plan created from this design.

---

## 7. Obsidian vault path migration

The existing Obsidian vault is rooted at `InductiveKeyPath_wiki/`. After migration it moves to
`InductiveKeyPath/.worktrees/wiki/`. Obsidian's vault settings need updating to point at the
new path.

All wiki-maintenance scripts that operate on the vault root (`push-wiki.sh`,
`sync-github-wiki-slugs.sh`, `obsidian-github-slugs.sh`) already delegate to `wiki-root.sh`
after the path-discipline update in Phase A — they inherit the new path automatically. No
script-internal path constants need changing.

The slug hide/restore mechanism (generated `Namespace-Page.md` root aliases +
`git update-index --skip-worktree`) works identically on the new worktree path. The
`.gitconfig` `skip-worktree` bits are per-worktree, so they transfer cleanly when the worktree
is created from the fetched `wt/wiki` history.

---

## 8. Standard pattern for other projects

For any new project following this standard:

```bash
# 1. Enable wiki on the GitHub repo (UI)
# 2. Register remote
git remote add wiki-github git@github.com:<org>/<Repo>.wiki.git
# 3. Create orphan branch (fresh wiki) or import existing history
git switch --orphan wt/wiki && git commit --allow-empty -m "Init wiki"
# OR: git fetch wiki-github master:wt/wiki
# 4. Create worktree
git worktree add .worktrees/wiki wt/wiki
# 5. Add to CLAUDE.md worktree table
# | `.worktrees/wiki` | `wt/wiki` |
# 6. Copy lib/wiki-root.sh into project .claude/scripts/lib/
# 7. Open .worktrees/wiki/ as Obsidian vault
```

The full setup — GitHub wiki + Obsidian vault + namespace structure + slug aliases + wiki
skills — is non-trivial. A future **`/wiki-create` skill** will encapsulate this as a
repeatable process. See Section 9.

---

## 9. Future deliverables (out of scope for this plan)

### `wiki-create` skill

Setting up a project wiki to function as both a **GitHub wiki** (published, URL-addressable,
hyphen-slug alias layer) and a **good Obsidian brain** (namespace folders, hub-index routing,
frontmatter conventions, wikilink resolution) is complex enough that doing it by hand is error-
prone and non-repeatable. The `/wiki-create` skill will encapsulate this as a guided, repeatable
process:

- Register the `wiki-github` remote
- Fetch/create the `wt/wiki` orphan branch
- `git worktree add .worktrees/wiki wt/wiki`
- Scaffold the namespace structure (`Content/`, `Reference/`, `Tooling/`, `TypeTheory/`, etc.)
- Install `lib/wiki-root.sh` and the wiki skill suite
- Install slug-alias scripts and Obsidian config
- Update CLAUDE.md worktree table
- Point Obsidian at the new vault

The IKP wiki migration (this plan) produces the canonical reference implementation. The
`wiki-create` skill extracts the pattern from that implementation.

### Phase B — purge integration

Described in Section 6. Separate plan, depends on Phase A being stable.

---

## 10. Decisions

| # | Decision | Rationale |
|---|---|---|
| D1 | Orphan branch, not subtree | Wiki commits must not pollute code branch history or appear in PRs |
| D2 | `git-common-dir` for root resolution | Only reliable path from both main repo and worktrees |
| D3 | Archive-then-delete, not move | Never lose data if the wiki push fails |
| D4 | Phase A = write-only archival | Keeps Phase A shippable without breaking plan/bug skill suite |
| D5 | `plan-tag-on-merge.sh` as archive hook | Already the post-land integration point; best-effort non-blocking |
| D6 | `SOURCE=wiki` route deferred to Phase B | Full skill audit is a separate plan's scope |
| D7 | `wt/wiki` already in CLAUDE.md table | Pre-planned; no topology surprise |
