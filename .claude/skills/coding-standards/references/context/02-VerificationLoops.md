# Verification Loops

## Purpose

`19-VerificationLoops.md` is the canonical vocabulary for **where a verification loop lives** in
this project's tooling. A verification loop is a check the project keeps running by hand —
encoded so Claude closes its own feedback loop instead of a human re-running it every time. This
reference names the four deployment patterns (Standalone / Embedded / Chained / PR-wide), the
escalation signal that says a manual check has earned a permanent home, and the reliability
condition an embedded check must satisfy to fire.

It sharpens the CLAUDE.md Repeatable-process principle in the placement dimension: where
`17-WorkflowRouteDiscipline.md` governs *where deterministic branching lives* and
`18-ContextEngineering.md` governs *how much standing instruction a newer model needs*, `19`
governs *where a check should fire*. Every skill and later plan phase links here rather than
restating the patterns.

The through-line is one claim:

> Encode the checks you keep running by hand so Claude closes its own feedback loops — and place
> each loop deliberately, standalone / embedded / chained / PR-wide, rather than by default.

The terms are derived from Anthropic's *"Building verification loops in Claude Code with skills"*
(claude.com/blog); the transferable claims are ingested as a wiki provenance note (Plan 3.5
Phase 0) and filed as a git-bug, mirroring `17`'s and `18`'s external-source handling. The
recommendations transfer; the project's existing route-discipline and context-engineering
invariants (refs 17 and 18) bound them, and no existing behavior changes.

## Table of Contents

