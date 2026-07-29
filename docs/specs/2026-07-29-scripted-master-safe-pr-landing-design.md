# Scripted, master-safe PR landing + dedicated bot commit identity — Design

> **Release:** patch
> **Status:** design (pre-plan)
> **Date:** 2026-07-29
> **Tracks bugs:** `8b0f94a` (land not mechanical + INDEX 28-row wipe), `f8d04b6`
> (direct-to-master push in `gh-pr-merge` Step 6), `9bdba6a` (PR-title parse
> mismatch — closed, the canary for the AI-title-parsing class), and a **new**
> tracking bug for Claude's own commit identity (filed as this plan's anchor).

---

## 1. Problem

The plan-final land path is meant to be a completely mechanical, deterministic
process. During the 0.3.10 land it was not:

- **Direct pushes to `master`** — `gh-pr-merge` Step 6 sanctions committing the
  `Landed:` stamp + INDEX fill and running `git push origin HEAD:master` *after*
  the squash, because under land-time versioning the concrete version is only
  known post-merge. That afterthought push bypasses PR review (`f8d04b6`).
- **INDEX data loss** — `plan-index.sh complete` regenerated `plans/INDEX.md`
  from the git-bug store, which is only partially ignited (2 of 30 `kind:plan`
  bugs), dropping the other 28 file-only rows (29 → 2). The corruption was
  committed and pushed to `master` before it was caught (`8b0f94a`).
- **Non-mechanical footguns** — release detection parsed an AI-drafted PR title
  (`9bdba6a` class), and `plan-log.sh` matched only one commit-subject form so
  the implementation-history append silently no-op'd.
- **Wrong commit identity** — every commit (including the git-bug issues above)
  is authored as `Van Simmons <789213+rvsrvs@users.noreply.github.com>`, the
  maintainer's own GitHub identity. Claude should commit and open PRs under a
  distinct, verifiable machine identity — never the maintainer's.

## 2. Governing intent (maintainer directives)

1. **Claude must never push to `master` and never merge.** Any permission that
   would let it bypass that must be removed.
2. **Only the maintainer merges.** Claude may submit PRs; the maintainer chooses
   to merge them.
3. Claude works on its own branch, **squash-commits the branch**, reviews the
   change, **updates the INDEX before the PR**, and opens the PR.
4. **If the merge fails**, Claude updates the *PR* with correct tagging — never
   `master`.
5. After the maintainer merges, the **bot verifies the merge landed** (it does
   not poll GitHub autonomously — it acts when told the merge is done) and then
   pushes **only the annotated tag ref** to the merge commit. A tag ref is not a
   branch push, so the `master` ruleset permits it.

## 3. Invariants (acceptance conditions)

| # | Invariant | Enforced by |
|---|---|---|
| I1 | Claude/the bot can never push to `master` | Non-admin bot identity (no ruleset bypass) **+** `PreToolUse` `block-master-push.sh` hook **+** narrowed push allow-list (defense in depth) |
| I2 | Claude never merges | `gh-pr-merge` reduced to review-gate + STOP; merge steps removed from Claude's path |
| I3 | All land-time file edits ride inside the PR squash commit | `plan-land-prep.sh` computes a prospective version and stamps `Landed:` + fills INDEX + appends plan-log **on the branch** before the PR |
| I4 | INDEX writes are additive/non-destructive | INDEX fill edits a single row in place; the whole file is **never** regenerated from a partial store |
| I5 | No AI-title parsing in the land | Plan label + final phase resolved explicitly from plan state and passed as arguments |
| I6 | Post-merge, the bot pushes only the tag ref (+ store cutover) | `plan-tag-on-merge.sh`; drift → correction PR, never a `master` push |

## 4. Current vs. target flow

**Current:** `land-branch` → `git-push` → `gh-pr-create` → `gh-pr-review` →
`gh-pr-merge` (Claude squash-merges, resyncs, tags, and **pushes the
`Landed:`/INDEX follow-up straight to `master`**).

**Target:**

```text
Claude (as bot, on wt/claude):
  plan-land-prep.sh    # resolve plan+final phase → prospective version →
                       # stamp Landed: → fill INDEX (additive) → append
                       # plan-log → squash branch to one commit → emit diff
  review the single diff
  gh-pr-create         # canonical explicit title; body notes prospective
                       # version + "merge is the maintainer's action"
  gh-pr-review         # gate
  STOP → "Ready for your merge."
Maintainer:
  merges the PR (squash) on GitHub
Claude (as bot, told "merged"):
  plan-tag-on-merge.sh # verify merged → recompute actual version →
                       # assert actual == prospective → push annotated tag
                       # ref (+ plan: trailer) → plan-cutover.sh
```

## 5. Components

### A. Bot identity

- **Human prerequisite (Phase 0):** the maintainer creates a GitHub machine
  account (working name `ikp-claude-bot`), adds it as a **write** (not admin)
  collaborator on `rvsrvs/InductiveKeyPaths`, and provisions its auth for this
  environment (token/SSH). Claude cannot create the account itself.
