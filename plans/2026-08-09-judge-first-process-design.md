# Judge-First Process Design

> **Release:** patch
> **Landed:** 0.4.13
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

This plan hardens the agent-driven development process with three mechanical improvements: (1) mandatory file+section citations on every `code-review` finding so repeated violations can be traced to the rule that needs strengthening; (2) a `### Judge` subsection in every non-exempt plan phase that captures the testable predicate the phase must satisfy, written before implementation begins; and (3) enforcement at `phase-implement` time that verifies a Judge section exists, commits the failing judge tests before any implementation code is written, and verifies they pass after.

### Delivered vs. deferred

| Process area | Before this plan | After this plan |
|---|---|---|
| Code-review RULE: lines | Rule name inline only (`@escaping closure prohibited`) | Bracketed citation required: `[coding-standards/swift/01-NoEscaping.md §2.1]` |
| Plan-phase acceptance criterion | Final build+test check, written retrospectively | `### Judge` subsection written upfront; verifiable before implementation begins |
| Phase-implement gate | Verifies build and tests pass at end | Verifies Judge section exists; commits RED tests before implementation; verifies GREEN after |
| Model-selection and discard-bootstrap patterns | Not addressed | Deferred (non-goals) |

### Unchanged behaviors

- All existing plans and their checklist items remain valid; the `### Judge` Must-fix check in `plan-review` applies only to plans reviewed after Phase 2 lands.
- All existing `code-review` findings without citation remain valid during this plan's own implementation; the citation requirement activates only after Phase 1 lands.
- Phase 0, Phase N-1, and Phase N retain their single-commit shape; the two-commit (RED + GREEN) structure applies only to judged phases.
- The phase-ledger records completion on the GREEN commit; the RED commit is git-verifiable evidence only.

---

## Non-Goals

- No changes to Swift source files — this is a pure process plan.
- No new skills created — all changes are additive edits to existing skill files and the plan template.
- The "discard bootstrap" pattern from the Graph Engineering article is not addressed; it does not map to a library-development workflow where Phase 0 produces git state, not file artifacts.
- Model selection (Sonnet workers / Opus reviewers) is not addressed; build time, not inference cost, is the bottleneck here.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `plan-review` Must-fix check breaks existing plans mid-implementation | Low | Check scoped to non-exempt phases only; existing checked-in plans are not retroactively re-reviewed |
| Phase 3 scout-brief changes cause `PREREQUISITES_MET: no` on plans with valid exemptions | Med | Exempt phases (0, N-1, N) explicitly enumerated; scout checks `JUDGE_PRESENT: exempt` before blocking |
| Two-commit structure causes phase-ledger to record the wrong (RED) commit | Low | Phase-ledger records completion on the GREEN commit; spec is explicit; step order in phase-implement enforces this |

---

## Global Constraints

- No `Any`, no `@escaping` closures outside macro targets, no class inheritance
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- This plan introduces no Swift source changes; constraints above are inherited by the repo but not exercised by any phase

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Two-commit vs. one-commit for judged phases | Wanted git-verifiable proof that judge tests were failing before implementation began | One commit (judge + implementation together); two commits (RED then GREEN) | Two commits: RED (judge tests only, all failing) + GREEN (implementation, judge tests now passing). Phase-ledger records completion on GREEN commit only. |
| D2 | Which phases are exempt from Judge | Some phases have no testable unit by nature (housekeeping, docs, commit) | All phases required; only terminal phases exempt; require splitting instead of exempting | Phase 0 (Housekeeping), Phase N-1 (Docs/Exports), Phase N (Commit & Tag) are exempt. Non-exempt phases with no testable unit must be split rather than exempted. |
| D3 | Citation scope for RULE: lines | Human-readable topic keys vs. exact file paths | Topic keys (e.g. `coding-standards: swift no-@escaping`) — not grep-able; exact path+section | Exact file path + section heading within `.claude/`. Grep-ability over readability: three occurrences of the same citation signals the source rule needs strengthening. |
| D4 | Where the Judge gate lives | Single gate is a single point of failure | `plan-review` only; `phase-implement` only; both | Both: `plan-review` Must-fix check at authoring time; scout `PREREQUISITES_MET: no` at implementation time if plan-review was bypassed. Defence in depth. |

### D1 — Two-commit shape for judged phases

Combining judge tests and implementation in a single commit makes it impossible to verify after the fact that the judge was genuinely failing before implementation began. The RED commit is git-verifiable proof: a reader can check out the RED SHA and confirm every `@Test` function named in the `### Judge` section fails before any implementation exists. The phase-ledger records completion only on the GREEN commit; the RED commit is evidence, not a phase milestone.

### D2 — Exempt phases

Housekeeping (Phase 0), Docs/Exports (Phase N-1), and Commit & Tag (Phase N) have no testable unit by nature. Rather than allowing ad-hoc exemptions, exemptions are enumerated and scaffolded by `plan-create`. Any non-exempt phase whose author believes it has no testable unit must split it: extract the untestable part into a housekeeping sub-phase (exempt) and keep the testable work in a phase that can have a Judge. This prevents the exemption from becoming a loophole.

### D3 — Citation scope

A rule citation like `@escaping closure prohibited` cannot be grepped. A citation like `[coding-standards/swift/01-NoEscaping.md §2.1]` can. When the same citation appears three times in session review logs, it signals the rule at that path+section needs strengthening — one sentence added to the source file eliminates the entire recurrence class. The feedback loop from "repeated finding" to "fix the rule" requires grep-ability.

### D4 — Defence in depth for Judge gate

`plan-review` catches a missing `### Judge` section at authoring time, before `phase-implement` is ever invoked. The scout check in `phase-implement` catches it if someone bypasses `plan-review`. Neither gate alone is sufficient: `plan-review` can be skipped, and the scout check is useful only when the plan exists. Together they make bypassing the judge requirement require deliberate effort.

---

## Architectural Notes

This plan introduces no new architectural constraints on the Swift library. All changes are to `.claude/` skill files and the plan template. The two-commit (RED + GREEN) shape for judged phases is a new invariant on the `phase-implement` workflow, not on the Swift codebase.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| RULE: lines include grep-able file+section citation | 1 | Edit `agent-brief.md` report format section | grep `agent-brief.md` for `\[.*§.*\]` pattern |
| Every non-exempt phase has `### Judge` before `### Steps` | 2 | Edit `plan-template.md`; add Must-fix check to `plan-review/SKILL.md` | `plan-review` Must-fix check on a new plan |
| Phase-implement commits RED before implementation, verifies GREEN after | 3 | Edit `scout-brief-spec.md` (add JUDGE: field); edit `phase-implement/SKILL.md` (add Step 6.5) | Run `phase-implement` on a judged phase; confirm two-commit shape |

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
