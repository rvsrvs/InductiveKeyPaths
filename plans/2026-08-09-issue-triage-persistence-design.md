# Issue Triage Persistence + Dedup Design

> **Release:** patch
> **Landed:** 0.4.14
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

This plan adds a hybrid persistence layer and dedup detection to the `issue-triage` skill.
Triage decisions (priority P0–P3) are written to git-bug labels (`triage:p0` … `triage:decided`)
as the canonical store, with a JSONL write-through cache in `.claude/` for fast reads across
sessions. A fuzzy jq substring-match dedup pass prevents re-filing near-duplicate bugs. The plan
also closes two open bugs: `cf2ff0b` (P2 severity sub-band split in SKILL.md) and `ea481bd`
(priority→label mapping gap in `issue-create.sh`).

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Triage persistence | None — decisions lost between sessions | Hybrid: git-bug labels (canonical) + JSONL cache (fast reads) |
| Dedup detection | None — re-runs re-file existing bugs | Fuzzy jq substring match; `--force-refile` escape hatch |
| P2 severity table | Single P2 row (ambiguous sub-bands) | Distinct `P2-high` and `P2-low` rows in `SKILL.md` |
| Priority→label mapping | Unspecified (bug `ea481bd`) | Documented and wired into `issue-create.sh` |
| UI / reporting | n/a | Deferred |
| `plan-stop-triage.sh` integration | n/a | Deferred |
| Cross-device sync | n/a | Deferred |

### Unchanged behaviors

- `issue-triage` skill invocation interface — same arguments, no new required flags; persistence is additive
- `plan-bug-enumerate.sh --kind bug` output format — consumers (`plan-review`, `issue-fix`, `issue-fix-sweep`) unaffected
- Existing git-bug label taxonomy (`kind:`, `priority:`, `plan:` namespaces) — untouched
- P0–P1 severity signals table in `SKILL.md` — only the P2 sub-band rows are clarified
- `plan-stop-triage.sh` behavior — no changes in this plan

---

## Non-Goals

- UI/reporting changes (HTML, CSV, wiki export)
- Auto-triggering triage from `plan-stop-triage.sh` / `plan-implement` STOP events
- Cross-device / cross-machine sync of triage state
- Concurrent-session locking (`flock` coordination across worktrees running triage simultaneously)
- Changes to the Swift library API or `Package.swift`

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Fuzzy-match false positives — substring match flags unrelated bugs as duplicates and silently skips filing | Medium | Configurable threshold via `TRIAGE_DEDUP_THRESHOLD` env var (default 0.6); `--force-refile` flag bypasses dedup; Phase 4 bats suite catches regressions |
| JSONL cache drift — cache and git-bug labels diverge after manual label deletion | Low | Cache miss falls through to git-bug label read; Phase 3 read path treats cache as advisory only and refreshes on fallback hit |
| Label namespace collision with `plan-stop-triage.sh` or other scripts | Low | New `triage:` prefix vetted against existing label taxonomy in Phase 1 before any writes |

---

## Global Constraints

- Bash 5 only — all scripts use `#!/opt/homebrew/bin/bash`; invoked via `/opt/homebrew/bin/bash script.sh`
- No Python, Perl, or `mapfile`/`readarray` in raw Bash-tool calls
- No `Package.swift` changes — tooling-only plan
- All scripts pass `shellcheck` with zero violations
- All scripts formatted with `shfmt`
- No new `kind:`, `priority:`, or `plan:` labels — only the new `triage:` namespace is introduced

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Hybrid store: labels canonical + JSONL cache | Fast reads across sessions without re-querying git-bug on every run | Labels-only (slow); JSONL-only (not version-controlled with bug); hybrid | Labels are authoritative; JSONL is write-through cache, advisory on read |
| D2 | Fuzzy jq substring dedup | Near-duplicate titles need to match without exact-string fragility | Exact title match (fragile to rephrasing); title hash (fast but opaque); fuzzy jq | jq substring match with configurable threshold; `--force-refile` escape hatch |
| D3 | New `triage:` label namespace | Avoid collision with `kind:`, `priority:`, `plan:` namespaces | Extend existing `priority:` labels; use `triage:` prefix | `triage:` prefix; vetted against existing taxonomy in Phase 1 |
| D4 | No `Package.swift` changes | All deliverables live in `.claude/`; no Swift library impact | n/a | Confirmed; tooling-only plan |

