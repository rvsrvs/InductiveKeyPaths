# Portability Enforcement and Scope Fixes for Skills, Workflows, and Scripts

> **Release:** patch
> **Landed:** _assigned at land_
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

This plan makes skill/workflow/script **portability a first-class, enforced property** of the
`.claude/` tooling, then fixes the artifacts that currently violate it. The root defect is a
resolution anti-pattern: 18+ files locate their _own_ bundled resources via
`$(git rev-parse --show-toplevel)/.claude/…`, which resolves to the _consuming_ project when an
artifact runs anywhere but its home repo — silently misfiring at user scope. Workflows
(`.claude/workflows/*.js`) and shared scripts (`.claude/scripts/*.sh`) share the same bug.

The fix has two halves, in this order. First an **enforcement scaffold** — a canonical
resolution rulebook, a deterministic classifier (`check-portability.sh`) that derives each
artifact's effective scope and checks it against an optional declared contract, new
`PORTABILITY_*` review signals, a `portability` skill-review rule family, and gate rules in
`coding-standards`, `script-review`, and `workflow-review`. Second, the **port** — sweep the
offending skills, workflows, and shared scripts to the correct resolution mechanism so the
scaffold goes green. The enforcement is authored first _deliberately_: its failing output is the
port's worklist, and the authoring/review tooling porting itself is the rule's first dogfood.

### Delivered vs. deferred

| Artifact | Prior state | This plan end state |
|---|---|---|
| Skills | own resources via `git rev-parse` toplevel; scope implicit | own resources via `${CLAUDE_SKILL_DIR}`; intended-portable set declares `portable: true` (verified) |
| Workflows | `.js` reconstructs paths via toplevel; user-scope loadability unknown | receive `${CLAUDE_SKILL_DIR}`/`${CLAUDE_PROJECT_DIR}` via `args`; loadability spike resolved |
| Shared scripts | 47 `.claude/scripts/*`, scope unclassified | derived + reported; the few portable ones declare `# portability: any`; transitive closure checked |
| Enforcement | none — a one-time manual audit | `check-portability.sh` + `PORTABILITY_*` signals + `portability` rule family + gate rules + bats fixtures |
| Deferred | — | commit-time hard-block hook (review-gate enforcement only); porting project-bound skills; changing Claude Code's native location-based scope |

### Unchanged behaviors

Explicit regression contract — these must remain true after this plan:

- Every existing skill keeps its invocation command and current behavior; only _path resolution_
  changes. No skill is renamed, removed, or re-scoped in the runtime (location still decides level).
- Project-bound skills (`git-commit`, `gh-*`, `issue-*`, `wiki-*`, `phase-*`, `plan-*`) keep
  resolving the **repo they act on** via `${CLAUDE_PROJECT_DIR}` / `git rev-parse` — the rule
  never flags subject-repo resolution.
- `skill-review` verdict semantics are unchanged except for the one added rule family; existing
  families and their thresholds are untouched.
- `check-rule-families-sync.sh` still passes (kept in lockstep across all four sources).
- The develop → plan → implement → review → merge lifecycle skills behave identically.
- The already-hardened `project-*` skills continue to pass their harness and the new gate.

---

## Non-Goals

- Porting genuinely project-bound skills to user scope. They receive only the universal
  own-resource fix and an accurate _derived_ scope report — not a `portable` declaration.
- Changing Claude Code's native scope model. Level is still decided by install **location**; our
  `portable:` / `# portability:` markers are advisory to the runtime and enforced only by our gate.
- A commit-time hard-block hook. Enforcement in this plan is via the review gates, the sync
  guard, and bats fixtures. A `pre-commit` `check-portability.sh` invocation is a documented
  follow-up, not built here.
- Restructuring `~/.claude` or its git control (handled separately) and touching Point-Free
  `pfw-*` vendor symlinks.
- Executing the physical relocation of shared scripts into a user-scope directory; this plan
  _classifies and declares_ them and fixes consumers' resolution, leaving relocation to the
  separate portable-pack rollout.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| User-scope workflows do not load, breaking `skill-review`'s judgment tier at user scope | Med | Phase 5 opens with a loadability spike; contingency in D5 — the deterministic tier ports regardless, and the fan-out is documented as project-only or invoked via absolute `scriptPath` |
