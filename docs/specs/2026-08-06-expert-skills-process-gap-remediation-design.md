# Design: Expert Skills + Process Gap Remediation

> **Status:** approved for implementation (brainstorm 2026-08-06; revised 2026-08-06)
> **Scope:** `.claude/skills/` — new expert skills + `plan-review` enhancement + wiki page; no Swift source changes
> **Approach:** one phase per deliverable; Phase 1 authors the three expert skills using `project-*` canonical structure; Phases 2–4 add remaining gaps
> **Release kind:** PATCH
> **Non-goals:** typed phase mode enforcement, federation/multi-machine sync, evergreen git-bug issues
> **Depends on:** `project-*` skill family (unified plan — `project-create` archetype knowledge informs expert skill reference hierarchy)

---

## 1. Background and motivation

A gap analysis comparing the old CAINS role-based system (19 roles, explicit handoff workflows,
typed phase modes, Dolt-backed issue tracking) to the current skills system identified several
functional gaps. The highest-value gaps were addressed in a session on 2026-08-06 by creating
three new skills directly, leaving four items unresolved:

| Gap | Priority | Status |
|---|---|---|
| XcodeBuilder expert (build commands, platform guidance, IDE vs headless) | High | **This plan — Phase 1a** |
| SwiftSyntax AST deep knowledge (visitors, rewriters, node construction, trivia) | High | **This plan — Phase 1b** |
| Swift macro construction advisory (roles, expansion patterns, diagnostics, module setup) | High | **This plan — Phase 1c** |
| Broader Swift compiler expert (generics, ABI, evolution proposals — beyond ownership/Span) | Medium | **This plan — Phase 2** |
| Explicit pipeline handoff map (develop→plan→implement→review→merge routing) | Medium | **This plan — Phase 3** |
| Traceability matrix enforcement in `plan-review` | Medium | **This plan — Phase 4** |

The three expert skills (`xcode-build-expert`, `swift-syntax-expert`, `macro-expert`) are
unbuilt. Phase 1 authors them fresh. Their reference hierarchies must be coordinated with the
canonical project layouts established by the `project-*` skill family — specifically,
`xcode-build-expert` references the Tuist + SPM build paths defined in `project-create`, and
`macro-expert` references the `macro` archetype layout (multi-target `Sources/`, `Playgrounds/`
dev target, `@CompilerPlugin` exemption). Both plans are unified into a single implementation
plan so this sequencing is enforced.

---

## 2. Goals

1. Land the three already-built skills through proper review gates (`skill-review`,
   `script-review`, `markdown-review`) and commit as a single clean unit.
2. Add `swift-compiler-expert` — a hub skill covering the Swift compiler domains not handled by
   `swift-ownership-expert` (generics/protocols, ABI stability, Swift evolution, stdlib
   internals, compiler error interpretation beyond type-checker).
3. Add `pipeline-map` — an invocable skill that routes the develop→plan→implement→review→merge
   pipeline to the right skill at each stage, plus a companion wiki page with the same
   information for human reference.
4. Add a traceability matrix dimension to `plan-review` that flags plans missing a
   requirement→phase→task→verification tracing section (warning, not hard block).

### Non-goals

- `project-configurator` skill (scaffolding new packages from project templates) — deferred.
- Typed phase mode enforcement (abandoned: too high maintenance cost; user decision 2026-08-06).
- Federation / multi-machine sync (single-developer project; not relevant).
- Evergreen issues in git-bug (separate plan; requires git-bug API work).
- Modifying any Swift source, `Package.swift`, or test files.

---

## 3. Constraints

| Constraint | Source |
|---|---|
| No Swift source changes | PATCH release kind; zero risk of regression |
| All scripts use `#!/opt/homebrew/bin/bash` shebang | CLAUDE.md + bash-5 policy |
| Skill descriptions use SDO WHEN-only form (≤500 chars) | `skill-creator` SDO rule |
| `swift-compiler-expert` must not duplicate `swift-ownership-expert` content | Clean scope boundary |
| `pipeline-map` skill body must route, not re-implement each stage | Hub pattern |
| `plan-review` traceability check must be warning-only on first introduction | Avoid blocking existing plans |

