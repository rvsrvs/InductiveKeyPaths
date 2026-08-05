# Wiki as `wt/wiki` Orphan Branch with Archival Pipeline

> **Release:** patch
> **Landed:** _assigned at land_
> **Depends on:** _none_
> **Spec:** docs/specs/2026-08-03-wiki-worktree-archival-design.md

---

## Overview

This plan migrates the InductiveKeyPath wiki from a separate sibling repository
(`InductiveKeyPath_wiki/`) into the main repo as a `wt/wiki` orphan branch, accessible via a
pinned worktree at `.worktrees/wiki/`. A shared `lib/wiki-root.sh` helper replaces each wiki
skill's hard-coded `git rev-parse --show-toplevel` vault-root assumption, enabling wiki skills
to be invoked from any slot worktree within a single Claude session. The plan also establishes
a write-only artifact archival pipeline: landed plans, closed bugs, and consumed specs are
copied to the wiki and pushed, but source deletion is deferred to Phase B (a named follow-on
plan). The IKP migration serves as the canonical reference implementation for a future
`wiki-create` skill.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Wiki topology | Separate `InductiveKeyPath_wiki/` sibling repo | `wt/wiki` orphan branch + `.worktrees/wiki/` worktree |
| Wiki skill path discipline | `git rev-parse --show-toplevel` (assumes CWD = wiki root) | `lib/wiki-root.sh` (resolves correctly from any worktree or main repo) |
| Artifact archival | None | Write-only: archive → push; no source deletion |
| Phase B purge + `SOURCE=wiki` | Not implemented | Deferred to named follow-on plan |
| `wiki-create` skill | Not implemented | Deferred; this migration is its reference implementation |

### Unchanged behaviors

- All existing wiki content, namespace structure, and GitHub wiki URLs remain intact
- `push-wiki.sh` hide/restore slug alias mechanics unchanged (path updated, not logic)
- Brain hub / forest federation topology and `wiki-forest.json` registry unchanged
- All plan-tracking scripts (`plan-bug.sh`, `plan-resolve.sh`, etc.) unchanged
- All Swift source code, tests, and public API surface unchanged
- Obsidian wikilink conventions and hub-index routing unchanged

---

## Non-Goals

- Phase B purge integration: source deletion from main repo + git-bug, `SOURCE=wiki` route in `plan-resolve.sh`, full skill audit of every skill reading plans/bugs/specs
- `wiki-create` skill (this migration is its reference; skill authoring is a follow-on plan)
- Brain hub / forest federation changes
- Bulk backfill of existing `docs/specs/` and `plans/` into the wiki (archival runs forward from this plan; backfill is a manual operation)
- Any `Package.swift` dependency changes
- Changing wiki content, namespace structure, or Obsidian conventions

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `git fetch wiki-github master:wt/wiki` fails (auth issue) | Med | Fall back to `git switch --orphan wt/wiki` + `rsync` content copy from sibling |
| Obsidian skip-worktree bits for slug aliases do not transfer to new worktree path | Med | Re-run `obsidian-github-slugs.sh hide` from new worktree; treat as expected cleanup step in Phase 7 |
| Wiki skill tests break (test harness assumed CWD = wiki root) | Low | Test updates are scoped to Phase 4 alongside path discipline changes |
| `plan-tag-on-merge.sh` archival hook breaks existing land path | Med | Hook is best-effort non-blocking (matches existing INDEX fill pattern); failures logged but do not abort the tag push |

---

## Global Constraints

- bash-5 only (`#!/opt/homebrew/bin/bash`); no Python/Perl; JavaScript harness-only (`.claude/workflows/*.js`)
- All new shared scripts under `.claude/scripts/` must carry the three-field header (`# when:`, `# usage:`, `# approved:`)
- All git-bug store access routes through `with_store_lock` (existing invariant from `lib/gitbug-store-lock.sh`)
- NEVER push to `master`; NEVER merge as Claude
- Worktree branch discipline is immutable: `wt/wiki` is the wiki's permanent branch; no other worktree switches to it
- No `mapfile`/`readarray` in the raw agent tool shell
- Swift gate categories 1–4 (swiftformat, swiftlint) are N/A — this is a bash/infrastructure plan with no Swift source; bash phases substitute `shellcheck` + `script-review`
- Swift safety constraints (Swift 6 strict concurrency/Sendable, `-warnings-as-errors`, no Combine, no force unwraps, no `@escaping` outside macro targets) — N/A: no Swift source in this plan

---

## Session Discipline

**Worktree assignment is immutable for this plan. Never switch branches or hop between worktrees mid-phase or mid-session.**

| Phase(s) | Required worktree | Branch |
|---|---|---|
| 0, 1, 2, 3, 4, 5, 6, 8, 9 | Any slot worktree | `wt/slot1` – `wt/slot4` |
| 7 | Wiki worktree only | `wt/wiki` |

**Run the slot-phase guard (Phases 0–6, 8–9) or the wiki guard (Phase 7) at the top of each phase before any step. If the guard fails: stop, open the correct worktree's session, and restart from step 1 of the phase. Never bypass.**

