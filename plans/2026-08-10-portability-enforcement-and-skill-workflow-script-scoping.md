# Portability Enforcement and Scope Fixes for Skills, Workflows, and Scripts

> **Release:** patch
> **Landed:** _assigned at land_
> **Spec:** docs/specs/2026-08-10-portability-resolution-design.md (authored in Phase 1)

---

## Overview

This plan makes skill/workflow/script **portability a first-class, enforced property** of the
`.claude/` tooling, then fixes the artifacts that currently violate it. The root defect is a
resolution anti-pattern: roughly 40+ lines across skills, workflows, and shared scripts locate
their _own_ bundled resources via `$(git rev-parse --show-toplevel)/.claude/…`, which resolves to
the _consuming_ project when an artifact runs anywhere but its home repo — silently misfiring at
user scope. (The exact count is established by the Phase 0 baseline step; "40+" is approximate.)
Workflows (`.claude/workflows/*.js`) and shared scripts (`.claude/scripts/*.sh`) share the same bug.

The fix has two halves, in this order. First an **enforcement scaffold** — a canonical
resolution rulebook, a deterministic classifier (`check-portability.sh`) that derives each
artifact's effective scope and checks it against an optional declared contract, new
`PORTABILITY_*` review signals, a `portability` skill-review rule family, and gate rules in
`coding-standards`, `script-review`, and `workflow-review`. Second, the **port** — sweep the
offending skills, workflows, and shared scripts to the correct resolution mechanism so the
scaffold goes green. The enforcement is authored first _deliberately_: its failing output is the
port's worklist, and the authoring/review tooling porting itself is the rule's first dogfood.

### Delivered vs. deferred

| Artifact | Prior plan end state | This plan end state |
|---|---|---|
| Skills | own resources via `git rev-parse` toplevel; scope implicit (baseline count: Phase 0 commit) | own resources via `${CLAUDE_SKILL_DIR}`; intended-portable set declares `portable: true` (verified) |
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
>
> **Judge-exempt phases (closed list):** Phase 0 (Housekeeping), Phase N-1 (Exports/Docs/CHANGELOG),
> and Phase N (Commit & Tag) are unconditionally exempt. Any other phase may declare
> `> Judge: exempt — …` _only_ when its correctness predicates are mechanically verified by
> another **named** phase's tests — name that phase in the exemption note. Declaring exemption on
> the grounds of "documentation phase" alone, without naming the mechanical verification phase,
> is not valid.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Branch gate green; prior plan all `[x]`; deferred items noted |
| 1 | Resolution rulebook + spec | Canonical `resource-resolution.md`, design doc, the derived-scope + declared-contract model |
| 2 | Deterministic classifier + signals | `check-portability.sh` (skill \| workflow \| script), `PORTABILITY_*` signals, bats fixtures |
| 3 | Gate integration | `portability` rule family (4 sources synced); coding-standards / script-review / workflow-review rules; skill-creator citation |
| 4 | Port skills | Sweep skill-creator, skill-graph, skill-review (det. tier), skill-optimize; declare `portable:`; dogfood |
| 5 | Port workflows | Loadability spike; `args`-passed dirs; workflow closure green |
| 6 | Port shared scripts | Classify the 47; declare the portable few; transitive closure green |
| 7 | Exports, Docs, CHANGELOG | CLAUDE.md map update, context-review, CHANGELOG, stale-ref sweep |
| 8 | Commit & Tag | Plan-final commit; release kind recorded; version tag at land |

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

```text
check-portability.sh <skill-dir | workflow.js | shared-script.sh>   # → SCOPE=portable|project + findings
```

### D4 — Per-artifact own-resource mechanism

`${CLAUDE_SKILL_DIR}` is a substitution applied to a skill's markdown body and `allowed-tools`
rules — it is **not** an environment variable inside a running `.sh`. So each artifact kind gets
the mechanism that resolves at runtime.

