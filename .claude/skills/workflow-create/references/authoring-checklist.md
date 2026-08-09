# Pre-ship Checklist

Pre-ship checklist for a `.claude/workflows/*.js` script. For the rule rationale and code
examples behind each item, see `references/authoring-rules.md`.

- [ ] `meta` is the first statement and a pure literal with `name` + `description`.
- [ ] File base name equals `meta.name`, located in `.claude/workflows/`.
- [ ] Every `phase()` title has a matching `meta.phases` entry.
- [ ] `pipeline()` used unless a barrier is justified (see authoring-rules: "Control flow").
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