### D1 — Hybrid store: git-bug labels canonical, JSONL write-through cache

Git-bug labels travel with the bug entry — they survive pushes and are queryable offline via
`git bug bug show`. However, enumerating all triaged bugs via `plan-bug-enumerate.sh` on every
skill invocation is slow. A JSONL write-through cache at `.claude/triage-cache.jsonl` allows O(1)
reads by bug ID. The cache is advisory: a cache miss falls through to git-bug label read. If
cache and labels diverge (e.g., after a manual label deletion), the read path detects the miss,
re-reads from git-bug, and refreshes the cache line.

```bash
# Canonical label set for a triaged bug
# git bug bug label new <id> triage:p1
# git bug bug label new <id> triage:decided
```

### D2 — Fuzzy jq substring dedup

Exact title matching is fragile: the same underlying issue surfaces with minor title variations
("Fix plan-implement STOP" vs "plan-implement STOP: Phase 3 completeness"). A jq fuzzy match
normalizes both titles (lowercase, strip punctuation, tokenize) and computes the ratio of
incoming-title tokens that appear in the existing bug's title+body. If the ratio meets or exceeds
`TRIAGE_DEDUP_THRESHOLD` (default 0.6), the bug is flagged as a duplicate and filing is skipped
with a warning. `--force-refile` bypasses the check entirely for intentional re-files.

```bash
# Conceptual: configurable threshold
TRIAGE_DEDUP_THRESHOLD="${TRIAGE_DEDUP_THRESHOLD:-0.6}"
# triage-dedup-check.sh --title "..." exits 2 if duplicate, 0 if clear
```

### D3 — New `triage:` label namespace

The existing taxonomy uses `kind:bug`, `kind:plan`; `priority:high`, `priority:low`; `plan:<slug>`.
A `triage:` prefix is unambiguous and does not collide. The full label set is:
`triage:p0`, `triage:p1`, `triage:p2-high`, `triage:p2-low`, `triage:p3`, `triage:decided`.
The `triage:decided` sentinel lets the read path confirm a persisted decision exists without
parsing every priority label.

### D4 — No `Package.swift` changes

All deliverables live in `.claude/skills/issue-triage/` and `.claude/scripts/`. The Swift
library, its `Package.swift`, and all `Sources/` / `Tests/` targets are untouched by this plan.

---

## Architectural Notes

The persistence design follows the established git-bug idiom: git-bug labels are the CRDT store;
scripts are stateless readers/writers. The JSONL cache is never authoritative — it is a
performance optimization. Any script that reads the cache must handle a cache miss gracefully by
falling through to git-bug. The `triage:decided` sentinel label is the canonical "this bug has a
persisted decision" signal; the JSONL cache is derived state and may be deleted and rebuilt from
the label store without data loss.

All new scripts are bash-5 only, run under `flock` where they mutate the JSONL cache, and run
under `with_gitbug_lock` where they mutate git-bug labels. They emit structured output consumed
by `issue-triage.js`.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Persist triage decisions across sessions | 1, 2, 3 | Schema, `triage-cache-write.sh`, `triage-cache-read.sh` | bats: read-back fidelity test |
| Skip already-triaged bugs on re-run | 3 | `triage-cache-read.sh` read path in `issue-triage.js` | bats: idempotency test |
| Detect near-duplicate bugs before filing | 4 | `triage-dedup-check.sh` jq fuzzy match | bats: dedup precision test |
| Priority→label round-trip (close `ea481bd`) | 1, 5 | Mapping table + `issue-create.sh` wiring | bats: round-trip test |
| Fix P2 severity sub-band split (close `cf2ff0b`) | 1, 5 | `SKILL.md` table update; bug closed | Phase 6 checklist |
| No regression in `plan-bug-enumerate.sh` output | 5 | No changes to `plan-bug-enumerate.sh` | `/script-review` in Phase 5 |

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



---

## Phase `phase-4` — [x]

> **Depends on:** phase-3



---

## Phase `phase-5` — [x]

> **Depends on:** phase-4



---

## Phase `phase-6` — [x]

> **Depends on:** phase-5



---

## Phase `phase-7` — [x]

> **Depends on:** phase-6