```text
skill SKILL.md / allowed-tools : ${CLAUDE_SKILL_DIR}/scripts/foo.sh   (also removes the perm prompt)
bundled script (own sibling)   : SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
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
| Authoritative anti-pattern count established before porting | 0 | baseline grep recorded in commit message | commit message present; Phase 4–6 worklist derived from it |
| Canonical rulebook exists and is cited, not duplicated | 1, 3 | author `resource-resolution.md`; cite from skill-creator/rule file/coding-standards | `/markdown-review`; grep shows single source |
| Anti-pattern is mechanically detectable | 2 | `check-portability.sh` + `PORTABILITY_*` signals | bats: negative fixtures fail, positive pass |
| Subject-repo resolution is never flagged | 2 | git/gh fixture | bats: git/gh fixture reports `portable`/no-flag |
| Rule stays enforced across mutations | 3 | `portability` family synced; auto-gate on `.claude/` PRs | `check-rule-families-sync.sh`; `/skill-review` |
| Judge-exempt classification is closed, not open-ended | 3 | add closed-list rule to `coding-standards` (or plan-gate docs); codify "exempt only when named mechanical verification exists" | `/markdown-review`; `check-rule-families-sync.sh` if added as a gate rule |
| Skills resolve own resources correctly | 4 | `${CLAUDE_SKILL_DIR}`/`BASH_SOURCE` sweep; declare `portable:` | `check-portability.sh` green; skill-review self-clean |
| Workflows resolve via passed args | 5 | spike; `args.skillDir` rewrite | `/workflow-review`; closure green |
| Shared scripts classified + closure holds | 6 | classify 47; declare portable few | `check-portability.sh` closure green; `/script-review` |

---

## Phase 0 — Housekeeping

### Goal

Confirm the starting state is clean before implementation begins.

### Prerequisites

Fresh session on `wt/claude`.

> Judge: exempt — housekeeping phase has no testable unit beyond the gate itself.

### Steps

1. Run the branch gate: `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`
2. Confirm prior plan `2026-08-09-session-audit-interrupt-detection` is all `[x]` in `plans/INDEX.md` and the working tree is clean.
3. Run `grep -rE '\$\(git rev-parse --show-toplevel\)/\.claude/(skills|scripts)' .claude/skills .claude/scripts .claude/workflows 2>/dev/null | wc -l` and record the line count in the phase commit message — this is the authoritative baseline the rest of the plan works from. (Supersedes the approximate "18+" count in the Overview; the Overview prose is intentionally approximate; the commit message is the ground truth.)
4. Note any open P1/P2 bugs that may affect this plan's scope; record in the phase commit message.

### Checklist

- [ ] Branch gate green; working tree clean
- [ ] Prior plan `2026-08-09-session-audit-interrupt-detection` all `[x]` in `plans/INDEX.md`
- [ ] Authoritative anti-pattern line count recorded in the commit message
- [ ] Open P1/P2 blockers reviewed; none block this plan's scope

---

## Phase 1 — Resolution rulebook + spec

### Goal

Establish the single canonical description of resource resolution and the derived-scope +
declared-contract model, so every later phase cites one source.

### Interfaces

- **Consumes:** none (first phase).
- **Produces:** `.claude/skills/skill-creator/references/resource-resolution.md` (canonical
  rulebook); `docs/specs/2026-08-10-portability-resolution-design.md` (design doc); the defined
  vocabulary — the five resolution buckets, the `portable:` / `# portability:` contract, and the
  transitive-closure definition — referenced by all later phases.

### Prerequisites

Fresh session on `wt/claude`; session-start branch gate green.

> Judge: exempt — documentation phase. Its predicates are tested by the Phase 2 classifier and
> fixtures, which encode the rulebook mechanically.

### Steps

1. Author `resource-resolution.md`: the five buckets (own-markdown, own-script, sibling, shared
   infra, subject repo), each with the correct mechanism (D4), plus the workflow-`args` variant
   and the bundled-inherits/shared-declares rule for scripts.
2. Define the derived-scope algorithm and the optional declared contract (D2) in prose precise
   enough to implement verbatim in Phase 2.
3. Write the design doc under `docs/specs/` capturing D1–D5 and the closure definition.
4. Add cross-references _using the rulebook's own mechanism_ (`${CLAUDE_SKILL_DIR}/../…`) as a
   dogfood example inside the rulebook.

### Checklist

- [ ] `resource-resolution.md` enumerates all five buckets + the workflow and script variants
- [ ] Derived-scope algorithm + declared-contract semantics stated implementably
- [ ] `docs/specs/2026-08-10-portability-resolution-design.md` records D1–D5 and the closure rule
- [ ] `/markdown-review` clean on both new files
- [ ] `/skill-review` run on `skill-creator` (new reference file affects its reviewable surface)
- [ ] `/context-review` run if any `description:` or CLAUDE.md text changed

---

## Phase 2 — Deterministic classifier + signals

### Goal

Make the anti-pattern mechanically detectable and give every artifact a derived scope.

### Interfaces

