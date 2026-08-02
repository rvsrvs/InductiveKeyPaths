# Skip plans/INDEX.md fill by default on land

> **Release:** patch
> **Landed:** 0.3.30
> **Depends on:** _none_
> **Kind:** tooling — land path only; no public API

---

## Overview

Post-merge land was opening `index-fill/*` PRs on every release to mirror tags into
`plans/INDEX.md`. Version truth is already plan `Landed:` + annotated tag + git-bug
`landed:`. INDEX is an optional human catalog.

This plan makes INDEX fill **opt-in** (`--index-fill`); default land emits
`INDEX_FILL=skipped`.

### Delivered vs. deferred

| | Prior | End |
|---|---|---|
| `plan-tag-on-merge.sh` INDEX | Always fill | Default skip; `--index-fill` opt-in |
| Tag / Landed: / git-bug | Unchanged | Unchanged |
| Delete INDEX.md | Not this plan | Deferred |

### Unchanged behaviors

- Feature branches still never stage INDEX
- `plan-index-fill-on-land.sh` still works when invoked explicitly

---

## Non-Goals

- Deleting `plans/INDEX.md`
- Auto-merging historical index-fill PRs

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Humans expect INDEX row after land | Med | Docs + `INDEX_FILL=skipped` in land output |

---

## Global Constraints

- Never push `master`; never merge as Claude

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Default skip + docs/tests | Script + skill/PROJECT + bats |
| 2 | Commit & Tag | Land-prep; PR; tag at land |

---

## Decision Log

| ID | Decision | Outcome |
|---|---|---|
| D1 | Opt-in `--index-fill` vs delete INDEX | Opt-in first; delete later if wanted |

### D1 — Opt-in first

Remove land-path tax without deleting the catalog file or hybrid repair tools.

---

## Phase 1 — Default skip + docs/tests

### Checklist

- [x] `DO_INDEX_FILL=false`; `--index-fill` opt-in; `--no-index-fill` kept
- [x] `INDEX_FILL=skipped` when not filling
- [x] gh-pr-merge skill + PROJECT.md
- [x] plan-index-fill when: opt-in wording; bats green

---

## Phase 2 — Commit & Tag

### Checklist

- [ ] Land-prep squash; plan-final PR
- [ ] No release tag on feature branch
