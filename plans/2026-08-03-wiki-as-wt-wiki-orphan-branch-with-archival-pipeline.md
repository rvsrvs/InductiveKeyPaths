# Wiki as `wt/wiki` Orphan Branch with Archival Pipeline

> **Release:** patch
> **Landed:** 0.3.44
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

This plan migrates the InductiveKeyPath wiki from a separate sibling repository
(`InductiveKeyPath_wiki/`) into the main repo as a `wt/wiki` orphan branch, accessible via a
pinned worktree at `.worktrees/wiki/`. A shared `lib/wiki-root.sh` helper replaces each wiki
skill's hard-coded `git rev-parse --show-toplevel` vault-root assumption, enabling wiki skills
to be invoked from any slot worktree within a single Claude session. The plan also establishes
a write-only artifact archival pipeline: landed plans, closed bugs, and consumed specs are
copied to the wiki and pushed, but source deletion is deferred to Phase B (a named follow-on
plan). The IKP migration serves as the canonical reference implementation for a future
`wiki-create` skill.

| | Prior plan end state | This plan end state |
|---|---|---|
| Wiki topology | Separate `InductiveKeyPath_wiki/` sibling repo | `wt/wiki` orphan branch + `.worktrees/wiki/` worktree |
| Wiki skill path discipline | `git rev-parse --show-toplevel` (assumes CWD = wiki root) | `lib/wiki-root.sh` (resolves correctly from any worktree or main repo) |
| Artifact archival | None | Write-only: archive → push; no source deletion |
| Phase B purge + `SOURCE=wiki` | Not implemented | Deferred to named follow-on plan |
| `wiki-create` skill | Not implemented | Deferred; this migration is its reference implementation |

- All existing wiki content, namespace structure, and GitHub wiki URLs remain intact
- `push-wiki.sh` hide/restore slug alias mechanics unchanged (path updated, not logic)
- Brain hub / forest federation topology and `wiki-forest.json` registry unchanged
- All plan-tracking scripts (`plan-bug.sh`, `plan-resolve.sh`, etc.) unchanged
- All Swift source code, tests, and public API surface unchanged
- Obsidian wikilink conventions and hub-index routing unchanged

---

- Phase B purge integration: source deletion from main repo + git-bug, `SOURCE=wiki` route in `plan-resolve.sh`, full skill audit of every skill reading plans/bugs/specs
- `wiki-create` skill (this migration is its reference; skill authoring is a follow-on plan)
- Brain hub / forest federation changes
- Bulk backfill of existing `docs/specs/` and `plans/` into the wiki (archival runs forward from this plan; backfill is a manual operation)
- Any `Package.swift` dependency changes
- Changing wiki content, namespace structure, or Obsidian conventions

---

| Risk | Likelihood | Mitigation |
|---|---|---|
| `git fetch wiki-github master:wt/wiki` fails (auth issue) | Med | Fall back to `git switch --orphan wt/wiki` + `rsync` content copy from sibling |
| Obsidian skip-worktree bits for slug aliases do not transfer to new worktree path | Med | Re-run `obsidian-github-slugs.sh hide` from new worktree; treat as expected cleanup step in Phase 7 |
| Wiki skill tests break (test harness assumed CWD = wiki root) | Low | Test updates are scoped to Phase 4 alongside path discipline changes |
| `plan-tag-on-merge.sh` archival hook breaks existing land path | Med | Hook is best-effort non-blocking (matches existing INDEX fill pattern); failures logged but do not abort the tag push |

---