- A repo-local config step sets git `author` + `committer` to the bot and points
  `gh` at the bot credential, so **commits and PRs both attribute to the bot**.
- **Land preflight assertion:** before any land op, assert
  `gh api user --jq .login` == the bot **and** the repo `permissions.admin`
  for the active identity is `false`. If admin, **HALT** — the ruleset bypass is
  still present. This is the mechanical proof that invariant I1's identity leg
  holds.
- The plan's anchor bug tracks "Claude commits under its own identity, not the
  maintainer's."

### B. Remove the bypass surfaces

- New `PreToolUse` hook `.claude/hooks/block-master-push.sh` (modeled on the
  existing `block-raw-build.sh`): denies any `git push` whose refspec resolves to
  `master` — `:master`, `HEAD:master`, `origin master`, and `--force`/`-f`
  variants. Unattended, no exceptions.
- Narrow `.claude/settings.json` push entries (currently `Bash(git push*)` and
  `Bash(cd * && git push*)`, lines 35–36) so a `master`-targeting push is never
  auto-allowed. Ship this **and** the hook — defense in depth.

### C. `plan-land-prep.sh` — scripted PR preparation (on the branch)

Bash-5 (`#!/opt/homebrew/bin/bash`). Deterministic, idempotent, re-runnable:

1. Resolve the plan label + final phase **explicitly** from plan state — no PR
   title parse (I5).
2. Compute the **prospective version** = `max origin tag + declared Release
   bump` (reuse `next-version.sh`).
3. Stamp `> **Landed:** X.Y.Z` beneath the plan's `> **Release:**` header
   (idempotent).
4. Fill the plan's `plans/INDEX.md` row **additively** with the prospective tag
   URL — single-row edit, no whole-file regen (I4).
5. Append implementation history via a **hardened** `plan-log.sh` anchor match
   that accepts the varied `Plan <slug> · Phase N` / `Plan (short title) · Phase
   N` commit-subject forms (fixes the silent 0-commits no-op).
6. **Squash the branch** into one reviewable commit (maintainer directive 3).
7. Emit the single-diff summary for Claude to review before the PR.

### D. `gh-pr-create` (minor change)

Title uses the canonical explicit plan-final form (no downstream free-text
parse). Body states the prospective version and that **merge is the maintainer's
action**.

### E. `gh-pr-merge` splits in two

- **Claude-facing** collapses to: `gh-pr-review` gate → **STOP** at "Ready for
  your merge." Steps 4–6 (squash-merge, resync, direct push, tag) are **removed
  from Claude's path** (I2, and I1 by construction — Claude never holds the
  capability).
- **New post-merge bot step `plan-tag-on-merge.sh`:** verify the PR is merged
  (`gh pr view --json state,mergeCommit`), fetch, recompute the actual version,
  **assert actual == prospective**, push the **annotated tag ref** (with `plan:`
  trailer) to the merge commit, then run `plan-cutover.sh` (git-bug store
  ignition). The tag-ref push is ruleset-legal (I6).

### F. Reconcile-on-failure

- **Pre-merge** rejection or a re-computed prospective drift → Claude re-runs
  `plan-land-prep.sh` and updates the **existing PR branch** (re-stamp, re-fill,
  re-squash). Never `master` (directive 4).
- **Post-merge** drift (a parallel plan-final landed between prep and tag) →
  `plan-tag-on-merge.sh` opens a small **correction PR** for the `Landed:`/INDEX
  fix and still tags the actual version. Rare in a solo repo; handled without a
  direct push.

## 6. "Merge landed" detection

The bot verifies via `gh pr view --json state,mergeCommit` **when told the merge
is done** — it does not poll GitHub autonomously. (Confirmed with maintainer.)

## 7. Release kind

Tooling/`.claude`-only → **patch**. The concrete tag (≥ 0.3.11) is computed at
land time from the max origin tag + patch bump.

## 8. Out of scope

- GitHub Actions auto-tagging (Option 1 was declined in favor of the bot tag-ref
  push).
- Full git-bug store migration of all 30 plans (`9bd5bc3`) — the INDEX fill stays
  additive precisely so this plan does **not** depend on a fully-ignited store.
- Reverting the content-correct commits already on `master` from the 0.3.10 land
  (`5ac32c5`, `afb8d4c`) — this plan fixes the *process*, not history.

## 9. Open items to resolve during planning

- Exact bot account name + collaborator-add + auth provisioning steps (Phase 0
  human checklist).
- Whether the hardened `plan-log.sh` anchor lives in `plan-archive/scripts` (its
  current home) or moves alongside `plan-land-prep.sh`.
- Test surface: `bats` coverage for `plan-land-prep.sh` (prospective compute,
  additive INDEX edit, idempotency), `block-master-push.sh` (refspec matrix), and
  the admin-bypass preflight assertion.
