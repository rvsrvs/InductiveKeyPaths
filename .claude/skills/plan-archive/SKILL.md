---
name: plan-archive
description: This skill should be used when a plan-final PR has been merged and the plan index must be marked complete.
---

# Plan Archive

## When to invoke

**Repair only.** In the normal flow the INDEX row is marked complete *before* the plan-final
PR is opened (by `plan-implement`'s final-phase step), so it lands in the squash merge — there
is no post-merge archive step. Use this skill only to repair a **missed or drifted** `INDEX.md`
row: a plan whose tag exists but whose row still says `in-progress`, or a manual fix-up.

**Post-cutover (Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, Phase 5, D6):** when a
`kind:plan` bug exists, `plans/INDEX.md` is a **generated projection** of the git-bug graph.
`plan-index.sh` treats the git-bug store as the INDEX source **only when it is whole**
(store `kind:plan` count equals on-disk `plans/*.md` count, non-zero —
`2026-07-30-land-path-hardening` Phase 1 / `327a9c3`); a partial or empty store falls
through to the additive file-append path so a mid-migration store cannot wipe rows.
When the store is whole, `plan-index.sh` then delegates every command to `plan-project.sh index` — a "repair" is just a
regeneration, never a hand-edited row. The file-based row surgery in the steps below is the
reversible fallback (D9) that still runs for a store with no plan-bugs.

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
bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-cutover.sh" migrate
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
[references/gitbug-plan-grammar.md](references/gitbug-plan-grammar.md#concurrency--the-refs-global-rollback-trade-d5).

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
git rev-parse --show-toplevel   # confirm repo root
git rev-parse --abbrev-ref HEAD # note the current branch — you stay on it
```

Run repairs on the current worktree branch; do not switch to `master`.

---

## Step 2 — Ensure plans/INDEX.md exists

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/plan-archive/scripts/plan-index.sh" init
```

`scripts/plan-index.sh` delegates audit-log entries to `scripts/plan-log.sh`; callers do not invoke `plan-log.sh` directly.

---

## Step 3 — Mark the plan complete

```bash
REPO=$(git rev-parse --show-toplevel)
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" \
    complete <plan-id> <tag-url>
```

If the script exits non-zero (plan ID not found), stop and report the error. The plan row
may be missing — add it first, then retry `complete`. The preferred form records the declared
release kind and leaves the version pending (`complete` fills it from the tag URL); a
back-compat literal-version form is retained for manual rows:

```bash
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" \
    add <plan-id> "<Plan Title>" --release <major|minor|patch>
# or, back-compat: add <plan-id> "<Plan Title>" <version>
```

---

## Step 4 — Commit the INDEX.md update

Use `/git-commit` with:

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
/git-push
/gh-pr-create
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
REPO=$(git rev-parse --show-toplevel)

# Preview what would change
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" check

# Apply fixes
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" repair
```

Then commit with `/git-commit plans/INDEX.md` and a title of
`plans/INDEX.md: repair stale entries`.

---

## Tests

Run `bash tests/run-tests.sh` from this skill directory to verify the bundled scripts. Tests use bats and cover `parse-args.sh`, `plan-index.sh`, and `plan-log.sh`.

---

## Hook setup (one-time, per developer)

To activate the post-merge and post-rebase drift warnings:

```bash
git config core.hooksPath .claude/hooks
chmod +x .claude/hooks/post-merge .claude/hooks/post-rebase
```

This affects the local repo only. Each developer sets it once.