- bash-5 only (`#!/opt/homebrew/bin/bash`); no Python/Perl; JavaScript harness-only (`.claude/workflows/*.js`)
- All new shared scripts under `.claude/scripts/` must carry the three-field header (`# when:`, `# usage:`, `# approved:`)
- All git-bug store access routes through `with_store_lock` (existing invariant from `lib/gitbug-store-lock.sh`)
- NEVER push to `master`; NEVER merge as Claude
- Worktree branch discipline is immutable: `wt/wiki` is the wiki's permanent branch; no other worktree switches to it
- No `mapfile`/`readarray` in the raw agent tool shell
- Swift gate categories 1–4 (swiftformat, swiftlint) are N/A — this is a bash/infrastructure plan with no Swift source; bash phases substitute `shellcheck` + `script-review`
- Swift safety constraints (Swift 6 strict concurrency/Sendable, `-warnings-as-errors`, no Combine, no force unwraps, no `@escaping` outside macro targets) — N/A: no Swift source in this plan

---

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

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |
| phase-7 | [x] complete |
| phase-8 | [x] complete |
| phase-9 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

Close bug `df8e73ad` (wiki-ingest forest write roots — resolved by this plan's
`lib/wiki-root.sh`) and confirm a clean working tree before Phase 1.

- **Consumes:** open bug `df8e73ad` in git-bug
- **Produces:** bug `df8e73ad` closed; clean working tree

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Prior plan's final phase checklist complete `[x]` (or none if first plan on this branch).

1. Run `git status` — confirm working tree is clean, or stage and commit any leftover files
   from the prior plan with a `Phase 0 — Housekeeping` commit message naming this plan's label.

2. Close bug `df8e73ad` under `with_store_lock`:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"
   with_gitbug_lock git bug bug status close df8e73ad
   git bug bug comment new df8e73ad --message "Closed: resolved by lib/wiki-root.sh in plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline"
   ```

3. Confirm the working tree is clean. Do **not** create a release tag here.

- [x] Working tree clean after any leftover commit
- [x] Bug `df8e73ad` closed in git-bug (status = closed)
- [x] No annotated release tag created in this phase
- [x] `code-review` skill (low effort) run on any changed files; violations fixed

---

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Register the GitHub wiki as the `wiki-github` remote and seed the `wt/wiki` orphan branch
from the existing wiki's commit history.

- **Consumes:** `InductiveKeyPath_wiki/` sibling repo (for remote URL confirmation + default branch detection); CLAUDE.md `wt/wiki` table entry (already present)
- **Produces:** `wiki-github` remote entry in shared `.git/config`; `wt/wiki` local branch carrying the full GitHub wiki history

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 0 checklist all `[x]`.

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
   MAIN_ROOT="$(dirname "$(git rev-parse --git-common-dir)")"
   git -C "$MAIN_ROOT" switch --orphan wt/wiki
   git -C "$MAIN_ROOT" commit --allow-empty -m "Init wt/wiki (orphan seed — content imported in Phase 2)"
   git -C "$MAIN_ROOT" switch -   # return main repo to its previous branch
   ```

3. Verify the branch exists with the expected history:

   ```bash
   git log --oneline wt/wiki | head -5
   # Expected: recent wiki commits, or the orphan seed commit if fallback was used
   ```

- [x] `wiki-github` remote present in `.git/config` with URL `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`
- [x] `wt/wiki` branch exists locally
- [x] `git log --oneline wt/wiki | head -5` shows expected commits
- [x] No code branch (`master`, `wt/slot*`) was modified by any step
- [x] `code-review` skill run if any script or Markdown file was modified; skip if only git config changed

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Create the `.worktrees/wiki/` pinned worktree on `wt/wiki` and verify its content matches
the current sibling repo.

- **Consumes:** `wt/wiki` branch (Phase 1)
- **Produces:** `.worktrees/wiki/` worktree; content verified against sibling

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 1 checklist all `[x]`.

1. Create the pinned worktree:

   ```bash
   git worktree add .worktrees/wiki wt/wiki
   ```

2. Verify expected top-level files and namespaces:

   ```bash
   ls .worktrees/wiki/
   # Expected: Home.md, Content/, Optics/, Reference/, Tooling/, TypeTheory/, Learning/, People/
   ```

