# Workflow Authoring Checklist

The pre-ship checklist for a `.claude/workflows/*.js` script and the mistakes
`/workflow-review` flags. The full API semantics live in the `Workflow` tool's own
description; this is the project's conformance list, not a re-explanation.

---

## meta purity

`meta` must be the first statement and a pure object literal — no variables, function
calls, spreads, or template interpolation. Required: `name`, `description`. Optional:
`whenToUse`, `phases`, `model`. Every `phase()` title in the body should have a matching
`meta.phases` entry; use identical strings.

## Control flow — pipeline by default

Reach for `pipeline(items, stageA, stageB, …)` first: items flow through stages with no
barrier between them. Use `parallel(thunks)` only when a stage genuinely needs every
prior result at once:

- Dedup or merge across the full result set before expensive downstream work.
- Early-exit on a total count (`0 findings → skip verification`).
- A stage prompt that compares against "the other results".

Not justified by "I need to flatten/map/filter first" (do that inside a stage) or "the
stages feel separate". A middle transform with no cross-item dependency is a pipeline,
not a barrier.

## Schemas

Any agent whose result is consumed as data must pass a JSON Schema via `{schema}`.
Validation happens at the tool layer, so the agent retries on mismatch — no parsing in
the script. Without a schema, `agent()` returns raw text.

## Null handling

`agent()` returns `null` if the user skips it or it dies after retries. `parallel()` and
`pipeline()` resolve a failed item to `null` rather than rejecting. Always `.filter(Boolean)`
before consuming aggregated results.

## Forbidden APIs

`Date.now()`, `Math.random()`, and argless `new Date()` throw — they would break resume.
Pass timestamps through `args`; vary per-agent randomness by index. No filesystem or Node
APIs. Scripts are plain JS — no TypeScript annotations, interfaces, or generics.

## Budget guards on unbounded loops

A `while` loop with no fixed bound must gate on `budget.total && budget.remaining() > N`.
Without the `budget.total` guard, `remaining()` is `Infinity` when no target is set and
the loop runs to the 1000-agent backstop.

### Fail-closed loop termination

A budget guard alone is not enough: a `while` / loop-until stage must also carry an explicit
**fail-closed terminal branch** (`coding-standards` →
`references/workflow/01-WorkflowRouteDiscipline.md` §17.3–17.4). When the retry budget is exhausted, the
loop terminates in an explicit blocked/unverified outcome — a `log()`-ged terminal state and a
route to the failure branch — never a soft success and never a silent fall-through that reads as
"done". This aligns with the `Workflow` tool's loop-until-dry / budget patterns: the budget
bounds the work, and the fail-closed branch names what happens when the bound is hit.

```javascript
// Budgeted + fail-closed: exhausting the budget routes to a named failure, not a soft pass.
while (budget.total && budget.remaining() > 0) {
  const r = await verify(state);
  if (r.ok) return "verified";
}
log("blocked: retry budget exhausted");
return "unverified"; // explicit terminal state, never a fabricated success
```

## Worktree isolation cost

`isolation: 'worktree'` is expensive (~200–500ms + disk per agent). Use it only when
agents mutate files in parallel and would otherwise collide. Read-only fan-out never
needs it.

## No silent caps

If the workflow bounds coverage (top-N, sampling, no-retry), `log()` what was dropped.
A silent cap reads as "covered everything" when it did not.

## Progressive reporting — log as agents complete

Every `parallel()` or `pipeline()` fan-out that runs more than one agent must emit a
`log()` as each item completes, not only after the whole barrier resolves. The pattern is a
`.then()` handler chained directly on the `agent()` call inside the thunk:

```javascript
parallel(items.map(item => () =>
  agent(prompt, { schema: SCHEMA, label: `check:${item}` })
    .then(r => {
      if (!r) { log(`check:${item} — no result`); return r }
      // emit a one-line summary: what finished and what it found
      log(`check:${item} — ${r.findings.length} finding(s)`)
      return r
    })
))
```

Similarly, any explicit failure path (null agent result, STOP, early return) must call
`log()` before it returns so the caller sees *why* it stopped:

```javascript
if (!result) {
  log(`Phase ${id}: agent returned no result — stopping`)
  return { status: 'AGENT_ERROR', phase: id }
}
```

A workflow that goes silent for a long stretch — all agents running but nothing reaching the
user until the barrier lifts — violates this rule. Every agent result is a reporting event.

## Orchestration only — no embedded domain logic

A workflow `.js` contains **orchestration only**: phases, fan-out, route helpers, and
schemas. **Domain logic** — heuristics, scoring, content transforms, any judgment — belongs
in an `agent()` call or an extracted script, never inline in the workflow body. This is the
`graph.py` / `logic.py` separation (`coding-standards` →
`references/workflow/01-WorkflowRouteDiscipline.md` §17.5): the workflow routes, the agent (or script)
decides. Embedding judgment inline makes the routing untestable and the judgment unauditable.

---

## Pre-ship checklist

- [ ] `meta` is the first statement and a pure literal with `name` + `description`.
- [ ] File base name equals `meta.name`, located in `.claude/workflows/`.
- [ ] Every `phase()` title has a matching `meta.phases` entry.
- [ ] `pipeline()` used unless a barrier is justified above.
- [ ] Every data-returning `agent()` has a `{schema}`.
- [ ] Aggregated results are `.filter(Boolean)`-guarded.
- [ ] No `Date.now`/`Math.random`/argless `new Date`; no fs/Node APIs; no TS syntax.
- [ ] Unbounded `while` loops gate on `budget.total && budget.remaining()`.
- [ ] Every budgeted loop has an explicit fail-closed terminal branch (a `log()`-ged blocked/unverified state), not a silent fall-through.
- [ ] `isolation: 'worktree'` only where parallel file mutation occurs.
- [ ] Any coverage cap is `log()`-ged.
- [ ] Every `parallel()`/`pipeline()` fan-out emits a `log()` per item via `.then()` as each agent completes (not only after the barrier).
- [ ] Every failure path (null agent, STOP, early return) calls `log()` before returning so the caller sees why it stopped.
- [ ] Body is orchestration only; domain logic (heuristics, scoring, transforms) is delegated to an `agent()` or extracted script, not inline.
