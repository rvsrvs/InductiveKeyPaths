---
name: plan-archive
description: This skill should be used when a plan-final PR has been merged and the plan index must be marked complete.
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: discovered
---

# Plan Archive

## When to invoke

**Repair only.** In the normal flow INDEX is **not** updated on the feature branch
(`plan-land-prep` defers it). After the maintainer merges, the bot's post-merge land path fills
the row (index-fill + correction PR). Use this skill only to repair a **missed or drifted**
`INDEX.md` row: a plan whose tag exists but whose row is missing/stale, or a manual fix-up.

**Post-cutover (Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, Phase 5, D6):** INDEX
mode depends on store completeness (bug `3c9625e` / Plan
`2026-07-30-index-master-only-land-fill` D4):

- **Whole store** — `kind:plan` count equals the **schedulable** (date-slug) `plans/*.md`
  count, non-zero (`2026-07-30-land-path-hardening` Phase 1 / `327a9c3` + Phase 1 of
  index-master-only-land-fill). INDEX is a **generated projection**; `plan-index.sh`
  regenerates via `plan-project.sh index`. Banner: do not edit by hand; regenerate from the
  graph. A "repair" is regeneration, not a hand-edited row.
- **Partial or empty store** — additive file-path (`add` / `set-row` / `complete`) so a
  mid-migration store cannot wipe rows. Banner: **hybrid ledger** with store-vs-file counts;
  edit only via `plan-index.sh`; resolve conflicts with merge-resolve / row union — never
  whole-file-regenerate from an incomplete store.

The file-based row surgery in the steps below is the reversible fallback (D9) for a partial
or empty store.

## Cutover gate (D9) and the gated live migration

The rewire from the file-based tracking path to git-bug is guarded by a single, explicit,
reversible **cutover gate**: each imported plan's projection must semantically match its original
`plans/*.md` (the Phase 4 round-trip report, clean for every plan).

The live migration and that gate are one gated entry point — `plan-cutover.sh migrate` (Plan
`2026-07-29-verified-git-bug-store-migration`, Phase 5, replacing the earlier read-only
round-trip-only wiring, `591b43b`). It runs the per-plan **verified loop** (import one plan per
fresh git-bug process, then three-way-verify `SOURCE=gitbug` + a `kind:plan` bug + a byte-stable
projection before advancing — fail-fast on the first wedge, resumable on re-run) and then the
`round-trip` report as the store-wide acceptance gate:

```bash
harness exec plan-cutover.sh migrate
```

Exit 0 (every plan imported, verified, and `round-trip` clean) → the gate is passed; the tooling
sources state from git-bug. A per-plan wedge STOPs and names the plan — re-run to resume. Any
round-trip `MISMATCH` → **HALT**; do not rely on the git-bug path until the mismatch is resolved.
Until a given plan verifies, its `plan-resolve.sh` route stays on the file path, so the tooling
keeps working unchanged (the migration is additive, D9). The read-only `plan-import.sh round-trip`
subcommand remains available to re-check the gate without importing.

## Reversibility (D5/D9)

Cutover is revertible because the file path is never destroyed — `plans/*.md` and `INDEX.md`
remain as committed projections. To fall back to the file path if a defect surfaces post-cutover:

1. Stop stamping the git-bug graph (do not run `plan-bug.sh phase-status` / `plan-import.sh`).
2. Resume hand-maintaining the checklist markers in `plans/*.md` and the `INDEX.md` rows — the
   file-based commands of `plan-index.sh` run whenever no `kind:plan` bug exists for a label
   (`plan-resolve.sh` reports `SOURCE=file`), so the old path is already the live fallback.
3. The git-bug refs are left in place (they are global, D5) and cause no harm; re-enabling
   cutover is simply resuming the git-bug writes.