---

## 4. Phase model

### Phase 0 — Housekeeping

**Deliverable:** session verified clean  
**Steps:**

1. Run `enforce-worktree-branch.sh --preflight --rebase` on `wt/slot2` — non-zero → HALT.
2. Run `check-agent-swift-tools.sh` — install any missing tools before proceeding.
3. Confirm `wt/slot2` is on branch `wt/slot2` and clean (`git status`).

---

### Phase 1 — Author the three expert skills

**Deliverable:** `xcode-build-expert`, `swift-syntax-expert`, `macro-expert` authored,
reviewed, committed, and PR opened.

**Files to create (~27 new files):**

```text
.claude/skills/xcode-build-expert/   (SKILL.md, scripts/detect-build-environment.sh,
                                       references/xcodebuild/{README,01,02,03},
                                       references/xcode-mcp/{README,01},
                                       references/platforms/{README,01,02,03},
                                       references/diagnostics/{README,01,02})
.claude/skills/swift-syntax-expert/  (SKILL.md, references/{README,01,02,03,04})
.claude/skills/macro-expert/          (SKILL.md, references/{README,01,02,03,04})
```

**Coordination with `project-*` skills:** `xcode-build-expert` references must use the same
Tuist + SPM build paths established by `project-create`. `macro-expert` references must use
the canonical `macro` archetype layout (`Sources/MyMacro/`, `Sources/MyMacroImpl/`, Playgrounds
dev target, `@CompilerPlugin` exemption from coding-standards). Do not duplicate the layout
tables — cross-reference `project-create`'s reference files.

**Steps:**

1. Author all files; cross-reference `project-create` references where layout knowledge overlaps.
2. Run `/skill-review` on each of the three skills — fix any Must-fix findings before continuing.
3. Run `/script-review` on `detect-build-environment.sh` — fix any Must-fix findings.
4. Run `/markdown-review` on all reference `.md` files — fix any Must-fix findings.
5. Run `/git-commit` — all gates must pass.
6. Run `/land-branch` — opens a merge-ready PR.

**Acceptance criteria:**

- All three skills discoverable via their SDO descriptions.
- `detect-build-environment.sh` passes shellcheck and shfmt.
- No broken markdown references in any of the ~27 files.
- `macro-expert` references the `macro` archetype layout from `project-create`, not a duplicate table.
- PR CI green.

---

### Phase 2 — `swift-compiler-expert` skill

**Deliverable:** new `swift-compiler-expert` hub skill covering Swift compiler internals beyond
`swift-ownership-expert`.

**Scope boundary:** `swift-ownership-expert` owns Span types, `~Copyable`, `~Escapable`,
`@lifetime`, and region-scoped APIs. `swift-compiler-expert` owns everything else that is compiler-
or language-level (not library-level): generics, protocols, ABI, Swift Evolution, stdlib
structure, compiler error diagnosis patterns.

**Reference hierarchy:**

```text
.claude/skills/swift-compiler-expert/
├── SKILL.md                              ← hub, navigation map
└── references/
    ├── generics/
    │   ├── README.md
    │   ├── 01-TypeParameters.md          ← where clauses, same-type requirements, conditional conformances
    │   ├── 02-ExistentialsAndOpaque.md   ← any T vs some T, primary associated types, opened existentials
    │   └── 03-ProtocolWitnessTables.md   ← vtable vs witness table, @_alwaysEmitIntoClient, inlining
    ├── abi/
    │   ├── README.md
    │   ├── 01-ABIStability.md            ← @frozen, @inlinable, resilience, library evolution
    │   └── 02-Mangling.md                ← symbol mangling, demangling with `swift demangle`
    ├── evolution/
    │   ├── README.md
    │   └── 01-ProposalIndex.md           ← key SE proposals relevant to this project, linked summaries
    ├── stdlib/
    │   ├── README.md
    │   └── 01-KeyTypes.md                ← Collection/Sequence protocols, UnsafePointer, RawRepresentable
    └── diagnostics/
        ├── README.md
        └── 01-CompilerErrorPatterns.md   ← generic constraint failures, ambiguous overloads, missing conformances
```

