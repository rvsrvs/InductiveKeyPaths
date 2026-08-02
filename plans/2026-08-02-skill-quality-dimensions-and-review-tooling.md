# Skill Quality Dimensions and Review Tooling

> **Release:** patch
> **Landed:** 0.3.28
> **Depends on:** _none_
> **Kind:** tooling — skill authoring vocabulary, plan-create/plan-review map lean, skill-review/skill-graph scripts; no public API or `Package.swift` changes

---

## Overview

Session work that separates **quality dimensions** (trade-offs) from **enforceable rules**,
leans plan skills to map-not-a-manual, and scripts the skill-review post-graph path plus
deep-mode rule-family lockstep.

### Delivered vs. deferred

| | Prior state | This plan end state |
|---|---|---|
| Skill quality vocabulary | Review criteria called “dimensions”; no four trade-offs | discoverability / usability / token efficiency / improvability in `skill-creator`; rules gated only in `skill-review` |
| plan-create | Overweight SKILL.md; Dewey/`0.N.0` residue | Lean map + date-slug references; land-time version template |
| plan-review | Overweight `COMPLETE` block | Dual-dispatch shell + `post-review-actions.md` |
| Focus graphs | Hand-rolled BFS/Mermaid after skill-review | `generate-focus-graph.sh` |
| Deep skill-review lists | Could drift vs criteria `##` | `check-rule-families-sync.sh` + renamed Complexity section |
| skill-signals | Count-only section/vale | `SECTIONS_OVER_300_NAMES`, `VALE_DETAIL` |

### Unchanged behaviors

- Swift package API, tests, and `Package.swift` dependencies
- plan-review multi-agent orchestration (still workflow-backed)
- Maintainer-only merge; bot tag-on-merge only

---

## Non-Goals

- Full skill-corpus map lean beyond plan-create / plan-review / skill-*
- Fixing pre-existing `gh-pr-merge` `SCRIPTABILITY_RUN` bats expectation
- Promoting additional skills to workflows

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Rule-family lists drift again | Med | `check-rule-families-sync.sh` on change |
| Focus graph edge false positives | Low | Same `find-edges.sh` as before |

---

## Global Constraints

- Zero warnings mandatory (N/A — no Swift)
- Brew bash 5 only for project scripts
- Never push `master`; never merge as Claude

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Vocabulary + skill map lean | skill-creator/review/graph; plan-create; plan-review; dual workflows |
| 2 | P0/P1 scripts + signals | generate-focus-graph; check-rule-families-sync; skill-signals detail |
| 3 | Commit & Tag | Land-prep stamp; PR; version at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Four quality dimensions vs enforceable rules | Agents conflated checklist rules with trade-offs | Single “dimensions” list; split vocabulary | Split: trade-offs in skill-creator; rules in criteria |
| D2 | Script focus-graph generate | Session hand-rolled BFS 4× | Leave in skill-graph prose only | `generate-focus-graph.sh` |

### D1 — Split vocabulary

Quality dimensions compete (discoverability vs token efficiency, etc.). Rule families do not
trade off — they are threshold gates. Confusing them made skill-review score the wrong thing.

### D2 — Script local graphs

Post-review graph refresh is pure mechanism: edges → BFS → Mermaid → mmdc → stale check.

---

## Phase 1 — Vocabulary and skill map lean

### Goal

Codify four quality dimensions; gate rules only in skill-review; lean plan-create and plan-review.

### Checklist

- [x] skill-creator quality dimensions + dual validate pass
- [x] skill-review criteria/SKILL/workflows use rule-family language
- [x] plan-create extractions + date-slug template alignment
- [x] plan-review `post-review-actions.md` extract
- [x] AGENTS.md / PROJECT.md map rows aligned

---

## Phase 2 — Review tooling scripts and signals

### Goal

P0 focus-graph script; P1 rule-family sync + richer skill-signals.

### Checklist

- [x] `skill-graph/scripts/generate-focus-graph.sh`
- [x] skill-review post-review calls graph-stale + generate-focus-graph only
- [x] `skill-review/scripts/check-rule-families-sync.sh` green (9 families)
- [x] criteria `## Complexity (scriptability + decomposition)` lockstep with JS/Rhai
- [x] skill-signals `SECTIONS_OVER_300_NAMES` + `VALE_DETAIL`

---

## Phase 3 — Commit & Tag

### Goal

Ship as patch release: commit, land-prep prospective version, merge-ready PR. Tag at land.

### Checklist

- [x] CHANGELOG entry for this plan
- [ ] Working tree clean after land-prep squash
- [ ] Plan-final PR open (maintainer merges; bot tags)
- [ ] No release tag on feature branch