| Suffix heuristic false-positives on legitimate subject-repo `git rev-parse` (git/gh skills) | Med | Signal keys strictly on a `/.claude/skills` or `/.claude/scripts` suffix after toplevel; Phase 2 ships a git/gh fixture proving no false flag |
| Adding a rule family desyncs `criteria.md` ↔ `rules/` ↔ `skill-review.js` ↔ `.rhai` | Med | Update all four atomically in Phase 3; `check-rule-families-sync.sh` is in that phase's gate |
| Scope creep across ~60 skills | Med | Derive-and-report for all; only _declare_ and _port_ the intended-portable set |
| Removing `skill-optimize`'s project corpus loses eval data | Low | Corpus stays project-scoped; the ported machinery ships an empty corpus scaffold, not deleted data |
| Rulebook text drifts across skill-creator / rule file / coding-standards | Med | Single canonical file (`skill-creator/references/resource-resolution.md`); all others cite it, none restate it |

---

## Global Constraints

One line each — invariants every phase must respect:

- **Bash-5 only** (`#!/opt/homebrew/bin/bash`); every script `shellcheck`-clean and `shfmt`-clean.
- **Workflows are JS harness-only** (`.claude/workflows/*.js`); every changed workflow passes `/workflow-review`.
- **Deterministic gates clean** — `markdownlint-cli2` + `vale` (via `/markdown-review`) on markdown; `shellcheck`/`shfmt` on scripts.
- **The core invariant:** no `portable`-declared artifact may depend on a project-bound artifact (the transitive-closure check).
- **Own vs. subject:** own resources → `${CLAUDE_SKILL_DIR}` (skill markdown/`allowed-tools`) / `BASH_SOURCE` (scripts) / `args`-passed dir (workflows); the _subject repo_ → `${CLAUDE_PROJECT_DIR}` or `git rev-parse`.
- `check-rule-families-sync.sh` passes after any rule-family change.
- Skill `description:` fields stay WHEN-only, third person, ≤ 500 chars (`/context-review`).

> **Phase gate (non-Swift).** This plan writes no Swift, so the standard `phase-gate.md` Swift
> items (`XcodeRefreshCodeIssuesInFile`, `BuildProject`, `swiftformat`, `swiftlint`) do not apply.
> Each phase substitutes the gate matching its artifact: **scripts** → `shellcheck` + `shfmt` +
> `/script-review` + its `bats` suite; **skills/markdown** → `/markdown-review` + `/skill-review`
> (+ `/context-review` when `description:`/CLAUDE.md changed); **workflows** → `/workflow-review`.
> Every implementation phase additionally ends with `check-portability.sh` at its expected state.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Enforcement authored before the port | The port must satisfy a spec, not vibes | Port-first; enforcement-first | Enforcement-first — its failing output is the worklist; the tooling porting itself is the first dogfood |
| D2 | Scope is derived; declaration is optional and verified | A mandatory `scope` field on 60 skills rots | Mandatory field; no field; optional verified opt-in | Derive-and-report for all; optional `portable: true` treated as a checked contract on the intended-portable set |
| D3 | One classifier over all three artifact kinds | Skill portability depends transitively on its scripts/workflows | Per-kind checkers; one shared classifier | One `check-portability.sh` classifying skill dir \| workflow \| shared script; enforces the closure edge |
| D4 | Per-artifact own-resource mechanism | `${CLAUDE_SKILL_DIR}` is not in a script's env | Uniform var; per-artifact | `${CLAUDE_SKILL_DIR}` in skill markdown/`allowed-tools`; `BASH_SOURCE` in scripts; `args`-passed dir in workflows |
| D5 | Workflow judgment tier gated on a loadability spike | User-scope workflow discovery is unverified | Assume it works; spike first | Spike in Phase 5; deterministic tier ports regardless; fan-out contingency recorded |

### D1 — Enforcement authored before the port

The earlier manual audit found the anti-pattern but produced no artifact that keeps it fixed.
Writing the classifier and rule family first means the port is measured against a spec: a phase
is done when `check-portability.sh` is green, not when someone eyeballs a diff. Because the
authoring (`skill-creator`) and review (`skill-review`) tooling are themselves among the
offenders, porting them _is_ the rule's first end-to-end test — if `skill-review` cannot review
itself clean against `portability`, the rule is not real.

```text
Phase 1 (rulebook) → Phase 2 (classifier fails on today's tree) → Phase 3 (gates)
                                   │
                                   └── the failing list IS the Phase 4–6 worklist
```

### D2 — Scope is derived; declaration is optional and verified

A `scope:` field on every skill restates what its dependencies already imply and rots the moment
someone adds a `git-bug` call. Instead the classifier **derives** an effective scope
(`portable` iff own-resource-clean ∧ no un-degraded project infra ∧ no project-only deps) and
**reports** it for every artifact. An _optional_ `portable: true` (skills) / `# portability: any`
(shared scripts) is then treated as a **checked assertion**: declared-portable but derived
project-bound is a Must-fix contradiction. The axis is binary (project-bound vs portable);
"user-only" is a near-empty category and is not modeled.