Slot-phase guard (Phases 0, 1, 2, 3, 4, 5, 6, 8, 9):

```bash
_branch="$(git rev-parse --abbrev-ref HEAD)"
[[ "$_branch" =~ ^wt/slot[0-9]+$ ]] \
  || { echo "ERROR: this phase must run from a slot worktree (current: $_branch)"; exit 1; }
unset _branch
```

Phase 7 guard (wiki worktree only):

```bash
_branch="$(git rev-parse --abbrev-ref HEAD)"
[[ "$_branch" == "wt/wiki" ]] \
  || { echo "ERROR: Phase 7 must run from the wiki worktree (wt/wiki); current: $_branch"; exit 1; }
unset _branch
```

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Close bug `df8e73ad`; clean working tree |
| 1 | Register remote + create `wt/wiki` branch | `wiki-github` remote in `.git/config`; `wt/wiki` branch seeded from existing wiki history |
| 2 | Worktree creation + content verification | `.worktrees/wiki/` worktree; content matches sibling repo |
| 3 | `lib/wiki-root.sh` + bats tests | Shared path-resolution helper; tested from main repo root and slot worktree contexts |
| 4 | Wiki skill path discipline update | All 6 wiki skills source `wiki-root.sh`; all git ops use `git -C "$WIKI_ROOT"` |
| 5 | `wiki-archive-bug.sh` + bats tests | Atomic archive-then-push for closed `kind:bug` entries; idempotent re-run |
| 6 | `plan-tag-on-merge.sh` archival hook | Plans + associated specs archived on land; best-effort non-blocking |
| 7 | Obsidian vault path + sibling repo retirement | Obsidian vault updated to `.worktrees/wiki/`; `InductiveKeyPath_wiki/` retired (maintainer step) |
| 8 | Exports, Docs, CHANGELOG | `wiki-root.sh` + `wiki-archive-bug.sh` in INDEX; PROJECT.md updated; CHANGELOG entry |
| 9 | Commit & Tag | Plan commit; release kind recorded; version tag at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Orphan branch, not subtree | Wiki commits must not pollute code branch history or appear in code PRs | `git subtree` (mixed history), orphan branch (separate history), sibling path config (fragile) | Orphan branch: matches `gh-pages` pattern; code and wiki histories stay fully independent |
| D2 | `git-common-dir` for path resolution | `git rev-parse --show-toplevel` returns the worktree root, not the main repo root — differs between main repo and slot worktrees | `--show-toplevel` (wrong from worktrees), env vars (fragile), `--git-common-dir` (correct everywhere) | `git rev-parse --git-common-dir` + `dirname` gives the main repo root deterministically from any context |
| D3 | Archive-then-delete ordering | Source deletion is irreversible; wiki push can fail | Delete-then-archive (data loss risk), atomic transaction (unavailable in git), archive-then-delete (safe) | Copy → commit → push → only then delete; partial Phase B failure leaves a duplicate (safe side); re-run detects existing commit and skips re-archive |
| D4 | Phase A = write-only archival | Phase B (purge + `SOURCE=wiki` + full skill audit) is commensurate with a separate plan | Bundle A+B (too large, risky), A then B (independently shippable) | Phase A establishes the pipeline; Phase B extends it once A is stable |
| D5 | `plan-tag-on-merge.sh` as archive hook | Already the post-merge integration point; best-effort non-blocking is the established pattern | New standalone script, extend land-prep, extend tag-on-merge | Extend `plan-tag-on-merge.sh`: archive step after tag push, same non-blocking pattern as existing INDEX fill |
| D6 | Bug export format: `--field` selectors + `--format json` → Markdown template | `git bug bug show` default output is indented text, not Markdown; `--field description` is not a valid selector | Raw `git bug show` (unrendered), `--format json` + jq (fragile schema), `--field` selectors (stable) | `--field labels` for title/status/labels; description via `--format json \| jq -r '.comments[0].message // ""'`; assembled into a shell-heredoc Markdown page |

### D1 — Orphan branch, not subtree

`git subtree` embeds wiki content as a subdirectory in code branches. Every wiki commit
then appears in `wt/slot*` history and would show up in code PRs — violating the
single-purpose-per-worktree discipline the project enforces. A sibling repo with a path-config
pointer solves session friction but is fragile across machines and doesn't generalize cleanly.
The orphan branch pattern mirrors `gh-pages`: same `.git` object store, zero commit ancestry
with code branches. The `wt/wiki` entry already appears in the CLAUDE.md worktree table,
making this the pre-planned approach.

### D2 — `git-common-dir` for path resolution

From `.worktrees/slot2/`, `git rev-parse --show-toplevel` returns
`.../InductiveKeyPath/.worktrees/slot2` — the worktree root, not the main repo root. From
the main repo it returns `.../InductiveKeyPath`. These differ, so a naive
`$(git rev-parse --show-toplevel)/.worktrees/wiki` path is wrong from any slot worktree.
`git rev-parse --git-common-dir` returns `.git` (relative) from the main repo and an
absolute path to the shared `.git` directory from any worktree; `dirname` of that absolute
path is always the main repo root.