3. Spot-check `Home.md` matches the sibling:

   ```bash
   diff .worktrees/wiki/Home.md \
        /Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki/Home.md
   ```

   If the orphan fallback was used in Phase 1, import content from the sibling now:

   ```bash
   rsync -a --exclude='.git' \
     /Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki/ \
     .worktrees/wiki/
   git -C .worktrees/wiki add -A
   git -C .worktrees/wiki commit -m "Import wiki content from sibling repo"
   git push wiki-github wt/wiki:master
   ```

4. Confirm the invoking worktree's branch is unchanged:

   ```bash
   git branch --show-current   # must still be wt/slot2 (or whichever slot is active)
   ```

- [x] `.worktrees/wiki/` directory exists and `git worktree list` shows it on `wt/wiki`
- [x] `Home.md` and expected namespace directories present
- [x] Content matches the sibling repo (or was imported from it)
- [x] `git -C .worktrees/wiki log --oneline -1` shows a commit on `wt/wiki`
- [x] Current branch on the invoking worktree is unchanged
- [x] `code-review` skill run if any script or Markdown file was modified; skip if only worktree setup commands were run

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Write the shared `lib/wiki-root.sh` path-resolution helper and verify it resolves
`WIKI_ROOT` correctly from both the main repo root and a slot worktree context.