**SKILL.md SDO description trigger:** invoked when the user asks about Swift generics
constraints, protocol witness tables, ABI stability / `@frozen` / `@inlinable`, Swift
Evolution proposals, `swift demangle`, or compiler error messages involving generic
specialization or protocol conformance.

**Steps:**

1. Author all files above.
2. Run `/skill-review` — fix Must-fix findings.
3. Run `/markdown-review` — fix Must-fix findings.
4. Run `/git-commit`.
5. Run `/land-branch`.

**Acceptance criteria:**

- Scope boundary with `swift-ownership-expert` is explicit in SKILL.md.
- `generics/03-ProtocolWitnessTables.md` covers `@_alwaysEmitIntoClient` and `@inlinable`
  (the most common ABI-affecting choices in this codebase).
- `abi/01-ABIStability.md` covers `@frozen` (used by InductiveKeyPath types).
- All reference links resolve.

---

### Phase 3 — `pipeline-map` skill + wiki page

**Deliverable:** an invocable `pipeline-map` skill + a wiki page `Development/Pipeline-Map`
that together make the full develop→plan→implement→review→merge pipeline explicit.

**Motivation:** the old CAINS system had `RoleCollaborationWorkflows.md` and `RoleMatrix.md`
documenting exactly how roles handed off to each other. The current skills system has no
equivalent — routing is implicit in skill descriptions. This fills that gap with two views of
the same information: an invocable skill for agents, a wiki page for humans.

**`pipeline-map` skill structure:**

```text
.claude/skills/pipeline-map/
├── SKILL.md    ← routing table + brief description of each stage's skill(s)
```

No `references/` subdirectory needed — this skill is a pure router, not a reference hub. The
SKILL.md body contains the full pipeline table. Each row: stage name, trigger, skill(s) to
invoke, entry condition, exit condition.

**Pipeline stages to map:**

| Stage | Skill(s) | Entry condition | Exit condition |
|---|---|---|---|
| Triage | `issue-triage` | Session start, unknown work queue | Bug table with P0–P3 classification |
| Ideation | `plan-brainstorm` | New feature / improvement idea | Approved design doc in `docs/specs/` |
| Planning | `plan-create` | Approved design doc exists | Plan file in `plans/`, git-bug entry created |
| Review gate | `plan-review` | Plan file exists, pre-implementation | PASS verdict on all 4 dimensions |
| Implementation | `plan-implement` or `phase-implement` | Plan reviewed and approved | All phases committed, ledger complete |
| Code review | `code-review` | Phase implemented | All Must-fix findings resolved |
| Landing | `land-branch` | Phase(s) committed, code-review passed | Merge-ready PR open |
| Merge | `gh-pr-merge` | PR CI green, maintainer approves | Tag pushed by bot |

**Wiki page structure (`Development/Pipeline-Map`):**

- Section 1: Pipeline diagram (Mermaid flowchart of the stages above)
- Section 2: Stage reference table (same content as skill SKILL.md)
- Section 3: Common entry points by intent (new feature / bug fix / process improvement /
  emergency hotfix)
- Section 4: Skill routing quick-reference (alphabetical by skill, which stage it belongs to)

**SDO description trigger:** invoked when the user asks what to do next in the development
pipeline, which skill to use for a given stage, or how to route from one stage to the next.

**Steps:**

1. Author `pipeline-map/SKILL.md`.
2. Run `/skill-review` — fix Must-fix findings.
3. Author wiki page `Development/Pipeline-Map` via `/wiki-ingest`.
4. Run `/markdown-review` on skill file.
5. Run `/git-commit`.
6. Run `/land-branch`.