```text
absent      → derive + report; enforce only the universal own-resource rule
portable:true → assert derived == portable; contradiction ⇒ Must-fix
```

### D3 — One classifier over all three artifact kinds

A skill can look portable in isolation yet call a project-bound shared script one hop away. A
single classifier that understands all three artifact kinds can therefore enforce the dependency
_edge_: a `portable` skill may depend only on portable workflows and portable shared scripts.
Bundled scripts inherit their owning skill's contract (no separate declaration); only _shared_
scripts — which have no owning skill — are classified independently.

```bash
check-portability.sh <skill-dir | workflow.js | shared-script.sh>   # → SCOPE=portable|project + findings
```

### D4 — Per-artifact own-resource mechanism

`${CLAUDE_SKILL_DIR}` is a substitution applied to a skill's markdown body and `allowed-tools`
rules — it is **not** an environment variable inside a running `.sh`. So each artifact kind gets
the mechanism that resolves at runtime.

```text
skill SKILL.md / allowed-tools : ${CLAUDE_SKILL_DIR}/scripts/foo.sh   (also removes the perm prompt)
bundled script (own sibling)   : HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
workflow .js                   : args.skillDir / args.projectDir, passed by the invoking skill
subject repo (git/gh skills)   : ${CLAUDE_PROJECT_DIR}  (or git rev-parse — never flagged)
```

### D5 — Workflow judgment tier gated on a loadability spike

Whether the harness loads a **user-scope** workflow (`~/.claude/workflows/` or an absolute
`scriptPath`) is unverified and gates `skill-review`'s per-rule fan-out. Phase 5 resolves it
empirically before investing in the `.js` rewrite. Regardless of outcome, `skill-review`'s
**deterministic tier** (`skill-signals` + `vale-signals` + `decision-signals` + `refresh-graph`)
ports cleanly and gives a working user-scope `/skill-review` gate; only the fan-out is contingent.

---

## Architectural Notes

The spanning invariant is the **resolution rulebook**: one canonical description of how every
`.claude/` artifact locates its own resources versus its subject, with one classifier as the
single source of derivation truth. Declarations are _checked contracts_, never labels — their
only value is that the gate holds them to the derived reality. Portability is defined by the
**dependency closure**, not the artifact in isolation: an artifact is portable iff it and every
artifact it transitively invokes are portable. These three ideas — canonical rulebook, single
classifier, closure-based portability — are the constraints every phase must preserve.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Canonical rulebook exists and is cited, not duplicated | 1, 3 | author `resource-resolution.md`; cite from skill-creator/rule file/coding-standards | `/markdown-review`; grep shows single source |
| Anti-pattern is mechanically detectable | 2 | `check-portability.sh` + `PORTABILITY_*` signals | bats: negative fixtures fail, positive pass |
| Subject-repo resolution is never flagged | 2 | git/gh fixture | bats: git/gh fixture reports `portable`/no-flag |
| Rule stays enforced across mutations | 3 | `portability` family synced; auto-gate on `.claude/` PRs | `check-rule-families-sync.sh`; `/skill-review` |
| Skills resolve own resources correctly | 4 | `${CLAUDE_SKILL_DIR}`/`BASH_SOURCE` sweep; declare `portable:` | `check-portability.sh` green; skill-review self-clean |
| Workflows resolve via passed args | 5 | spike; `args.skillDir` rewrite | `/workflow-review`; closure green |
| Shared scripts classified + closure holds | 6 | classify 47; declare portable few | `check-portability.sh` closure green; `/script-review` |

---

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-1 | [ ] not-started |
| phase-2 | [ ] not-started |
| phase-3 | [ ] not-started |
| phase-4 | [ ] not-started |
| phase-5 | [ ] not-started |
| phase-6 | [ ] not-started |
| phase-7 | [ ] not-started |
| phase-8 | [ ] not-started |

---

## Phase `phase-1` — [ ]

> **Depends on:** _none (root)_



---

## Phase `phase-2` — [ ]

> **Depends on:** phase-1



---

## Phase `phase-3` — [ ]

> **Depends on:** phase-2



---

## Phase `phase-4` — [ ]

> **Depends on:** phase-3



---

## Phase `phase-5` — [ ]

> **Depends on:** phase-4



---

## Phase `phase-6` — [ ]

> **Depends on:** phase-5



---

## Phase `phase-7` — [ ]

> **Depends on:** phase-6



---

## Phase `phase-8` — [ ]

> **Depends on:** phase-7
