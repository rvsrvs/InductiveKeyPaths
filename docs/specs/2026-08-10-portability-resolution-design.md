# Portability Resolution Design

**Date:** 2026-08-10
**Status:** Approved — implements Phase 1 of `2026-08-10-portability-enforcement-and-skill-workflow-script-scoping`
**Canonical rulebook:** `.claude/skills/skill-creator/references/resource-resolution.md`

---

## Background

`.claude/` skills, workflows, and shared scripts locate their own bundled resources using
`$(git rev-parse --show-toplevel)/.claude/skills/<name>/…`. That expression resolves to the
_consuming project's_ toplevel at runtime — correct in the home repository, silently wrong
everywhere else. The Phase 0 baseline grep recorded the authoritative count of these
anti-pattern lines in the Phase 0 commit message.

This design document captures the five architectural decisions (D1–D5) that govern the
enforcement scaffold and the subsequent port. Rationale is recorded here so later phases do
not re-litigate closed decisions. The canonical implementation rules live in the rulebook
(see above); this document explains _why_ those rules were chosen over the alternatives.

---

## D1 — Enforcement Authored Before the Port

**Decision:** Write the rulebook, classifier, and gate rules in Phases 1–3 before porting any
artifact in Phases 4–6.

**Options considered:**

1. Port-first: fix the obvious offenders now; enforce retroactively.
2. Enforcement-first: define what "correct" means, then port to it.

**Outcome:** Enforcement-first.

**Rationale:** The port must satisfy a spec, not vibes. The classifier's failing output on
today's tree _is_ the Phase 4–6 worklist — every artifact that makes it fail needs porting.
Enforcement-first also provides a concrete signal of completeness: a phase is done when
`check-portability.sh` is green, not when someone eyeballs a diff. The most important
consequence: `skill-creator` and `skill-review` are themselves among the offenders, so porting
them is the rule's first end-to-end test. If `skill-review` cannot review itself clean against
the `portability` rule, the rule is not real.

---

## D2 — Scope is Derived; Declaration is Optional and Verified

**Decision:** The classifier derives an effective scope (`portable` or `project-bound`) for
every artifact. An optional `portable: true` (skills) or `# portability: any` (shared scripts)
declaration is treated as a checked assertion, not a label.

**Options considered:**

1. Mandatory `scope:` field on every skill (60+): any phase that adds a call drifts silently.
2. No field at all: derive-and-report, never enforce a contract.
3. Optional verified opt-in: derive for all; enforce the declared subset only.

**Outcome:** Option 3.

**Rationale:** A mandatory field on 60 skills rots the moment someone adds a `git-bug` call
without updating the field. Option 2 gives a report but no gate. Option 3 gives derive-and-report
for the entire corpus (useful for discovery) while enforcing a hard contract only for the
_intended_-portable set — the skills someone explicitly chose to declare portable. The declaration
has no value except that the gate catches contradictions immediately.

The axis is binary (`portable` / `project-bound`). "User-only" (installable in `~/.claude/` but
not in arbitrary repos) is a near-empty category and is not modeled; every artifact is either
portable across any install or project-bound.

---

## D3 — One Classifier Over All Three Artifact Kinds

**Decision:** One `check-portability.sh` classifies skill directories, workflow `.js` files,
and shared `.sh` scripts. It also enforces the transitive-closure edge.

**Options considered:**

1. Per-kind checkers: `check-skill-portability.sh`, `check-workflow-portability.sh`, etc.
2. One shared classifier that detects artifact kind from the path.

**Outcome:** Option 2.

**Rationale:** A skill's portability depends transitively on its bundled scripts and on any
shared scripts it calls. Splitting the checker by kind would require a separate orchestration
layer to compose the results. A single classifier that understands all three artifact kinds
can enforce the dependency _edge_ directly: a `portable`-declared skill that calls a
`project-bound` shared script is flagged in one pass. The interface is:

```text
check-portability.sh <skill-dir | workflow.js | shared-script.sh>
→  SCOPE=portable|project
   ARTIFACT=<path>
   KIND=<skill|workflow|shared-script>
   FINDINGS=<keys>
```