```bash
GIT_COMMON_DIR=$(git rev-parse --git-common-dir)
if [[ "$GIT_COMMON_DIR" == ".git" ]]; then
    MAIN_ROOT="$(git rev-parse --show-toplevel)"
else
    MAIN_ROOT="$(dirname "$GIT_COMMON_DIR")"
fi
WIKI_ROOT="$MAIN_ROOT/.worktrees/wiki"
```

### D3 — Archive-then-delete ordering

The archival sequence is strictly ordered: (1) copy artifact to wiki, (2) commit in wiki
worktree, (3) push to `wiki-github`, (4) only after successful push, delete the source.
If step 3 fails, the source is intact — no data loss. If step 4 (Phase B source deletion)
fails after a successful push, the artifact exists in both places — the safe side of
partial failure. Scripts detecting an existing wiki commit for the same artifact skip
steps 1–3 and retry only the deletion.

### D4 — Phase A = write-only archival

Phase B scope — `git bug delete`, `git rm plans/*.md`, `SOURCE=wiki` route in
`plan-resolve.sh`, and full audit of every skill reading plans/bugs/specs — is
commensurate with a separate plan. Bundling it here risks stalling Phase A on skill audit
complexity. Phase A lands a usable pipeline immediately; Phase B extends it once Phase A
is stable and the archival flow is validated.

### D5 — `plan-tag-on-merge.sh` as archive hook

`plan-tag-on-merge.sh` is the bot's post-merge integration point. It already runs
best-effort non-blocking steps (store cutover, INDEX fill). Adding the archival step there
follows the established pattern without a new hook or maintainer procedure changes. The
step is guarded against an absent wiki worktree and is opt-out (same default-skip posture
as `--index-fill`), so it can be extended in Phase B without changing the land interface.

### D6 — Bug export format: `--field` selectors → Markdown template

`git bug bug show` default output is plain indented text with human-aligned columns — not
valid Markdown. Using `--field` selectors (`--field title`, `--field status`, `--field labels`)
produces discrete string values for metadata fields. The bug description is not available via
`--field`; extract it via `--format json | jq -r '.comments[0].message // ""'`. These values
are assembled into a well-formed Markdown page via a shell heredoc. This decision resolves
Open Question Q1.

---

## Architectural Notes

