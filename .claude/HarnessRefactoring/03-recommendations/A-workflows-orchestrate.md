# A — Workflows orchestrate, scripts decide, dialects are generated

*Plan §4.1.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F2 — divergent hand-ports](../02-findings/02-divergent-hand-ports.md)

**Move 1 — evict deterministic logic from the workflow layer.**
Host languages differ enormously in *computation* (JS has regex, Rhai has none) but barely at all in
*orchestration*. So put nothing in the workflow layer but orchestration. Every field parse, regex and
rule moves to a **bash 5 script emitting JSON**.

> This is the `script-extract` skill's existing rule ("prose containing a deterministic step-flow
> should move into a script") applied one layer up.

**Move 2 — one workflow spec, per-host emitters.** See
[§7.5 worked example](../06-reference-schemas.md#75-worked-example--a-workflow-spec).

**Move 3 — QuillCode as reference implementation.** Since the QuillCode workflow surface is
greenfield and authorable, it runs specs natively and *defines* correct behaviour. This inverts the
capability problem: author to the **ceiling**, let weaker hosts degrade explicitly.

| Host | Role | Relationship to spec |
|---|---|---|
| QuillCode | reference implementation | Runs specs directly; full primitive set |
| Claude Code | emitted target | Rich host; most specs emit with no degradation |
| Grok Build | emitted target | `pipeline` → sequential, recorded in generated header |

**Bonus capability:** a runtime you control means specs become executable outside any agent harness.
Current workflow tests are source-contract only ("Not live agents"). `cc-harness doctor` could actually
*run* a workflow against stub agents — the first real test surface the workflow layer would have.

## The primitive set

*AST census of all 13 workflows — `.claude/scripts/workflow-census.mjs`.*

Counts are `CallExpression` nodes with an `Identifier` callee, with locally-declared functions
separated out. A grep-derived census will not do — it undercounts, and it invents primitives that do
not exist ([C1](../audit/03-corrected-facts.md#c1--complete-is-not-a-primitive-the-census-was-grep-derived)).

| Primitive | Calls | Files | Notes |
|---|---|---|---|
| `log` | **114** | 12/13 | Most-used call in the corpus |
| `agent` | 69 | 13/13 | Schema must be **optional** (`impl`/`scout`/`triage` return free text) |
| `phase` | 41 | 13/13 | Recurs *inside* loops — labels, not a static sequence |
| `parallel` | 8 | 6/13 | Barrier |
| `pipeline` | 4 | 3/13 | No barrier |
| `branch` | 104 `if` + 96 ternary | 13/13 | Includes top-level mode dispatch (`issue-triage` is 2 workflows in 1 file) |
| `foreach` | 2 `for` + 16 `for…of` | — | Only 3 are order-load-bearing (store lock, commit ordering) |
| `return` | 13 top-level, 115 total | 13/13 | **The terminal form.** Exactly one top-level return per workflow |
| `script` | 0 | — | New; where the 154 evicted decision sites land |
| `fragment` | 9 helpers, **18 call sites** | 4/13 | See below |

**`complete` does not exist.** The previous table listed it as used by all 13; `complete(` occurs
**zero** times in the corpus. Workflows terminate with a single top-level `return {…}`. The spec
must model `return`, and the "terminal-from-loop" modifier is really *early return from a loop*.

**`fragment` is stronger than one caller, not weaker.** Nine locally-declared helpers are called 18
times across 4 files: `stopWithTriage`×5, `keyOf`×3, `sqEscape`×3, `parseBugTsv`×2, plus
`normalizeId`, `cmpId`, `extractPriority`, `hasPriorityLabel`, `buildGroupTable`. Note the split:
`stopWithTriage` is genuine orchestration (it builds a return *and* fires a triage workflow) and
wants `fragment`; the other eight are data transforms that **disappear into scripts** under Move 1.
(Note for the emitter: after extraction a workflow fired from another workflow is addressed by its
qualified name — `plan-lifecycle:issue-triage` — so the spec names the *owning pack* and the printer
qualifies it; see [§8](../08-native-mechanisms.md).)
So the open question in [§5.2](../04-decisions.md#52-open) resolves as: keep `fragment`, but expect
exactly one survivor.

One **step modifier**, not a primitive:

- `on_null` — declared fallback when an agent returns nothing (19 `??` guard sites)

Of 18 loops corpus-wide, only 3 need `foreach`; the other 15 are data transforms that also
disappear into scripts.

---

**Leads to:** [Rec H — bound the expression language](H-spec-format-and-grammar.md) ·
[Rec I — authoring tooling](I-authoring-tooling.md) ·
[Steps A1 and A5](../05-steps/README.md)
**Audit:** [C1 — the corrected census](../audit/03-corrected-facts.md#c1--complete-is-not-a-primitive-the-census-was-grep-derived)