**Acceptance criteria:**

- Every named skill in the routing table is a real skill in `.claude/skills/`.
- Wiki page passes `/wiki-lint` with no broken references.
- SKILL.md fits in a single context load (≤ ~200 lines).

---

### Phase 4 — Traceability matrix dimension in `plan-review`

**Deliverable:** `plan-review` gains a new check dimension that flags plan files missing a
traceability section mapping requirements → phases → tasks → verification evidence.

**Motivation:** the old CAINS system required every plan to include a traceability matrix.
The current plan structure has no such requirement, and plans can slip through without explicit
requirement-to-verification tracing. This adds the check as a warning dimension (not a hard
block) on first introduction so existing plans are not retroactively broken.

**What changes:**

1. **`plan-review` skill body** — add a new dimension to the review workflow:

   ```text
   Dimension 5 — Traceability
   Check: does the plan include a section (or inline table) mapping each
   stated goal/requirement to: (a) the phase(s) that address it, (b) at
   least one task per phase, (c) how completion will be verified?
   
   Verdict: WARN if section is absent or incomplete; PASS if present;
   does not produce FAIL (informational only on first use).
   ```

2. **`plan-review` workflow** (`.claude/workflows/plan-review.js`) — add Dimension 5 as a
   parallel agent alongside the existing four dimensions. Weight: informational (`WARN` does
   not block COMPLETE verdict).

3. **Plan template** (`.claude/skills/plan-create/references/plan-template.md`) — add a
   traceability section placeholder:

   ```markdown
   ## Traceability
   
   | Goal / requirement | Phase(s) | Key tasks | Verification |
   |---|---|---|---|
   | ...                | ...       | ...       | ...          |
   ```

**Steps:**

1. Read current `plan-review` skill and workflow to understand the existing 4 dimensions.
2. Add Dimension 5 to skill body and workflow.
3. Add traceability section to plan template (if it exists).
4. Run `/skill-review` on `plan-review` — fix Must-fix findings.
5. Run `/git-commit`.
6. Run `/land-branch`.

**Acceptance criteria:**

- Dimension 5 runs as a parallel agent (not blocking the other 4).
- A plan without a traceability section produces `WARN`, not `FAIL`.
- A plan with a complete traceability table produces `PASS` on Dimension 5.
- No change to verdicts for the existing 4 dimensions.

---

## 5. Deliverables summary

| Phase | Deliverable | Files changed / created |
|---|---|---|
| 0 | Session verified | None |
| 1 | 3 expert skills authored | ~27 new files under `.claude/skills/{xcode-build-expert,swift-syntax-expert,macro-expert}/` |
| 2 | `swift-compiler-expert` | ~14 new files under `.claude/skills/swift-compiler-expert/` |
| 3 | `pipeline-map` + wiki | 1 new skill file + 1 wiki page |
| 4 | `plan-review` traceability | `plan-review/SKILL.md` modified; workflow modified; plan template modified (if present) |

**Total new skills after this plan:** `xcode-build-expert`, `swift-syntax-expert`,
`macro-expert`, `swift-compiler-expert`, `pipeline-map` — filling 5 of the 10 gaps identified
in the 2026-08-06 gap analysis.

---

## 6. Open questions (resolved)

| Question | Decision |
|---|---|
| Should `pipeline-map` be a hub with references/ or a flat routing skill? | Flat — pure router, no reference content; single SKILL.md |
| Should traceability check be FAIL or WARN? | WARN on introduction; can upgrade to FAIL in a later plan after plans are updated |
| Should `swift-compiler-expert` cover assembly analysis (old CompilerEngineer had this)? | Out of scope — assembly analysis is niche; add only if a concrete need arises |
| Does `pipeline-map` replace or augment CLAUDE.md routing guidance? | Augments — CLAUDE.md keeps its hard rules; `pipeline-map` is the navigable version |