Note the conscious storage trade (D5): git-bug refs are global to the repo, so plan/phase state
does **not** roll back with a code `git reset`. The coordination layer is not code; the
multi-session, contention-free win is the priority. The full grammar — the reserved label
vocabulary, the phase-comment header format, the discriminator invariant, and this refs-global
rollback trade — is specified in
[references/gitbug-plan-grammar.md](references/gitbug-plan-grammar.md#concurrency-the-refs-global-rollback-trade-d5).

Because a repair edits `plans/INDEX.md`, treat it like any other change: make it on a worktree
branch and land it through a PR. **Never push `plans/INDEX.md` directly to `master`** — and never
check out `master` from a worktree (the primary clone owns it).

## Arguments

The caller supplies:

- `<plan-id>` — Dewey-decimal plan ID (e.g. `2.5`)
- `<tag-url>` — GitHub tag URL (e.g. `https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.2.5`)

---

## Step 1 — Confirm working directory

```bash
echo "${CLAUDE_PROJECT_DIR}"    # confirm repo root
git rev-parse --abbrev-ref HEAD # note the current branch — you stay on it
```

Run repairs on the current worktree branch; do not switch to `master`.

---

## Step 2 — Ensure plans/INDEX.md exists

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/plan-index.sh" init
```

`scripts/plan-index.sh` delegates audit-log entries to `scripts/plan-log.sh`; callers do not invoke `plan-log.sh` directly.

---

## Step 3 — Mark the plan complete

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/plan-index.sh" \
    complete <plan-id> <tag-url>
```

If the script exits non-zero (plan ID not found), stop and report the error. The plan row
may be missing — add it first, then retry `complete`. The preferred form records the declared
release kind and leaves the version pending (`complete` fills it from the tag URL); a
back-compat literal-version form is retained for manual rows:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/plan-index.sh" \
    add <plan-id> "<Plan Title>" --release <major|minor|patch>
# or, back-compat: add <plan-id> "<Plan Title>" <version>
```

---

## Step 4 — Commit the INDEX.md update

Use `/vcs:git-commit` with:

- **Files:** `plans/INDEX.md`
- **Title:** `plans/INDEX.md: repair Plan <N> row`
- **Skip build/test:** this is a Markdown-only commit; git-commit skips all pre-flight
  steps (Steps 1–7 — no `.swift` files, no `.sh` files, no `SKILL.md` files)

The commit lands on the current worktree branch.

---

## Step 5 — Land through a PR

A repair is an ordinary change — push the worktree branch and open a PR to `master`; do not
push `plans/INDEX.md` to `master` directly, and do not check out `master` from a worktree.

```bash
/vcs:git-push
/vcs:gh-pr-create
```

---

## Step 6 — Report

Confirm:

- Row updated in `plans/INDEX.md`
- Commit SHA and short log line
- `master` HEAD after push

---

## Repair workflow

If `plans/INDEX.md` falls out of sync with git tags (e.g. after a rebase or a missed
`plan-archive` run), use the repair command:

```bash
# Preview what would change
bash "${CLAUDE_SKILL_DIR}/scripts/plan-index.sh" check

# Apply fixes
bash "${CLAUDE_SKILL_DIR}/scripts/plan-index.sh" repair
```

Then commit with `/vcs:git-commit plans/INDEX.md` and a title of
`plans/INDEX.md: repair stale entries`.

### Conflict / dual-edit recovery (`merge-resolve`)

If two branches both touched `plans/INDEX.md` (transition period or accidental dual
edit), union the rows without a whole-file regen:

```bash
# Two sides as files:
bash "${CLAUDE_SKILL_DIR}/scripts/plan-index.sh" \
    merge-resolve --ours /path/ours/INDEX.md --theirs /path/theirs/INDEX.md \
    --out "${CLAUDE_PROJECT_DIR}/plans/INDEX.md"
# Or a conflicted working-tree INDEX.md (conflict markers stripped, both sides kept):
bash "${CLAUDE_SKILL_DIR}/scripts/plan-index.sh" merge-resolve
```

Same-slug rows prefer **complete + semver** over pending; residual sort uses the usual
date-slug-then-Dewey order. Never runs the gitbug whole-file projection path.

---

## Tests

Run `bash tests/run-tests.sh` from this skill directory to verify the bundled scripts. Tests use
bats and cover `plan-index.sh` and `plan-log.sh` (this skill's `scripts/`). `parse-args.sh` lives
in `plan-create/scripts/` and is exercised cross-skill via the shared test fixture — it is not a
plan-archive-bundled script.

---

## Hook setup (one-time, per developer)

To activate the `post-merge` and `post-rewrite` drift warnings:

```bash
harness sync --apply
```

`sync` copies this pack's `githooks/` sources into `<repo>/.githooks/` and points git at them
by setting `core.hooksPath` — worktree-scoped in a linked worktree, since `.githooks/` is
resolved per worktree. It leaves an existing `core.hooksPath` alone.

Two corrections to what this section used to say. It named **`post-rebase`**, which is not a
git hook — git has `pre-rebase` and `post-rewrite` — so the file it told you to install had
never fired. And `core.hooksPath` **replaces** `.git/hooks` rather than adding to it, so
setting it by hand disables everything lefthook installed there; the shipped hooks delegate to
`lefthook run` for exactly that reason. `harness doctor --git-hooks` reports anything left
stranded in `.git/hooks`.