See the [Decision Log](#decision-log) above (D1–D6) for the key design decisions governing
this plan: D1 (orphan-branch topology), D2 (`git-common-dir` path resolution for cross-worktree
portability), D3 (archive-then-delete ordering to prevent data loss), D4 (phase A/B split for
independent shippability), D5 (`plan-tag-on-merge.sh` archival hook placement), D6 (bug-to-Markdown
export format using `--field` selectors).

---

## Phase 0 — Housekeeping

### Goal

Close bug `df8e73ad` (wiki-ingest forest write roots — resolved by this plan's
`lib/wiki-root.sh`) and confirm a clean working tree before Phase 1. The bug closure
is placed in Phase 0 (rather than Phase 1 Prerequisites) because it is a mutating
git-bug store operation that warrants its own commit gate before implementation begins,
following the plan-template convention for pre-implementation housekeeping.

### Interfaces

- **Consumes:** open bug `df8e73ad` in git-bug
- **Produces:** bug `df8e73ad` closed; clean working tree

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Prior plan's final phase checklist complete `[x]` (or none if first plan on this branch).

### Steps

1. Run `git status` — confirm working tree is clean, or stage and commit any leftover files
   from the prior plan with a `Phase 0 — Housekeeping` commit message naming this plan's label.

2. Close bug `df8e73ad` under `with_store_lock`:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"
   with_gitbug_lock git bug bug status close df8e73ad
   with_gitbug_lock git bug bug comment new df8e73ad --message "Closed: resolved by lib/wiki-root.sh in plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline"
   ```

3. Confirm the working tree is clean. Do **not** create a release tag here.

### Checklist

- [x] Working tree clean after any leftover commit
- [x] Bug `df8e73ad` closed in git-bug (status = closed)
- [x] No annotated release tag created in this phase
- [x] `code-review` skill (low effort) run on any changed files; violations fixed

---

## Phase 1 — Register Remote and Create `wt/wiki` Branch

### Goal

Register the GitHub wiki as the `wiki-github` remote and seed the `wt/wiki` orphan branch
from the existing wiki's commit history.

### Interfaces

- **Consumes:** `InductiveKeyPath_wiki/` sibling repo (for remote URL confirmation + default branch detection); CLAUDE.md `wt/wiki` table entry (already present)
- **Produces:** `wiki-github` remote entry in shared `.git/config`; `wt/wiki` local branch carrying the full GitHub wiki history

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 0 checklist all `[x]`.

### Steps

1. Register the `wiki-github` remote in the shared `.git/config` (idempotent):

   ```bash
   git remote get-url wiki-github 2>/dev/null \
     || git remote add wiki-github git@github.com:rvsrvs/InductiveKeyPaths.wiki.git
   ```

2. Fetch the wiki's `master` branch as `wt/wiki`:

   ```bash
   git fetch wiki-github master:wt/wiki
   ```

   **Fallback** if fetch fails (auth issue): create an orphan branch and import content
   manually in Phase 2. **Must run via `git -C <main-repo-root>` — never switch branches
   inside a slot worktree (prohibited by CLAUDE.md).** Use `git -C` to target the main repo
   root without affecting the current worktree's HEAD:

   ```bash
   GIT_COMMON_DIR=$(git rev-parse --git-common-dir)
   if [[ "$GIT_COMMON_DIR" == ".git" ]]; then
       MAIN_ROOT="$(git rev-parse --show-toplevel)"
   else
       MAIN_ROOT="$(dirname "$GIT_COMMON_DIR")"
   fi
   git worktree add --orphan "$MAIN_ROOT/.worktrees/wiki" wt/wiki
   ```

3. Verify the branch exists with the expected history:

   ```bash
   git log --oneline wt/wiki | head -5
   # Expected: recent wiki commits, or the orphan seed commit if fallback was used
   ```

### Checklist

- [x] `wiki-github` remote present in `.git/config` with URL `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`
- [x] `wt/wiki` branch exists locally
- [x] `git log --oneline wt/wiki | head -5` shows expected commits
- [x] No code branch (`master`, `wt/slot*`) was modified by any step
- [x] `code-review` skill: N/A — no files written to the code branch in this phase; skip unconditionally

---

## Phase 2 — Worktree Creation and Content Verification

### Goal

Create the `.worktrees/wiki/` pinned worktree on `wt/wiki` and verify its content matches
the current sibling repo.

### Interfaces

- **Consumes:** `wt/wiki` branch (Phase 1)
- **Produces:** `.worktrees/wiki/` worktree; content verified against sibling

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 1 checklist all `[x]`.

### Steps

1. Derive the main repo root and create the pinned worktree (Phase 2 runs from a slot
   worktree where `--show-toplevel` returns the worktree path — use the D2 pattern):

   ```bash
   GIT_COMMON_DIR=$(git rev-parse --git-common-dir)
   if [[ "$GIT_COMMON_DIR" == ".git" ]]; then
       MAIN_ROOT="$(git rev-parse --show-toplevel)"
   else
       MAIN_ROOT="$(dirname "$GIT_COMMON_DIR")"
   fi
   git worktree add "$MAIN_ROOT/.worktrees/wiki" wt/wiki
   ```

2. Verify expected top-level files and namespaces:

   ```bash
   ls "$MAIN_ROOT/.worktrees/wiki/"
   # Expected: Home.md, Content/, Optics/, Reference/, Tooling/, TypeTheory/, Learning/, People/
   ```

3. Spot-check `Home.md` matches the sibling (set `WIKI_SIBLING_PATH` to the sibling repo
   path before running; it defaults to the machine-local path as a fallback):

   ```bash
   WIKI_SIBLING_PATH="${WIKI_SIBLING_PATH:-/Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki}"
   diff "$MAIN_ROOT/.worktrees/wiki/Home.md" \
        "${WIKI_SIBLING_PATH}/Home.md"
   ```

   If the orphan fallback was used in Phase 1, import content from the sibling now:

   ```bash
   WIKI_SIBLING_PATH="${WIKI_SIBLING_PATH:-/Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki}"
   rsync -a --exclude='.git' \
     "${WIKI_SIBLING_PATH}/" \
     "$MAIN_ROOT/.worktrees/wiki/"
   git -C "$MAIN_ROOT/.worktrees/wiki" add -A
   git -C "$MAIN_ROOT/.worktrees/wiki" commit -m "Import wiki content from sibling repo"
   git -C "$MAIN_ROOT/.worktrees/wiki" push wiki-github wt/wiki:master
   ```

4. Confirm the invoking worktree's branch is unchanged:

   ```bash
   git branch --show-current   # must still be wt/slot2 (or whichever slot is active)
   ```

### Checklist

- [ ] `$MAIN_ROOT/.worktrees/wiki/` directory exists and `git worktree list` shows it on `wt/wiki`
- [ ] `Home.md` and expected namespace directories present
- [ ] Content matches the sibling repo (or was imported from it)
- [ ] `git -C "$MAIN_ROOT/.worktrees/wiki" log --oneline -1` shows a commit on `wt/wiki`
- [ ] Current branch on the invoking worktree is unchanged
- [ ] `code-review` skill: N/A — no files written to the code branch in this phase; skip unconditionally

---

## Phase 3 — `lib/wiki-root.sh` + bats Tests

### Goal

Write the shared `lib/wiki-root.sh` path-resolution helper and verify it resolves
`WIKI_ROOT` correctly from both the main repo root and a slot worktree context.

### Interfaces

- **Consumes:** `.worktrees/wiki/` worktree (Phase 2)
- **Produces:** `.claude/scripts/lib/wiki-root.sh`; `.claude/scripts/tests/wiki-root.bats`

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 2 checklist all `[x]`.

### Steps

1. Write `.claude/scripts/lib/wiki-root.sh`:

   ```bash
   #!/opt/homebrew/bin/bash
   # when: sourced by any wiki skill to locate the wt/wiki worktree from any session context
   # usage: source lib/wiki-root.sh && echo "$WIKI_ROOT"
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

2. Write `.claude/scripts/tests/wiki-root.bats` covering:
   - Sourcing from the main repo root resolves `WIKI_ROOT` to `.../InductiveKeyPath/.worktrees/wiki`
   - Sourcing from a slot worktree (`cd .worktrees/slot2/`) resolves the same `WIKI_ROOT`
   - Both values of `MAIN_ROOT` are equal
   - Fails with a clear error message when the wiki worktree does not exist (use a temp path)

3. Run bats:

   ```bash
   /opt/homebrew/bin/bats .claude/scripts/tests/wiki-root.bats
   ```

4. Run `shellcheck` on the script and its bats test file:

   ```bash
   shellcheck .claude/scripts/lib/wiki-root.sh .claude/scripts/tests/wiki-root.bats
   ```

5. Run `script-review` skill on `.claude/scripts/lib/wiki-root.sh`.

### Checklist

- [ ] `.claude/scripts/lib/wiki-root.sh` written with three-field header and bash-5 shebang
- [ ] bats tests written; all pass (`bats wiki-root.bats` exits 0)
- [ ] `shellcheck` reports zero issues on `wiki-root.sh` and `wiki-root.bats`
- [ ] `script-review` passed
- [ ] Verified by: `bats .claude/scripts/tests/wiki-root.bats` exits 0 from both main repo and slot worktree CWD
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Wiki Skill Path Discipline Update

### Goal

Update all six wiki skills to source `lib/wiki-root.sh` and use `$WIKI_ROOT` instead of
`git rev-parse --show-toplevel`, enabling single-session invocation from any slot worktree.

### Interfaces

- **Consumes:** `.claude/scripts/lib/wiki-root.sh` (Phase 3); existing skills: `wiki-audit`, `wiki-ingest`, `wiki-lint`, `wiki-maintenance`, `wiki-standards`, `wiki-query`; `push-wiki.sh` (PKG_ROOT four-level relative path fix, lines 22–28); `wiki-forest-sync.sh` (WIKI path fix, line 12)
- **Produces:** updated wiki skills; no remaining vault-root assumptions; all git operations on wiki content use `git -C "$WIKI_ROOT"`

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 3 checklist all `[x]`.

### Steps

1. For each skill, audit every `git rev-parse --show-toplevel` call and every path that assumes
   CWD = wiki root. Two patterns are known to break silently after the move to `.worktrees/wiki/`
   and must be fixed explicitly:
   - **`push-wiki.sh` lines 22–28**: uses `SCRIPT_DIR/../../../..` (four-level relative) to
     derive `PKG_ROOT`, then checks for `${PKG_ROOT}/wiki/.git`. Replace with `lib/wiki-root.sh`
     and use `$WIKI_ROOT` directly.
   - **`wiki-forest-sync.sh` line 12**: sets `WIKI="${ROOT}/wiki"` where
     `ROOT=$(git rev-parse --show-toplevel)`. From a slot worktree `ROOT` is the worktree path,
     not the main repo root — `wiki/` will not exist there. Replace with `$WIKI_ROOT` from
     `wiki-root.sh`.

   Replace the vault-root resolution pattern in each script with:

   ```bash
   REPO=$(git rev-parse --show-toplevel)   # worktree root (for .claude/ skill-local paths)
   source "$REPO/.claude/scripts/lib/wiki-root.sh"
   # $MAIN_ROOT exported by wiki-root.sh — main repo root, correct from any context
   # wiki content paths now use $WIKI_ROOT
   # all wiki git operations: git -C "$WIKI_ROOT" <subcommand>
   ```

2. Update any hardcoded references to the sibling repo path
   (`/Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki/`) in skill scripts or their references.

3. Update any wiki skill test harnesses that invoke scripts expecting CWD = wiki root.

4. Run `shellcheck` on each modified script.

5. Run `script-review` on each modified script.

6. Smoke-test from a slot worktree (invoke from the worktree's CWD using absolute paths — never
   use a relative `cd`):

   ```bash
   SLOT_ROOT="$(git rev-parse --show-toplevel)"   # absolute path to current slot worktree
   source "$SLOT_ROOT/.claude/scripts/lib/wiki-root.sh" \
     && echo "WIKI_ROOT=$WIKI_ROOT"
   # Expected: WIKI_ROOT=<main-repo-root>/.worktrees/wiki — no error
   ```

### Checklist

- [ ] `wiki-audit` updated; no `--show-toplevel` vault-root assumption remains
- [ ] `wiki-ingest` updated; no `--show-toplevel` vault-root assumption remains
- [ ] `wiki-lint` updated; no `--show-toplevel` vault-root assumption remains
- [ ] `wiki-maintenance` updated; no `--show-toplevel` vault-root assumption remains
- [ ] `wiki-standards` updated; no `--show-toplevel` vault-root assumption remains
- [ ] `wiki-query` updated; no `--show-toplevel` vault-root assumption remains
- [ ] `push-wiki.sh` PKG_ROOT relative path (lines 22–28) replaced with `$WIKI_ROOT` from `wiki-root.sh`
- [ ] `wiki-forest-sync.sh` line 12 `$WIKI` replaced with `$WIKI_ROOT` from `wiki-root.sh`
- [ ] `shellcheck` clean on all modified scripts
- [ ] `script-review` passed on all modified scripts
- [ ] Smoke-test: wiki skill resolves `WIKI_ROOT` from slot2 worktree context
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — `wiki-archive-bug.sh` + bats Tests

### Goal

Write `wiki-archive-bug.sh`: export a closed `kind:bug` entry as Markdown, commit it to
`$WIKI_ROOT/Reference/Bugs/`, and push to `wiki-github` — atomic ordering enforced,
idempotent re-run, no source deletion.

### Interfaces

- **Consumes:** `lib/wiki-root.sh` (Phase 3); `lib/gitbug-store-lock.sh`; closed `kind:bug` git-bug entries
- **Produces:** `.claude/scripts/wiki-archive-bug.sh`; `.claude/scripts/tests/wiki-archive-bug.bats`; `Reference/Bugs/` namespace seeded in wiki

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 4 checklist all `[x]`.

### Steps

1. Write `.claude/scripts/wiki-archive-bug.sh` following the atomic archive sequence:
   copy → commit → push; push must succeed before any follow-on source deletion.

   The script structure (heredoc content contains Markdown — see template note below):

<!-- markdownlint-disable MD001 MD023 MD025 MD040 -->
```bash
#!/opt/homebrew/bin/bash
# when: archive a closed kind:bug entry to the wiki Reference/Bugs/ namespace
# usage: wiki-archive-bug.sh <bug-id>
# approved: yes

set -euo pipefail
REPO=$(git rev-parse --show-toplevel)
source "$REPO/.claude/scripts/lib/wiki-root.sh"
source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"

BUG_ID="${1:?usage: wiki-archive-bug.sh <bug-id>}"
DEST="$WIKI_ROOT/Reference/Bugs"
mkdir -p "$DEST"

SLUG=$(with_store_lock git bug bug show "$BUG_ID" --field shortId)
OUTFILE="$DEST/${SLUG}.md"

# Idempotent: skip commit if file already present and committed
if git -C "$WIKI_ROOT" ls-files --error-unmatch "Reference/Bugs/${SLUG}.md" 2>/dev/null; then
    echo "Already archived: $OUTFILE — skipping commit, retrying push"
else
    TITLE=$(with_store_lock git bug bug show "$BUG_ID" --field title)
    STATUS=$(with_store_lock git bug bug show "$BUG_ID" --field status)
    LABELS=$(with_store_lock git bug bug show "$BUG_ID" --field labels)
    DESCRIPTION=$(with_store_lock git bug bug show "$BUG_ID" --format json | jq -r '.comments[0].message // ""')
    cat > "$OUTFILE" <<EOFMD
# Bug: ${TITLE}

**ID:** ${SLUG}
**Status:** ${STATUS}
**Labels:** ${LABELS}

## Description

${DESCRIPTION}
EOFMD
    git -C "$WIKI_ROOT" add "Reference/Bugs/${SLUG}.md"
    git -C "$WIKI_ROOT" commit -m "Archive bug ${SLUG}"
fi

# push before any follow-on source deletion
git -C "$WIKI_ROOT" push wiki-github wt/wiki:master
```
<!-- markdownlint-enable MD001 MD023 MD025 MD040 -->

1. Write `.claude/scripts/tests/wiki-archive-bug.bats` covering:
   - Happy path: archives a bug and pushes (use a fixture Markdown file; mock the git-bug call)
   - Idempotent: re-run on an already-archived bug skips commit and retries push
   - Missing bug ID: exits with usage error
   - Push failure: script exits non-zero (source left intact)

2. Run bats; run `shellcheck` on both `wiki-archive-bug.sh` and `wiki-archive-bug.bats`; run `script-review`.

### Checklist

- [ ] `wiki-archive-bug.sh` written with three-field header and bash-5 shebang
- [ ] Atomic ordering enforced: push is step 3 (D3 ordering: copy → commit → push); no deletion in `wiki-archive-bug.sh` (deletion is Phase B only)
- [ ] Idempotent: re-run detects existing committed file and skips re-commit
- [ ] bats tests written; all pass
- [ ] `shellcheck` clean on `wiki-archive-bug.sh` and `wiki-archive-bug.bats`
- [ ] `script-review` passed
- [ ] Verified by: `bats .claude/scripts/tests/wiki-archive-bug.bats` exits 0
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — `plan-tag-on-merge.sh` Archival Hook

### Goal

Extend `plan-tag-on-merge.sh` with a best-effort non-blocking step that archives the landed
`plans/<slug>.md` and its associated spec (if referenced) to the wiki after the tag is pushed.

### Interfaces

- **Consumes:** `lib/wiki-root.sh` (Phase 3); `plan-tag-on-merge.sh` (existing); `plans/<slug>.md`
- **Produces:** updated `plan-tag-on-merge.sh`; `Reference/Plans/` and `Reference/Specs/` namespaces populated on each future land

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 5 checklist all `[x]`.

### Steps

1. Locate the best-effort non-blocking block in `plan-tag-on-merge.sh` (alongside the
   existing INDEX fill step).

2. Add a `wiki_archive_plan` function that:
   - Derives the wiki worktree path **before** sourcing `lib/wiki-root.sh` (the guard cannot
     use `$WIKI_ROOT` — that variable is only defined after sourcing); use the D2 pattern
     to compute the path independently, then guard on it:

     ```bash
     _GCD=$(git rev-parse --git-common-dir)
     [[ "$_GCD" == ".git" ]] && _MROOT=$(git rev-parse --show-toplevel) \
         || _MROOT=$(dirname "$_GCD")
     [[ -d "$_MROOT/.worktrees/wiki" ]] || { unset _GCD _MROOT; return 0; }
     source "$_MROOT/.claude/scripts/lib/wiki-root.sh"
     unset _GCD _MROOT
     ```

     Skips silently if the wiki worktree is absent (e.g., fresh clones before wiki setup)
   - Copies `plans/<slug>.md` → `$WIKI_ROOT/Reference/Plans/<slug>.md`
   - Scans the plan file for a line matching `docs/specs/` to find a referenced spec; if
     found, copies it to `$WIKI_ROOT/Reference/Specs/`
   - Commits both in a single `git -C "$WIKI_ROOT"` commit
   - Runs `git -C "$WIKI_ROOT" push wiki-github wt/wiki:master`
   - Any failure is caught, logged to stderr, and does not abort the land

3. Wire `wiki_archive_plan "$PLAN"` into the best-effort block. (`$PLAN` is the in-scope
   shell variable set at line 113 of `plan-tag-on-merge.sh`; `$PLAN_LABEL` is only an
   echoed output key and is never defined as a variable.)

4. Run `shellcheck`; run `script-review` on the modified script.

5. Run the existing `plan-tag-on-merge.sh` bats suite — it must still pass with no changes
   to the passing/failing conditions.

### Checklist

- [ ] `wiki_archive_plan` function added; guarded against absent wiki worktree
- [ ] Spec detection uses a grep heuristic (lines matching `docs/specs/`), not a hardcoded header
- [ ] Push is the final step before any future Phase B source deletion
- [ ] Any failure is caught and logged; it does not abort or change the exit code of the tag push
- [ ] Existing `plan-tag-on-merge.sh` bats suite passes unchanged
- [ ] New bats cases for `wiki_archive_plan`: silent skip when wiki worktree absent; non-blocking on push failure; push occurs before any Phase B source deletion
- [ ] `shellcheck` clean on modified script
- [ ] `script-review` passed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — Obsidian Vault Path + Sibling Repo Retirement

### Goal

Update Obsidian to use `.worktrees/wiki/` as the vault, verify the slug alias scripts work
from the new path, and retire the `InductiveKeyPath_wiki/` sibling repo.

### Interfaces

- **Consumes:** `.worktrees/wiki/` worktree (Phase 2); `obsidian-github-slugs.sh`; `push-wiki.sh`
- **Produces:** Obsidian vault pointing at new path; slug scripts verified; sibling repo archived

### Prerequisites

**Worktree:** wiki (`wt/wiki`) — run the Phase 7 guard from [Session Discipline](#session-discipline) before any step. Open the wiki worktree session; do not run this phase from a slot worktree.

Phase 6 checklist all `[x]`.

### Steps

1. **(Manual — maintainer)** In Obsidian → Settings → Vaults: remove the old vault path
   (`InductiveKeyPath_wiki/`) and add `.worktrees/wiki/` as the replacement vault.

2. Verify slug alias scripts work from the new path (Phase 7 runs from the `wt/wiki` worktree
   where `--show-toplevel` returns the wiki worktree path — use the D2 pattern to reach the
   main repo's `.claude/` directory):

   ```bash
   GIT_COMMON_DIR=$(git rev-parse --git-common-dir)
   if [[ "$GIT_COMMON_DIR" == ".git" ]]; then
       MAIN_ROOT="$(git rev-parse --show-toplevel)"
   else
       MAIN_ROOT="$(dirname "$GIT_COMMON_DIR")"
   fi
   source "$MAIN_ROOT/.claude/scripts/lib/wiki-root.sh"
   /opt/homebrew/bin/bash \
     "$MAIN_ROOT/.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh" hide
   /opt/homebrew/bin/bash \
     "$MAIN_ROOT/.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh" restore
   ```

   If skip-worktree bits did not transfer, `hide` resets them correctly for the new worktree.

3. Dry-run publish to verify the full push pipeline:

   ```bash
   /opt/homebrew/bin/bash \
     "$MAIN_ROOT/.claude/skills/wiki-maintenance/scripts/push-wiki.sh" --dry-run
   ```

4. **(Manual — maintainer)** Retire the sibling repo once the worktree is confirmed correct
   and has been pushed:

   ```bash
   # Archive (preferred — recoverable):
   mv /Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki \
      /Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki.archive
   # Or delete if confident:
   # rm -rf /Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki
   ```

### Checklist

- [ ] Obsidian vault path updated to `.worktrees/wiki/` (manual)
- [ ] `obsidian-github-slugs.sh hide` and `restore` complete without error from new path
- [ ] `push-wiki.sh --dry-run` succeeds from any slot worktree context
- [ ] `InductiveKeyPath_wiki/` sibling repo archived or deleted (manual)
- [ ] `shellcheck` clean on any scripts modified during this phase
- [ ] `script-review` run on any scripts modified during this phase
- [ ] `code-review` skill (low effort) run on any modified scripts; violations fixed

---

## Phase 8 — Exports, Docs, CHANGELOG

### Goal

Update the script index, PROJECT.md, and CHANGELOG to reflect the new wiki topology and
the new scripts introduced by this plan.

### Interfaces

- **Consumes:** all prior phases complete; `build-executable-index.sh`
- **Produces:** updated `.claude/scripts/INDEX.md`, `.claude/PROJECT.md`, `CLAUDE.md` (if needed), `CHANGELOG.md`

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step. Switch back from the wiki worktree session after Phase 7.

Phase 7 checklist all `[x]`.

### Steps

1. Regenerate the script index to include `wiki-root.sh` and `wiki-archive-bug.sh`:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/scripts/build-executable-index.sh"
   ```

   Confirm `--check` exits 0 (INDEX.md reflects the current script set).

2. Update the **Wiki federation** section of `.claude/PROJECT.md` to describe the new topology:
   `wt/wiki` orphan branch, `.worktrees/wiki/` worktree, `wiki-github` remote, `lib/wiki-root.sh`
   as the path discipline helper. Remove references to `InductiveKeyPath_wiki/`.

3. Update `CLAUDE.md` if the wiki federation blurb references the old sibling repo path.

4. Run `/context-review`; resolve all Must-fix items before proceeding.
   - CLAUDE.md must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.

5. Add a CHANGELOG entry:
   - Wiki migrated from `InductiveKeyPath_wiki/` sibling repo to `wt/wiki` orphan branch + `.worktrees/wiki/` worktree
   - `lib/wiki-root.sh` shared path-resolution helper; enables single-session wiki skill invocation
   - All 6 wiki skills updated to source `wiki-root.sh`
   - `wiki-archive-bug.sh`: atomic archive-then-push for closed `kind:bug` entries (Phase A — write-only)
   - `plan-tag-on-merge.sh` extended with best-effort archival hook for plans + specs

6. Run `markdownlint-cli2` on all modified markdown files.

7. Run `script-review` final check on `wiki-root.sh` and `wiki-archive-bug.sh`.

### Checklist

- [ ] `build-executable-index.sh --check` exits 0; `INDEX.md` includes `wiki-root.sh` and `wiki-archive-bug.sh`
- [ ] `PROJECT.md` wiki federation section updated; no references to old sibling repo path
- [ ] `CLAUDE.md` full overview-table audit: wiki references updated (sibling-repo path → `.worktrees/wiki/`); `lib/wiki-root.sh` and `wiki-archive-bug.sh` rows added if the overview table covers new shared scripts; stale skill references removed
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] CHANGELOG entry added covering all phases
- [ ] `markdownlint-cli2` clean on all modified markdown
- [ ] `script-review` final check passed on new scripts
- [ ] `code-review` skill (low effort) run; violations fixed
- [ ] All new public symbols have DocC comments: N/A — no public Swift symbols
- [ ] `Vision.md` reflects current API: N/A — no Swift API change
- [ ] `swiftformat .` run; reformatted files staged: N/A — no Swift source
- [ ] `swiftlint` reports zero violations: N/A — no Swift source
- [ ] New skills created via `skill-creator`; `CLAUDE.md` updated: N/A — no new skills (`wiki-create` deferred to follow-on plan)
- [ ] Evolution-series overall-progress table: N/A — bash/infrastructure plan; no Swift public API change

---

## Phase 9 — Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not created
here — it is computed at land from the `Release: patch` header and origin's max tag.

### Prerequisites

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 8 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit:

   ```text
   Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline · Phase 9 — Commit & Tag

   Migrates wiki to wt/wiki orphan branch + .worktrees/wiki/; adds lib/wiki-root.sh for
   context-independent path resolution from any slot worktree; updates all 6 wiki skills;
   adds wiki-archive-bug.sh atomic archival pipeline; extends plan-tag-on-merge.sh with
   best-effort archival hook for plans + specs (Phase A — write-only, no source deletion).
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch. Land path stamps the version.

### Checklist

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

- **Q1:** ~~TBD.~~ **Resolved by D6:** use `--field` selectors for title, status, and labels; extract description via `--format json | jq -r '.comments[0].message // ""'`; assembled into a Markdown template via shell heredoc.
- **Q2:** The spec reference detection in Phase 6 uses a grep heuristic (lines matching `docs/specs/`). Confirm the exact pattern against current plan file conventions during Phase 6 implementation.
- **Q3:** `git remote add wiki-github` writes to the shared `.git/config`, accessible from all worktrees. Confirm during Phase 1 that all worktrees can resolve and push via `wiki-github` after this remote is added.
