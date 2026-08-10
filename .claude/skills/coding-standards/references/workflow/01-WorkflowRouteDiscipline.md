# Workflow Route Discipline

## Purpose

`01-WorkflowRouteDiscipline.md` is the canonical vocabulary for the project's skill / workflow
/ script tooling. It sharpens the CLAUDE.md Repeatable-process principle into named, citable
terms so every skill and every later plan phase links here rather than restating the rule.

The through-line is one principle, stated two ways:

> Route functions stay small: deterministic branching lives in code (scripts and workflow route
> helpers), judgment lives in agents.

This is the project's own Repeatable-process principle with a sharper edge. Its terms are
derived from Pearson et al., *"Graph-Based Agentic AI with LangGraph"* (arXiv:2607.19297); the
paper's concepts transfer even though its Python framework does not.

## Table of Contents

- 17.1. [Route Functions Stay Small](#171-route-functions-stay-small)
- 17.2. [Decision Signals](#172-decision-signals)
- 17.3. [Fail-Closed Termination](#173-fail-closed-termination)
- 17.4. [Retry Budget](#174-retry-budget)
- 17.5. [Orchestration vs. Domain Logic](#175-orchestration-vs-domain-logic)
- 17.6. [When Not To Use](#176-when-not-to-use)
- 17.7. [JavaScript Is Harness-Only](#177-javascript-is-harness-only)
- 17.8. [Workflow Resource Resolution (args-passed paths)](#178-workflow-resource-resolution-args-passed-paths)
- 17.9. [Related Documents](#179-related-documents)

---

## 17.1. Route Functions Stay Small

A **route function** is the deterministic branch decision that selects the next step from the
current state — the `if error and attempts remain then "retry"` at the heart of any loop or
conditional stage. Route functions must stay small: they are pure functions of state that emit
a label, and they hold no judgment. Judgment (weighing ambiguous evidence, transforming
content, scoring quality) belongs in an agent, never inside the route function.

Keeping the route function small is what makes it testable in isolation: a small pure function
of state can be exercised over fixtures without invoking any agent (see `route-verify`).

```bash
# A small pure route function: state in, label out, no judgment.
route_after_validation() {
  local error="$1" attempts="$2"
  if [ -z "$error" ]; then echo "execute"; return; fi
  if [ "$attempts" -lt 3 ]; then echo "retry"; return; fi
  echo "fail"
}
```

```javascript
// Workflow route helper — orchestration only, same shape.
function routeAfterValidation({ error, attempts }) {
  if (!error) return "execute";
  return attempts < 3 ? "retry" : "fail";
}
```

## 17.2. Decision Signals

**Decision signals** are the advisory markers that a skill's step-flow has grown deterministic
enough to justify promotion (to a workflow) or extraction (to a script). Five signals apply:

1. **Durable state across steps** — the skill carries values from one step into a later one.
2. **Explicit-branch dependence** — a later step runs or is skipped based on an earlier result.
3. **Repair-route-on-failure** — a failed step routes to a retry or repair step rather than
   halting.
4. **Human-review gate** — the flow pauses for a human verdict at a fixed point.
5. **Audit-trail need** — the flow must record what happened for later resume or inspection.

Signals are **advisory, never blocking** (mirroring `skill-signals.sh`): a detector prints the
matched signals plus a recommendation (`promote` / `extract` / `keep`) and exits 0. A
signal-rich skill leans toward promote/extract; a signal-poor skill leans toward keep.

## 17.3. Fail-Closed Termination

A bounded verification or retry loop must terminate in an explicit **blocked / unverified**
verdict when its budget is exhausted — never a soft pass and never a fabricated success. The
terminal branch is the safe one: absent positive proof, the outcome is failure, not silence.

```bash
# Fail-closed: exhausting the budget yields "blocked", not a silent success.
if [ "$attempts" -ge "$RETRY_BUDGET" ]; then
  echo "blocked: retry budget exhausted"
  exit 1
fi
```

## 17.4. Retry Budget

A **retry budget** is the explicit, named bound on how many times a loop may repair-and-retry
before it fails closed. Every repair-route-on-failure loop carries a budget; the bound is
declared, not implicit, so a reader can see the maximum work a loop can do. An unbounded retry
loop is a defect — it can neither be reasoned about nor tested for termination.

## 17.5. Orchestration vs. Domain Logic

A workflow script expresses **orchestration** — phases, fan-out, route helpers, and schemas.
**Domain logic** — heuristics, scoring, content transforms, any judgment — is delegated to
`agent()` calls or to extracted scripts, never embedded inline in the workflow body. This is
the paper's `graph.py` / `logic.py` separation: the graph file routes; the logic file (or the
agent) decides. Mixing the two makes the routing untestable and the judgment unauditable.

Before — judgment embedded inline in the workflow body. The scoring heuristic is domain logic;
buried in the route, it cannot be tested or audited apart from the orchestration:

```javascript
// BEFORE — the workflow itself scores the finding (embedded judgment).
function routeAfterReview({ finding }) {
  const score =
    finding.text.length > 400 || /\b(security|crash|data loss)\b/.test(finding.text)
      ? "high"
      : "low";
  return score === "high" ? "escalate" : "record";
}
```

After — the judgment moves to an agent (or an extracted script), and the route helper reads a
plain state field. The route is now a small pure function testable over fixtures:

```javascript
// AFTER — an agent decided `finding.severity`; the route only branches on it.
function routeAfterReview({ finding }) {
  return finding.severity === "high" ? "escalate" : "record";
}
```

## 17.6. When Not To Use

Every promotion or extraction must name the simpler alternative it beats and the case where the
simpler form is better. Promotion and extraction add surface area; they are justified only when
the decision signals are present.

- **Do not promote to a workflow** when a skill runs a single agent or a plain serial chain with
  no per-item concurrency — a skill (or an inline call) is simpler and correct. Promote only
  when work genuinely fans out.
- **Do not extract to a script** when the step needs judgment, or runs once, or has no repeated
  deterministic core — prose in the skill is simpler. Extract only when a step must execute
  identically on every invocation.

## 17.7. JavaScript Is Harness-Only

**Hard rule.** JavaScript is used in this project for **exactly one** purpose: Workflow-tool
harness code under `.claude/workflows/*.js`. These `.js` files are the Workflow tool's own
orchestration surface (route helpers, fan-out, schemas) — not mechanism scripts — and are the
sole sanctioned use of the language.

Any other JavaScript use — a `.js` file anywhere outside `.claude/workflows/`, a `node` one-off
standing in for a mechanism script, an ad-hoc `.js` in a skill's `scripts/` directory — is
**prohibited**. Mechanism scripting is bash-5 only (`#!/opt/homebrew/bin/bash`; see
[`../bash/01-ScriptDevelopment.md`](../bash/01-ScriptDevelopment.md) § Bash-Only
Mechanism-Scripting Mandate). If a task appears to call for a non-harness `.js`, **HALT** and
request a `governance/` exception rather than writing it.

This prose facet is enforced deterministically. A single guard,
`.claude/scripts/check-scripting-language-policy.sh`, is wired into the `git-commit` non-Swift
gate (Step 6b) and the `PreToolUse` hook `.claude/hooks/block-scripting-language-policy.sh`, so
a non-harness `.js` write (or a `python`/`perl` invocation) is blocked at authoring time and
again at commit. This section is the human-readable rule the guard mechanizes; a genuinely
required exception goes through the `governance/` path.

## 17.8. Workflow Resource Resolution (args-passed paths)

**Hard rule — see canonical rulebook:** `skill-creator/references/resource-resolution.md`
(Workflow `args` Variant section). This section names the rule; all bucket definitions live
in the rulebook.

A `.claude/workflows/*.js` file that needs its own skill directory or the subject project
directory must receive those paths through `args` — it must **not** reconstruct them
internally via `git rev-parse`:

**Correct — paths received through args:**

```javascript
// Invoking skill (SKILL.md body):
// Run the workflow at ${CLAUDE_SKILL_DIR}/../../workflows/my-workflow.js
// with args: { "skillDir": "${CLAUDE_SKILL_DIR}", "projectDir": "${CLAUDE_PROJECT_DIR}" }

// Workflow (.js body):
const skillDir   = args.skillDir;      // own skill directory
const projectDir = args.projectDir;    // subject project root
const scriptPath = `${skillDir}/scripts/helper.sh`;
```

**Prohibited pattern:**

```javascript
const { execSync } = require('child_process');
const repo = execSync('git rev-parse --show-toplevel').toString().trim();
const scriptPath = `${repo}/.claude/skills/<name>/scripts/helper.sh`;
```

The anti-pattern resolves to the *consuming* project's root, silently misfiring at user
scope. The `check-portability.sh` classifier (Phase 2 of Plan
`2026-08-10-portability-enforcement-and-skill-workflow-script-scoping`) detects this pattern
and `workflow-review` flags it.

---

## 17.9. Related Documents

- `references/context/01-ContextEngineering.md` — the sibling rightsizing/discipline reference: where
  `17` governs *where* deterministic branching lives (route functions vs. agents), `18` governs
  *how much* standing instruction a newer model needs. Both sharpen the same Repeatable-process
  principle from external sources.
- `references/context/02-VerificationLoops.md` — where a verification loop *fires* (standalone / embedded
  / chained / PR-wide). Its escalation signal reuses `17`'s deterministic-vs-judgment split when
  routing a recurring check to a script (`/script-extract`) or a verification skill.
- `references/bash/01-ScriptDevelopment.md` — script organization, function precedence, and the
  bash-only mechanism-scripting mandate.
- `skill-creator/references/resource-resolution.md` — the five resolution buckets and the
  workflow-`args` variant (§17.8 above is a summary; the rulebook is the authoritative source).
- `CLAUDE.md` → Repeatable-process principle — the one-line rule `17-WorkflowRouteDiscipline.md`
  expands.