- **Consumes:** the rulebook and derived-scope algorithm from Phase 1.
- **Produces:** `.claude/skills/skill-review/scripts/check-portability.sh` (classifies a skill
  dir, a workflow `.js`, or a shared script → `SCOPE=portable|project` + findings, checks a
  declared assertion, and validates the transitive closure); new `PORTABILITY_*` keys in
  `skill-signals.sh`; bats fixtures under `skill-review/tests/`.

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- `tests/check-portability.bats`: a **det-negative** fixture (own-resource `git rev-parse`
  toplevel ref) makes the classifier exit non-zero; a **det-positive** fixture
  (`${CLAUDE_SKILL_DIR}`) exits zero.
- `tests/check-portability.bats`: a **subject-repo** fixture modeled on a git/gh skill (toplevel
  with _no_ `/.claude/skills|scripts/` suffix) is **not** flagged.
- `tests/check-portability.bats`: a **closure** fixture — a `portable`-declared skill depending
  on a project-bound shared script — exits non-zero.
- `tests/skill-signals.bats`: `PORTABILITY_SELF_TOPLEVEL_REFS` counts the anti-pattern;
  `PORTABILITY_SKILLDIR_IN_SCRIPT` flags `${CLAUDE_SKILL_DIR}` inside a `.sh`.

> These bats cases must fail (RED) before the classifier/signals exist and pass (GREEN) after.

### Steps

1. Write the failing bats fixtures and cases first (RED); commit them.
2. Implement `check-portability.sh` per the Phase 1 algorithm: derive scope, key the toplevel
   anti-pattern strictly on the `/.claude/skills|scripts/` suffix, honor the declared contract,
   walk the dependency closure for `portable`-declared artifacts.
3. Append the `PORTABILITY_*` block to `skill-signals.sh` (same `KEY=val` echo style), and add
   the key→family row to `criteria.md`'s signals table.
4. Run the classifier over today's tree; capture the failing list — it is the Phase 4–6 worklist.

### Checklist

- [ ] `check-portability.sh` classifies skill dir \| workflow \| shared script
- [ ] `PORTABILITY_*` signals emitted by `skill-signals.sh`
- [ ] Negative, positive, subject-repo, and closure fixtures present; bats green
- [ ] `shellcheck` + `shfmt` clean on the new/changed scripts
- [ ] `/script-review` run on `check-portability.sh` and `skill-signals.sh`; findings fixed
- [ ] Failing-artifact list captured in the phase commit message as the port worklist

---

## Phase 3 — Gate integration

### Goal

Wire the rule into the review gates so it stays enforced across future mutations.

### Interfaces

- **Consumes:** `check-portability.sh`, `PORTABILITY_*` signals.
- **Produces:** `skill-review/references/rules/portability.md`; synced `RULE_FAMILIES` in
  `criteria.md`, `.claude/workflows/skill-review.js`, `.grok/workflows/skill-review.rhai`;
  bucket-2 + shared-script rules in `coding-standards` (bash) and `script-review`; the
  workflow-`args` rule in `coding-standards` (workflow/JS) and `workflow-review`; a citation of
  the rulebook in `skill-creator` (prevent layer).

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- `tests/check-rule-families-sync.bats` (existing): passes with the added `portability` family
  across all four sources.
- Running `/skill-review` against the Phase 2 det-negative fixture surfaces the `portability`
  finding as Must-fix.

### Steps

1. Add `references/rules/portability.md` (thin — thresholds + "see `resource-resolution.md`"),
   and register the `portability` key in `criteria.md`, `skill-review.js`, `skill-review.rhai`.
2. Run `check-rule-families-sync.sh`; resolve any mismatch.
3. Add the bucket-2 (`BASH_SOURCE` self-location) and shared-script classification rules to
   `coding-standards/references/bash/01-ScriptDevelopment.md` and `script-review`.
4. Add the workflow-`args` resolution rule to the workflow/JS coding-standards and
   `workflow-review`.
5. Cite `resource-resolution.md` from `skill-creator` Steps 3–4 and Additional Resources.
6. Codify the **closed Judge-exempt list** in `coding-standards` (or `write-plan-checklist.md`):
   Phase 0, Phase N-1, and Phase N are unconditionally exempt; any other phase must name the
   specific phase whose tests mechanically verify its predicates. This closes the open-ended
   self-declaration precedent introduced in Phase 1 of this plan.

### Checklist

