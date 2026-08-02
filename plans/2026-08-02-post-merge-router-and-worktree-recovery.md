# Post-merge router and worktree branch recovery

> **Release:** patch
> **Landed:** 0.3.27
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

**Label / filename:** `2026-08-02-post-merge-router-and-worktree-recovery`  
**Source:** session audit P0/P1 — "merged" always tagged; messy rebase recovery free-handed.
## Overview

This is a tooling/meta plan: it scripts the post-merge decision and `wt/*` recovery so agents
do not invent versions for ordinary merges or free-hand `reset --hard` after botched rebases.

### Delivered vs. deferred

| | Before | After |
|---|---|---|
| "merged" | Always assume plan-final tag | `post-merge.sh` classifies PLAN_FINAL vs NON_PLAN |
| Rebase disaster | Ad-hoc reset + cherry-pick | `recover-worktree-branch.sh` |
| Force push | Undocumented | `git-push` skill: wt/* force-with-lease rules |

### Unchanged behaviors

- Master-safe land; bot never merges or pushes `master`.
- Plan-final tag path still uses land-prep title form + `tag-after-merge`.

---

## Non-Goals

- Auto land-prep inside every `gh-pr-create` (already gated refuse-only).
- Upgrading git-bug.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Mis-classify plan-final | Low | Title must match land-prep form; explicit override flags |

---

## Global Constraints

- Brew bash-5; no Package.swift; no INDEX on feature branch.

---

## Decision Log

| ID | Decision | Outcome |
|---|---|---|
| D1 | Router not always-tag | NON_PLAN → NO_TAG=true |
| D2 | Recovery never touches master | wt/* only |

---

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |

---

## Phase `phase-1` — [x]

> **Depends on:** _none (root)_

Classify MERGED PRs and tag only plan-final lands.

- [x] `post-merge.sh` classifies land-prep title vs ordinary
- [x] Recovery `--plan` + `--prospective`
- [x] `gh-pr-merge` Step 4 updated
- [x] bats for NON_PLAN / PLAN_FINAL / not MERGED

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Scripted wt/* recovery and documented force-with-lease.

- [x] `recover-worktree-branch.sh` (dry-run, cherry-pick, optional force-with-lease)
- [x] bats for recover
- [x] `git-push` skill documents wt/* force-with-lease + recover pointer
- [x] CHANGELOG + executable INDEX

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Land as patch via plan-land-prep.

- [x] Implementation committed
- [x] land-prep stamps Landed + squash
- [x] PR opened (maintainer merges; bot tags)