---

## D4 — Per-Artifact Own-Resource Mechanism

**Decision:** Each artifact kind uses the mechanism that resolves at runtime for _that_ kind.

**Options considered:**

1. Uniform env var (`${CLAUDE_SKILL_DIR}`) for all artifact kinds.
2. Per-artifact mechanism: harness substitution for skill markdown; `BASH_SOURCE` for scripts;
   `args`-passed dir for workflows.

**Outcome:** Option 2.

**Rationale:** `${CLAUDE_SKILL_DIR}` is a substitution applied by the harness to skill
markdown text. It is _not_ an environment variable exported into the shell when a `.sh` script
runs. Using it in a `.sh` file is a silent no-op (the variable is empty). Each artifact kind
therefore needs the mechanism that actually resolves at its runtime:

| Artifact kind | Own-resource mechanism | Why |
|---|---|---|
| Skill SKILL.md / `allowed-tools` | `${CLAUDE_SKILL_DIR}/…` | Harness substitutes before model sees text |
| Bundled script (`.sh`) | `BASH_SOURCE` self-location | Always resolves to the script's own path |
| Workflow (`.js`) | `args.skillDir` / `args.projectDir` | Workflow JS has no harness-side substitution; invoking skill passes both via `args` |
| Subject repo (Bucket 5) | `${CLAUDE_PROJECT_DIR}` / `git rev-parse` | Correct for project-bound artifacts acting on the user's repo |

The classifier checks each artifact with the rule appropriate to its kind, never flagging the
correct per-kind mechanism as an anti-pattern.

---

## D5 — Workflow Judgment Tier Gated on a Loadability Spike

**Decision:** Before rewriting `skill-review.js` to use `args.skillDir`, empirically test
whether the harness loads a user-scope workflow (via `~/.claude/workflows/` and via an
absolute `scriptPath`). Record the result; select the implementation branch from it.

**Options considered:**

1. Assume user-scope workflows load; rewrite immediately.
2. Spike first; let the result determine the branch.

**Outcome:** Option 2.

**Rationale:** Whether the Claude Code harness loads a workflow from `~/.claude/workflows/`
(as opposed to the project's `.claude/workflows/`) is unverified as of the Phase 1 authoring
date. Rewriting `skill-review.js` under an incorrect assumption could break `skill-review`'s
judgment tier for all users. The spike is cheap; the rewrite is expensive; test first.

**Contingency (if workflows do not load at user scope):**

- `skill-review`'s deterministic tier (`skill-signals.sh` + `vale-signals.sh` +
  `decision-signals.sh` + `refresh-graph.sh`) ports cleanly and provides a working user-scope
  `/skill-review` gate via `${CLAUDE_SKILL_DIR}` references in the skill markdown.
- The judgment fan-out tier (`skill-review.js`) is documented as project-only until a loading
  mechanism is confirmed.
- The absolute-`scriptPath` invocation pattern is recorded as the fallback for user-scope
  workflow loading.

The spike is Phase 5's first step; its result is recorded in this design doc under the
"D5 Spike Result" section below (to be filled in by Phase 5).

### D5 Spike Result

**Date:** Phase 5 of `2026-08-10-portability-enforcement-and-skill-workflow-script-scoping`

**Test 1 — `~/.claude/workflows/` directory discovery:**

The directory `~/.claude/workflows/` does not exist on the test machine and there is no evidence
from the Claude Code harness, SDK documentation, or installed plugin structures (which use
`commands/` and `agents/`, not `workflows/`) that this path is a workflow discovery root. The
harness discovers workflows exclusively from the project's `.claude/workflows/` directory.

**Result: Does not load.** User-scope workflow installation via `~/.claude/workflows/` is not a
supported discovery mechanism.

**Test 2 — Absolute `scriptPath` in workflow `args`:**