- [ ] `portability` rule family present and thin (cites the rulebook, no restatement)
- [ ] `check-rule-families-sync.sh` green across `criteria.md` / `rules/` / `.js` / `.rhai`
- [ ] `node --check` passes on `skill-review.js` (via `.claude/scripts/js-syntax-gate.sh`)
- [ ] script + workflow gate rules added; `/script-review` and `/workflow-review` recognize them
- [ ] `skill-creator` cites the rulebook (prevent layer)
- [ ] Closed Judge-exempt list codified in `coding-standards` or `write-plan-checklist.md` (Step 6)
- [ ] `/markdown-review` clean on all changed docs
- [ ] `/context-review` run; Must-fix items resolved

---

## Phase 4 — Port skills

### Goal

Sweep the offending skills to correct resolution and declare the intended-portable set, taking
`check-portability.sh` green for skills.

### Interfaces

- **Consumes:** the classifier, signals, and rule family.
- **Produces:** ported `skill-creator`, `skill-graph`, `skill-review` (deterministic tier),
  `skill-optimize`; `portable: true` on the intended-portable set; regenerated `skill-graph`
  categories; empty `skill-optimize` corpus scaffold.

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- `check-portability.sh` over `{skill-creator, skill-graph, skill-review, skill-optimize,
  project-create, project-add, project-review, project-distribute}` exits zero.
- `/skill-review skill-review` (deterministic tier) reports no `portability` finding — the
  tooling reviews itself clean.

### Steps

1. In each skill's SKILL.md / `allowed-tools`, replace own-resource toplevel refs with
   `${CLAUDE_SKILL_DIR}/…`; in each bundled script replace own-sibling toplevel refs with
   `BASH_SOURCE` self-location.
2. Convert sibling references to `${CLAUDE_SKILL_DIR}/../<other>/…` and record the co-location
   requirement; make shared-infra calls (`detect-agent-harness`, `session-subagent-audit`)
   degrade-if-absent.
3. Add `portable: true` to the intended-portable set; leave project-bound skills undeclared.
4. Regenerate `skill-graph` categories for a user-collection; replace `skill-optimize`'s
   project corpus with an empty scaffold (data stays project-scoped).

### Checklist

- [ ] Own-resource refs use `${CLAUDE_SKILL_DIR}` (markdown) / `BASH_SOURCE` (scripts)
- [ ] Sibling deps co-located + documented; shared-infra calls degrade gracefully
- [ ] `portable: true` on the intended-portable set only; no declared/derived contradiction
- [ ] `check-portability.sh` green on the portable skill set (Judge)
- [ ] `shellcheck`/`shfmt` clean; `/script-review` on changed scripts
- [ ] `/skill-review` self-clean on `portability`; `/markdown-review` clean

---

## Phase 5 — Port workflows

### Goal

Resolve user-scope workflow loadability, then fix workflow path resolution to use passed args.

### Interfaces

- **Consumes:** the classifier (workflow mode), the workflow gate rule.
- **Produces:** the loadability finding (recorded in the design doc); rewritten
  `.claude/workflows/skill-review.js` (and any other offending workflow) using `args.skillDir` /
  `args.projectDir`; the invoking skill updated to pass `${CLAUDE_SKILL_DIR}` /
  `${CLAUDE_PROJECT_DIR}` in `args`.

### Prerequisites

Phase 4 checklist all `[x]`.

### Judge

- `check-portability.sh <workflow.js>` reports no own-resource toplevel reconstruction.
- The loadability spike produces a recorded, reproducible result (loads / does-not-load) that
  selects the D5 branch.

### Steps

1. **Spike:** empirically test whether the harness runs a user-scope workflow (via
   `~/.claude/workflows/` and via an absolute `scriptPath`). Record the result in the design doc.
2. Rewrite the workflow(s) to take `args.skillDir` / `args.projectDir`; delete in-workflow
   `git rev-parse` reconstruction of `.claude/skills|scripts` paths.
3. Update the invoking skill(s) to pass `${CLAUDE_SKILL_DIR}` / `${CLAUDE_PROJECT_DIR}` via `args`.
4. Apply the D5 contingency: if user-scope workflows do not load, document `skill-review`'s
   fan-out as project-only (deterministic tier remains the user-scope gate) and note the absolute-
   `scriptPath` fallback.

### Checklist

- [ ] Loadability spike result recorded in the design doc; D5 branch selected
- [ ] Workflow(s) resolve via `args`, not in-workflow toplevel reconstruction
- [ ] Invoking skill passes `skillDir` / `projectDir`
- [ ] `node --check` passes on every changed `.js` workflow file (via `.claude/scripts/js-syntax-gate.sh`)
- [ ] `/workflow-review` clean on changed workflows
- [ ] `check-portability.sh` closure green for skills that invoke the workflow(s)

