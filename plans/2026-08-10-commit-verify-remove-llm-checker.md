# Commit-Verify: Remove LLM-Checker, Harden `phase-commit-gate.sh`

> **Release:** patch
> **Landed:** 0.4.21
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`plan-implement.js` contains a `commit-verify` agent that asks Claude to run bare `git log --oneline -5` with no cwd anchor (bug 21b57a0). When the subagent's shell resolves its working directory to the main repo root (HEAD = master) rather than the active worktree branch, the phase commit is invisible → `committed=false` → false STOP + stash of an already-clean tree. This is the recurring false-positive that interrupts unattended plan-implement runs in worktrees.

Root cause: `commit-verify` is the LLM-as-checker anti-pattern the codebase already moved away from. The deterministic `commit-gate` (using `phase-commit-gate.sh`) was added later and supersedes it — but `commit-verify` fires **first** and STOPs the workflow before `commit-gate` can run.

Fix: delete `commit-verify` and its stash-cleanup agent; add a `WORKTREE` guard to `phase-commit-gate.sh` so the now-sole check is cwd-safe.

The 0.4.20 portability commit (d09cc9f1) added `# portability: any` to `phase-commit-gate.sh` but did not fix the bare `git log` cwd issue. Our `git -C "$WORKTREE"` change is correct under the resource-resolution.md **Bucket 5** rule (subject-repo access via `git rev-parse --show-toplevel` is explicitly permitted and never flagged by the classifier).

### Before vs. After

| | Before | After |
|---|---|---|
| Commit check | LLM-checker (`commit-verify`) + deterministic (`commit-gate`) — redundant, wrong order | Deterministic only (`commit-gate` + `phase-commit-gate.sh`) |
| False-positive risk | High — bare `git log` resolves to wrong branch in worktree sessions | Eliminated |
| `phase-commit-gate.sh` cwd | Inherits ambient cwd from agent shell — fragile | Pinned to worktree root via `git -C "$(git rev-parse --show-toplevel)"` (Bucket 5) |

### Unchanged

- `commit-gate` agent, `checklist-gate`, `phase-review` — unchanged
- STOP path structure, stopWithTriage, triage script — unchanged
- All Swift source files — not touched

---

## Non-Goals

- No change to the stash strategy for genuinely uncommitted work (that case surfaces via `commit-gate`'s STOP path, which already includes recovery instructions)
- No change to `phase-checklist-gate.sh`
- No refactor of other parts of `plan-implement.js`

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `phase-commit-gate.sh` REPO guard still resolves to main repo root if run from a path outside any worktree | Low | Session cwd is always inside a worktree when `plan-implement` runs; `git rev-parse --show-toplevel` will resolve correctly |
| Removing `commit-verify`'s stash leaves partial work unprotected on a real (non-false-positive) commit failure | Very Low | A real missing commit means `commit-gate` fires STOP — its description already instructs `git stash show` recovery; the pre-flight clean-tree check at phase start prevents cascading corruption |

---

## Decision Log

| ID | Decision | Options | Outcome |
|---|---|---|---|
| D1 | Fix approach | (A) REPO guard in commit-verify only; (B) Remove commit-verify + REPO guard in script; (C) Capture worktree root in Discover phase | B — eliminates the false-positive source rather than patching it; DRY; aligns with the codebase's own stated direction away from LLM-checker pattern |
| D2 | Stash-on-failure retention | Keep stash in commit-gate STOP path; drop entirely | Drop — the stash only fires on false positives; a real missing-commit stops at commit-gate where stash would be redundant (tree is already clean from a committed impl) |
| D3 | `git rev-parse` in `phase-commit-gate.sh` — portability compliance | Remove git rev-parse to preserve `# portability: any`; use `-C` with `WORKTREE` guard | `git rev-parse --show-toplevel` without a `/.claude/skills` or `/.claude/scripts` suffix is Bucket 5 (subject-repo access) — explicitly permitted by resource-resolution.md and never flagged by `check-portability.sh`. The `# portability: any` declaration is preserved. |

---

## Traceability

| Requirement | Phase | Verification |
|---|---|---|
| `phase-commit-gate.sh` is cwd-safe and portability-compliant | 1 | Read script; confirm `git -C "$WORKTREE"` for all git calls; `check-portability.sh` exits 0 |
| `commit-verify` agent removed from `plan-implement.js` | 2 | Grep for `commit-verify` label in workflow → zero hits |
| Stash-cleanup agent removed | 2 | Grep for `stash:${p.id}` label → zero hits |
| `COMMIT_VERIFY_SCHEMA` removed | 2 | Grep for `COMMIT_VERIFY_SCHEMA` → zero hits |
| Bug 21b57a0 closed | 3 | `git bug bug show 21b57a0` shows status closed |

---

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_



---

## Phase `phase-1` — [x]

> **Depends on:** phase-0



---

## Phase `phase-2` — [x]

> **Depends on:** phase-1



---

## Phase `phase-3` — [x]

> **Depends on:** phase-2