The `resource-resolution.md` rulebook documents Option B (`absolute scriptPath in workflow args`)
as a fallback for portable callers of shared scripts. However, no harness API exposes a mechanism
to invoke a workflow by absolute path from a skill's `Workflow` tool call — the tool takes a
workflow _name_ (resolved from the project's `.claude/workflows/`), not an absolute path.

**Result: Unverified / inapplicable.** The absolute-`scriptPath` pattern applies to shared
_scripts_ called from within a workflow (e.g. `bash "${args.skillDir}/scripts/helper.sh"`), not
to loading a workflow file itself.

**D5 Branch Selected: Deterministic-tier-only at user scope.**

- `skill-review`'s **deterministic tier** (`skill-signals.sh` + `vale-signals.sh` +
  `decision-signals.sh` + `refresh-graph.sh`) runs at user scope via `${CLAUDE_SKILL_DIR}`
  references in the skill markdown and provides a working gate.
- The **judgment fan-out tier** (`skill-review.js`) is inherently project-scoped: it requires
  the workflow to be installed in the project's `.claude/workflows/` directory. This is noted in
  the skill's invocation table as "requires `.claude/workflows/skill-review.js`".
- `skill-review.js` is still rewritten to use `args.skillDir` / `args.projectDir` rather than
  in-workflow toplevel reconstruction. This eliminates the `OWN_RESOURCE_TOPLEVEL_REF` finding
  from `check-portability.sh` and satisfies the workflow-review portability gate.
- The project-only scope of `skill-review.js` is documented in the skill's SKILL.md invocation
  table (no change to behavior — it has always been project-scoped; the rewrite makes it
  correct within that scope).

---

## Portability Closure Definition

An artifact is portable if and only if:

1. It resolves its own resources using only Bucket 1 (skill markdown), Bucket 2 (bundled
   script), Bucket 3 (sibling skill at relative path), or Bucket 4 (shared infra via
   `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`). It never uses `$(git rev-parse --show-toplevel)`
   to locate its own resources.
2. Every artifact it transitively invokes also satisfies condition 1.
3. No bundled `.sh` file contains `${CLAUDE_SKILL_DIR}` (that variable is not in the script's
   env; its presence in a `.sh` is always a silent no-op bug).

Portability is a property of the dependency graph, not of an artifact in isolation. This
closure rule is the single most important invariant enforced by `check-portability.sh`.

**Implementation note for Phase 2:** The classifier walks the transitive closure only for
`portable`-declared artifacts. For un-declared (project-bound by omission) artifacts, it
derives and reports scope but does not walk dependencies — the closure check would find no
violations because no contract asserts they should be portable.

---

## Regression Contract

These invariants must remain true after all phases complete:

- Every existing skill keeps its invocation command and current behavior; only path resolution
  changes. No skill is renamed, removed, or re-scoped.
- Project-bound skills (`git-commit`, `gh-*`, `issue-*`, `wiki-*`, `phase-*`, `plan-*`) keep
  resolving the repo they act on via `${CLAUDE_PROJECT_DIR}` or `git rev-parse` — the Bucket 5
  rule is never flagged by the classifier.
- `skill-review` verdict semantics are unchanged except for the one added `portability` rule
  family; existing families and their thresholds are untouched.
- `check-rule-families-sync.sh` passes after any rule-family change.
- The `project-*` skills continue to pass their harness and the new portability gate.

---

## File References

| File | Role |
|---|---|
| `.claude/skills/skill-creator/references/resource-resolution.md` | Canonical rulebook (this design doc summarizes; the rulebook is the implementation source) |
| `.claude/skills/skill-review/scripts/check-portability.sh` | Classifier (Phase 2) |
| `.claude/skills/skill-review/scripts/skill-signals.sh` | `PORTABILITY_*` signal keys (Phase 2) |
| `.claude/skills/skill-review/references/rules/portability.md` | Rule family definition (Phase 3) |
| `.claude/skills/skill-review/references/criteria.md` | Signal → rule family mapping (Phase 3) |
| `.claude/workflows/skill-review.js` | Judgment-tier workflow; `args`-based resolution (Phase 5) |