---

## Phase 6 — Port shared scripts

### Goal

Classify the shared scripts, declare the portable few, and take the transitive closure green.

### Interfaces

- **Consumes:** the classifier (script mode), the closure check.
- **Produces:** derived-scope reports for all `.claude/scripts/*.sh`; `# portability: any`
  headers on the portable ones (e.g. `detect-agent-harness.sh`, `session-subagent-audit.sh`);
  corrected consumer resolution (`${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/…` or bundling).

### Prerequisites

Phase 5 checklist all `[x]`.

### Judge

- `check-portability.sh` over every `portable`-declared skill/workflow reports a fully portable
  closure (no project-bound shared-script dependency).
- Declaring `# portability: any` on a script that derives project-bound is a Must-fix
  contradiction (asserted by a bats fixture).

### Steps

1. Run the classifier over all `.claude/scripts/*.sh`; record derived scope for each.
2. Add `# portability: any` headers to the scripts that derive portable; leave project-bound
   scripts undeclared (derive-and-report only).
3. Fix portable consumers to reference portable shared scripts via
   `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/…` or by bundling a copy behind
   `${CLAUDE_SKILL_DIR}`.
4. Re-run the closure check across the portable set until green.

### Checklist

- [ ] Every `.claude/scripts/*.sh` has a derived-scope report
- [ ] Portable shared scripts declare `# portability: any` (verified, no contradiction)
- [ ] Portable consumers resolve shared scripts portably; closure green (Judge)
- [ ] Phase 2 bats suite re-run green (validates closure after shared-script changes)
- [ ] `shellcheck`/`shfmt` clean; `/script-review` on changed scripts

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Finalize documentation, keep CLAUDE.md a map, and record the CHANGELOG entry.

### Prerequisites

Phase 6 checklist all `[x]`.

> Judge: exempt — documentation phase.

### Steps

1. Add a concise pointer to the portability rulebook + classifier from the project `CLAUDE.md`
   (map only, no restated procedure); mirror the law into the user-scope `~/.claude/CLAUDE.md`
   note if applicable.
2. Run `/context-review`; resolve all Must-fix items (CLAUDE.md ≤ map size; descriptions
   WHEN-only, third person, ≤ 500 chars).
3. Remove any stale skill references from CLAUDE.md.
4. Add CHANGELOG entries for all phases, covering the enforcement scaffold and the three ports (one entry per phase).

### Checklist

- [ ] CLAUDE.md points to the rulebook/classifier as a map, not a manual
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] Stale skill references removed from CLAUDE.md
- [ ] `/skill-review` run on all modified skills (skill-creator, skill-graph, skill-review, skill-optimize)
- [ ] CHANGELOG entries added for all phases (one entry per phase, not one for the plan)
- [ ] CHANGELOG entries verified for all prior phases; missing entries backfilled; overall-progress tables updated
- [ ] `/markdown-review` clean on all changed docs

---

## Phase 8 — Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is computed at
land, not here.

### Prerequisites

Phase 7 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm the working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with a message naming the plan **label** (date-slug), not an invented version:

   ```text
   Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping · Phase 8 — Commit & Tag

   Introduced portability enforcement (rulebook, check-portability.sh, portability rule family,
   PORTABILITY_* signals) and ported skills, workflows, and shared scripts to correct scope
   resolution. Release kind: patch (concrete version assigned at land).
   ```

4. Do **not** run `git tag -a` for the release on the feature branch; the land path stamps the
   version on the master merge commit and fills `> **Landed:** X.Y.Z`.

### Checklist

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

- **User-scope workflow loadability (resolved in Phase 5 spike).** If the harness does not load
  `~/.claude/workflows/*.js`, `skill-review`'s judgment tier is user-scope-unavailable; the D5
  contingency (deterministic tier + absolute `scriptPath` fallback) applies. The spike result
  selects the branch and is recorded in the design doc.
- **Commit-time hard block.** Whether to wire `check-portability.sh` into a `pre-commit`
  lefthook for Must-fail-before-commit (vs. review-gate + bats enforcement only) is deferred to
  a follow-up; this plan leaves the hook out by Non-Goal.
- **Shared-script physical relocation.** This plan classifies and declares shared scripts and
  fixes consumer resolution; whether the portable ones physically move into a user-scope
  `scripts/` directory is left to the separate portable-pack rollout.