- **Consumes:** `.worktrees/wiki/` worktree (Phase 2)
- **Produces:** `.claude/scripts/lib/wiki-root.sh`; `.claude/scripts/tests/wiki-root.bats`

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 2 checklist all `[x]`.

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
   /opt/homebrew/bin/bash -c "bats .claude/scripts/tests/wiki-root.bats"
   ```

4. Run `shellcheck`:

   ```bash
   shellcheck .claude/scripts/lib/wiki-root.sh
   ```

5. Run `script-review` skill on `.claude/scripts/lib/wiki-root.sh`.

- [x] `.claude/scripts/lib/wiki-root.sh` written with three-field header and bash-5 shebang
- [x] bats tests written; all pass (`bats wiki-root.bats` exits 0)
- [x] `shellcheck` reports zero issues
- [x] `script-review` passed
- [x] Verified by: `bats .claude/scripts/tests/wiki-root.bats` exits 0 from both main repo and slot worktree CWD
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Update all six wiki skills to source `lib/wiki-root.sh` and use `$WIKI_ROOT` instead of
`git rev-parse --show-toplevel`, enabling single-session invocation from any slot worktree.

- **Consumes:** `.claude/scripts/lib/wiki-root.sh` (Phase 3); existing skills: `wiki-audit`, `wiki-ingest`, `wiki-lint`, `wiki-maintenance`, `wiki-standards`, `wiki-query`
- **Produces:** updated wiki skills; no remaining vault-root assumptions; all git operations on wiki content use `git -C "$WIKI_ROOT"`

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 3 checklist all `[x]`.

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

- [x] `wiki-audit` updated; no `--show-toplevel` vault-root assumption remains
- [x] `wiki-ingest` updated; no `--show-toplevel` vault-root assumption remains
- [x] `wiki-lint` updated; no `--show-toplevel` vault-root assumption remains
- [x] `wiki-maintenance` updated; no `--show-toplevel` vault-root assumption remains
- [x] `wiki-standards` updated; no `--show-toplevel` vault-root assumption remains
- [x] `wiki-query` updated; no `--show-toplevel` vault-root assumption remains
- [x] `shellcheck` clean on all modified scripts
- [x] `script-review` passed on all modified scripts
- [x] Smoke-test: wiki skill resolves `WIKI_ROOT` from slot2 worktree context
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Write `wiki-archive-bug.sh`: export a closed `kind:bug` entry as Markdown, commit it to
`$WIKI_ROOT/Reference/Bugs/`, and push to `wiki-github` — atomic ordering enforced,
idempotent re-run, no source deletion.

- **Consumes:** `lib/wiki-root.sh` (Phase 3); `lib/gitbug-store-lock.sh`; closed `kind:bug` git-bug entries
- **Produces:** `.claude/scripts/wiki-archive-bug.sh`; `.claude/scripts/tests/wiki-archive-bug.bats`; `Reference/Bugs/` namespace seeded in wiki

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 4 checklist all `[x]`.

1. Write `.claude/scripts/wiki-archive-bug.sh` following the atomic archive sequence
   (D3): copy → commit → push; push must succeed before any Phase B deletion:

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

   # Derive a stable slug using the canonical short ID (D6)
   SLUG=$(with_store_lock git bug bug show "$BUG_ID" --field shortId)
   OUTFILE="$DEST/${SLUG}.md"

   # Idempotent: skip commit if file already present and committed
   if git -C "$WIKI_ROOT" ls-files --error-unmatch "Reference/Bugs/${SLUG}.md" 2>/dev/null; then
       echo "Already archived: $OUTFILE — skipping commit, retrying push"
   else
       # Export bug as Markdown using --field selectors (D6)
       # Verify exact field names against `git bug bug show --help` at implementation time
       TITLE=$(with_store_lock git bug bug show "$BUG_ID" --field title)
       STATUS=$(with_store_lock git bug bug show "$BUG_ID" --field status)
       LABELS=$(with_store_lock git bug bug show "$BUG_ID" --field label)
       DESCRIPTION=$(with_store_lock git bug bug show "$BUG_ID" --field description)
       cat > "$OUTFILE" <<EOFMD

**ID:** ${SLUG}
**Status:** ${STATUS}
**Labels:** ${LABELS}

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Extend `plan-tag-on-merge.sh` with a best-effort non-blocking step that archives the landed
`plans/<slug>.md` and its associated spec (if referenced) to the wiki after the tag is pushed.

- **Consumes:** `lib/wiki-root.sh` (Phase 3); `plan-tag-on-merge.sh` (existing); `plans/<slug>.md`
- **Produces:** updated `plan-tag-on-merge.sh`; `Reference/Plans/` and `Reference/Specs/` namespaces populated on each future land

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 5 checklist all `[x]`.

1. Locate the best-effort non-blocking block in `plan-tag-on-merge.sh` (alongside the
   existing INDEX fill step).

2. Add a `wiki_archive_plan` function that:
   - Sources `lib/wiki-root.sh` guarded by `[[ -d "$WIKI_ROOT" ]]` — skip silently if the
     wiki worktree is absent (e.g., fresh clones before wiki setup)
   - Copies `plans/<slug>.md` → `$WIKI_ROOT/Reference/Plans/<slug>.md`
   - Scans the plan file for a line matching `docs/specs/` to find a referenced spec; if
     found, copies it to `$WIKI_ROOT/Reference/Specs/`
   - Commits both in a single `git -C "$WIKI_ROOT"` commit
   - Runs `git push wiki-github wt/wiki:master`
   - Any failure is caught, logged to stderr, and does not abort the land

3. Wire `wiki_archive_plan "$PLAN_LABEL"` into the best-effort block.

4. Run `shellcheck`; run `script-review` on the modified script.

5. Run the existing `plan-tag-on-merge.sh` bats suite — it must still pass with no changes
   to the passing/failing conditions.

- [x] `wiki_archive_plan` function added; guarded against absent wiki worktree
- [x] Spec detection uses a grep heuristic (lines matching `docs/specs/`), not a hardcoded header
- [x] Push is the final step before any future Phase B source deletion
- [x] Any failure is caught and logged; it does not abort or change the exit code of the tag push
- [x] Existing `plan-tag-on-merge.sh` bats suite passes unchanged
- [x] `shellcheck` clean on modified script
- [x] `script-review` passed
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

Update Obsidian to use `.worktrees/wiki/` as the vault, verify the slug alias scripts work
from the new path, and retire the `InductiveKeyPath_wiki/` sibling repo.

- **Consumes:** `.worktrees/wiki/` worktree (Phase 2); `obsidian-github-slugs.sh`; `push-wiki.sh`
- **Produces:** Obsidian vault pointing at new path; slug scripts verified; sibling repo archived

**Worktree:** wiki (`wt/wiki`) — run the Phase 7 guard from [Session Discipline](#session-discipline) before any step. Open the wiki worktree session; do not run this phase from a slot worktree.

Phase 6 checklist all `[x]`.

1. **(Manual — maintainer)** In Obsidian → Settings → Vaults: remove the old vault path
   (`InductiveKeyPath_wiki/`) and add `.worktrees/wiki/` as the replacement vault.

2. Verify slug alias scripts work from the new path:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   source "$REPO/.claude/scripts/lib/wiki-root.sh"
   /opt/homebrew/bin/bash \
     "$REPO/.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh" hide
   /opt/homebrew/bin/bash \
     "$REPO/.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh" restore
   ```

   If skip-worktree bits did not transfer, `hide` resets them correctly for the new worktree.

