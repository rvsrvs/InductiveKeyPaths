---
name: gh-pr-merge
description: This skill should be used when a plan-final PR needs to be gated to merge-ready, or when the maintainer has merged a plan-final PR and the annotated version tag ref must be pushed on the master merge commit.
---

# GitHub PR Merge

**Claude never merges and never pushes `master`.** Only the maintainer merges. This skill has
two disjoint responsibilities, split by who acts:

1. **Before the merge (Claude):** run the review gate and **STOP** at a merge-ready PR.
2. **After the merge (the bot, when told the merge is done):** push **only** the annotated
   version tag ref onto the master merge commit and ignite the git-bug store.

The pre-merge steps (squash-merge, resync, direct push to `master`) that this skill once
performed have been **removed from Claude's path** — the master-safe land keystone
(`plan-land-prep.sh`) already baked the `Landed:` stamp and implementation history
(INDEX is filled **post-merge** by `plan-index-fill-on-land.sh`, not on the feature branch)
into the PR's squash commit on the branch, so there is nothing to push to `master` after the
merge except the tag, which is not a branch push. See the design spec
`docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md`.

---

## Step 1 — Verify prerequisites

```bash
gh auth status
```

If this fails, stop: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

Land ops must run as the non-admin bot. **Do not** free-hand `gh auth switch` in chat —
use the restore-safe wrapper (it switches to the bot, runs the command, restores the previous
account on EXIT):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/with-bot-identity.sh" -- \
  bash "$(git rev-parse --show-toplevel)/.claude/scripts/assert-bot-identity.sh"
```

`assert-bot-identity.sh` still HALTs if the bot cannot be activated or is admin. **Auth and
signing use the same key** (`BOT_SIGNING_KEY` defaults to `~/.ssh/rvsrvs-reduced` — not a
separate `*-signing` path; see `assert-bot-identity.sh`).

---

## Step 2 — Gate the PR to merge-ready

Run `/gh-pr-review` and require a clean verdict (all CI checks green, no Must-fix violations).

If the verdict is NO-GO, stop: "PR review returned NO-GO — fix the Must-fix findings before
this PR is merge-ready." Do not proceed.

---

## Step 3 — STOP at a merge-ready PR

This is where Claude's landing responsibility ends. Report:

> Review clean → **ready for your merge.** PR: <url>.
> Claude does not merge and does not push to `master` — merging is the maintainer's action.
> After you squash-merge, tell me "merged" and I will run `post-merge.sh --pr <n>` (Step 4):
> plan-final lands get `tag-after-merge`; ordinary merges get `NO_TAG=true` (no version invent).

Then **stop**. Do not merge. Do not push. Wait to be told the merge is done.

---

## Step 4 — After the maintainer merges: classify, then tag only if plan-final

Run this **only when told the merge is done** — the bot does not poll GitHub autonomously
(design spec §6). **Do not** always tag. **One router** decides plan-final vs ordinary merge:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/gh-pr-merge/scripts/post-merge.sh" \
    --pr <n>
```

`post-merge.sh`:

| `CLASS` | Meaning | Action |
|---|---|---|
| `PLAN_FINAL` | PR title is `Plan <label> · Phase <N> — land <X.Y.Z>` (land-prep form) | Calls `tag-after-merge.sh` with extracted label + version |
| `NON_PLAN` | Ordinary merge (skills, docs, gates, …) | Prints `NO_TAG=true` / `STATUS=no-tag-ordinary-merge` and **exits 0** — do not invent a version |

**Recovery** (land-prep skipped but tag still needed): pass explicit values (never invent silently):

```bash
bash …/post-merge.sh --pr <n> --plan <PLAN_LABEL> --prospective <X.Y.Z>
```

`<PLAN_LABEL>` / `<X.Y.Z>` from land-prep when available (invariant I5: do not free-parse
unrelated titles). Prefer title match when the PR was created correctly after land-prep.

`tag-after-merge.sh` (only when plan-final) runs under `with-bot-identity.sh` →
`plan-tag-on-merge.sh` (tag + store path + INDEX fill). Confirm: `TAGGED=`, `TAG_ON_ORIGIN=`,
`INDEX_FILL_PR=`, `OPEN_BUGS=` — or for non-plan: `NO_TAG=true` only.

---

## Reconcile on failure (D6) — never a `master` push

- **Pre-merge** rejection or a re-computed prospective drift → re-run `plan-land-prep.sh` to
  re-stamp/re-fill/re-squash the **existing PR branch**, then re-gate (Steps 2–3). Never
  `master`.
- **Post-merge** drift (`plan-tag-on-merge.sh` reported `STATUS=drift-correction`) → push the
  prepared `correction/<plan>-<version>` branch and open a small correction PR for the
  `Landed:`/INDEX fix. The actual version was already tagged; the correction rides through a PR,
  never a direct push.

Both reconcile paths and `plan-tag-on-merge.sh`'s drift branch re-stamp the plan's `>
**Landed:**` header idempotently via `scripts/plan-final-tag.sh --stamp-landed` — the same
writer `plan-land-prep.sh` used on the branch, so the corrected version binds plan→tag exactly
as the original prep did.

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and stop.
For projects without the version scheme, skip Step 4 and note the omission.