- 19.1. [Deployment Patterns](#191-deployment-patterns)
- 19.2. [Escalation Signal](#192-escalation-signal)
- 19.3. [PR-Wide Decision Framework](#193-pr-wide-decision-framework)
- 19.4. [Verification-Trigger Reliability](#194-verification-trigger-reliability)
- 19.5. [Related Documents](#195-related-documents)

---

## 19.1. Deployment Patterns

A verification loop has a **deployment pattern** — the place in the tooling where the check
fires. Choosing it is a deliberate decision, not a default. The four patterns, each anchored to
exactly one concrete existing project example so no pattern is prose-only:

| Pattern | When it fits | Project example |
|---|---|---|
| Standalone | A cross-cutting, optional check invoked deliberately when needed, not on every change | `law-verify` |
| Embedded | A single workflow's standard check that must always run as part of that workflow | `git-commit`'s lint gate |
| Chained | One skill hands off to the next at completion, forming a fixed verification sequence | `phase-implement` → `code-review` → `git-commit` → `phase-review` |
| PR-wide | Team-wide enforcement that runs on every pull request | `gh-pr-review` (CI + `/verify`) |

**Standalone** — `law-verify` proves the optic laws against the current implementation. It is not
wired into every change because most changes do not touch optic algebra; it is invoked
deliberately when they do. Standalone fits a check that is valuable but not universally relevant.

**Embedded** — `git-commit`'s lint gate runs the markdown/shell linters as a fixed step inside
the commit flow. It must always run when a commit is prepared, so it lives *inside* the one
workflow that owns commits rather than as a separate skill a human remembers to call.

**Chained** — the phase gate hands off skill-to-skill: `phase-implement` runs the build, then
`code-review`, then `git-commit`, then records the phase via `phase-review`. Each link's
completion triggers the next, so the whole verification sequence runs without a human re-issuing
each step. Chained fits a multi-stage check where each stage's output is the next stage's input.

**PR-wide** — `gh-pr-review` gates every pull request on CI status plus `/verify --effort low`
before a merge is allowed. PR-wide fits a check that must hold for *every* change reaching the
default branch, enforced team-wide at the merge boundary.

Pick the narrowest pattern that fits: an optional check is standalone, a workflow's always-run
check is embedded, a fixed multi-stage sequence is chained, and only a genuinely universal
invariant earns the PR-wide boundary (§19.3).

## 19.2. Escalation Signal

The **escalation signal** is the observation that a check *run after every change* has earned a
permanent home. When a reviewer keeps running the same manual check by hand across changes, that
recurrence is the signal to stop re-running it and encode it — embed it in the owning workflow,
chain it into an existing sequence, or (if the check is a deterministic mechanical rule) extract
it to a script via `/script-extract`.

This is the same recurrence signal the `learning-capture` escalation ladder already carries. Its
verification-loop rung (Plan 3.5 Phase 3) routes a recurring, enforceable check by judgment:

- **deterministic** (a mechanical rule a script can enforce) → `/script-extract` (the
  deterministic destination already exists);
- **judgment** (needs an agent to assess ambiguous evidence) → a verification skill placed via
  the deployment-pattern taxonomy in §19.1 (standalone / embedded / chained).

Routing a recurrence to deterministic-vs-judgment is itself judgment and stays prose guidance
(the routing decision does not qualify for a script under the Repeatable-process principle); only
the deterministic *destination* is a script. See `CLAUDE.md` → Repeatable-process principle and
`learning-capture` → Escalate-on-recurrence.

## 19.3. PR-Wide Decision Framework

Escalating a check from standalone to a PR-wide gate is a **document-and-decide** step, not an
automatic one. The paper cautions against adding PR-wide gates before the earlier chain is solid,
and this project has no `.github/workflows/` CI infrastructure — `gh-pr-review` is the PR gate,
and it already invokes `/verify --effort low`. Escalate a check to PR-wide only when it is a
genuine always-invariant that must hold for every change reaching `master`, the earlier
(chained/embedded) placement has proven insufficient to catch regressions, and the check can run
in the PR context available.

Applying the framework to this project's two candidate always-invariant checks —
`law-verify` and `vision-consistency-review` — the recorded verdict is:

> **Keep `law-verify` and `vision-consistency-review` at their current standalone/chained
> placement** (invoked within `phase-implement`'s verification, not as a blocking PR-wide gate).
> Record the escalation *trigger*: if a law or vision-consistency regression ever lands past a
> phase gate undetected, escalate that specific check to a PR-wide gate at that time.

This records the escalation trigger without wiring a gate now. **`gh-pr-review` is unchanged by
this plan** — no gate is added, no CI pipeline is introduced, and `/verify --effort low` remains
its verification step. The framework is what changes: the decision is now deliberate and its
verdict is auditable here, rather than left implicit.

## 19.4. Verification-Trigger Reliability

The paper's headline anti-pattern is an **embedded verification step that never fires** because
the skill's control flow never reaches it, or its description/body never surfaces it so it is
never pulled in. An embedded check that is present in the prose but unreachable is worse than no
check — it reads as coverage the workflow does not have.

For any skill that *contains* an embedded verification step (§19.1, Embedded), two conditions
must hold:

1. **Reachability** — the skill's step-flow reaches the check on the normal path, not only on a
   branch that rarely or never runs.
2. **Surfacing** — the skill's `description:` and body make the check visible so it is invoked
   when the skill runs.

`skill-review` carries this as an advisory should-fix finding (Plan 3.5 Phase 5), scoped only to
skills that contain an embedded step — a skill with no embedded check is out of its scope. It is
reported in the verdict alongside the other advisory signals (graphy-ness → `workflow-promote`,
scriptability → `script-extract`, interface-over-examples), never a new blocking gate.

## 19.5. Related Documents

- `references/workflow/01-WorkflowRouteDiscipline.md` — where deterministic branching lives (route
  functions vs. agents). `19`'s escalation signal reuses `17`'s deterministic-vs-judgment split
  when routing a recurring check to `/script-extract` (deterministic) or a verification skill
  (judgment).
- `references/context/01-ContextEngineering.md` — how much standing instruction a newer model needs.
  `19`'s verification-trigger finding mirrors `18`'s advisory-signal shape (reported, never
  blocking), and the escalation ladder it extends is the same one `18`'s rightsizing bounds.
- `CLAUDE.md` → Repeatable-process principle — the one-line pointer this reference expands.
- `learning-capture` → Escalate-on-recurrence — the ladder whose verification-loop rung (§19.2)
  routes a recurring check to a script or a verification skill.
- `gh-pr-review` — the PR-wide example (§19.1); its behavior is unchanged by this plan (§19.3).