3. Dry-run publish to verify the full push pipeline:

   ```bash
   /opt/homebrew/bin/bash \
     "$REPO/.claude/skills/wiki-maintenance/scripts/push-wiki.sh" --dry-run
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

- [x] Obsidian vault path updated to `.worktrees/wiki/` (manual)
- [x] `obsidian-github-slugs.sh hide` and `restore` complete without error from new path
- [x] `push-wiki.sh --dry-run` succeeds from any slot worktree context
- [x] `InductiveKeyPath_wiki/` sibling repo archived or deleted (manual)
- [x] `code-review` skill (low effort) run on any modified scripts; violations fixed

---

---

## Phase `phase-8` — [x]

> **Depends on:** phase-7

Update the script index, PROJECT.md, and CHANGELOG to reflect the new wiki topology and
the new scripts introduced by this plan.

- **Consumes:** all prior phases complete; `build-executable-index.sh`
- **Produces:** updated `.claude/scripts/INDEX.md`, `.claude/PROJECT.md`, `CLAUDE.md` (if needed), `CHANGELOG.md`

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step. Switch back from the wiki worktree session after Phase 7.

Phase 7 checklist all `[x]`.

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

- [x] `build-executable-index.sh --check` exits 0; `INDEX.md` includes `wiki-root.sh` and `wiki-archive-bug.sh`
- [x] `PROJECT.md` wiki federation section updated; no references to old sibling repo path
- [x] `CLAUDE.md` full overview-table audit: wiki references updated (sibling-repo path → `.worktrees/wiki/`); `lib/wiki-root.sh` and `wiki-archive-bug.sh` rows added if the overview table covers new shared scripts; stale skill references removed
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entry added covering all phases
- [x] `markdownlint-cli2` clean on all modified markdown
- [x] `script-review` final check passed on new scripts
- [x] `code-review` skill (low effort) run; violations fixed
- [x] Evolution-series overall-progress table: N/A — bash/infrastructure plan; no Swift public API change

---

---

## Phase `phase-9` — [x]

> **Depends on:** phase-8

Create the plan-final commit on the feature branch. The annotated release tag is not created
here — it is computed at land from the `Release: minor` header and origin's max tag.

**Worktree:** slot (`wt/slot[1-4]`) — run the slot-phase guard from [Session Discipline](#session-discipline) before any step.

Phase 8 checklist all `[x]`.

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit:

   ```text
   Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline · Phase 9 — Commit & Tag

   Migrates wiki to wt/wiki orphan branch + .worktrees/wiki/; adds lib/wiki-root.sh for
   context-independent path resolution from any slot worktree; updates all 6 wiki skills;
   adds wiki-archive-bug.sh atomic archival pipeline; extends plan-tag-on-merge.sh with
   best-effort archival hook for plans + specs (Phase A — write-only, no source deletion).
   Release kind: minor (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch. Land path stamps the version.

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** minor` and `> **Landed:** _assigned at land_`

---
