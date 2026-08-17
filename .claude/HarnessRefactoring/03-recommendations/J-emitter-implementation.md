# J — How to implement the emitters

*Up: [Recommendations index](README.md) · [Map](../README.md)*
Depends on: [Rec A, Move 2](A-workflows-orchestrate.md) · [Rec H — the bounded grammar](H-spec-format-and-grammar.md)
Answers: [SR-B3 — no emitter appeared in the sequence](../audit/07-second-review.md#b3--no-emitter-appears-anywhere-in-the-sequence-largest-incompleteness)

[§5.1](../04-decisions.md#51-settled) settles that `*.workflow.yaml` is canonical and **both** JS and
Rhai are generated. This is how those generators get built.

The whole argument for this refactor is [F2](../02-findings/02-divergent-hand-ports.md): two
hand-written dialects diverged and the gate could not see it. **An emitter is the only artifact that
actually closes that** — every other move here reorganises the defect rather than removing it.

## Why this is small — and the one thing that makes it small

[Rec H](H-spec-format-and-grammar.md) already did the hard part. Because the expression grammar is
bounded to what Rhai emits **without a helper function** — field access, comparison, boolean
composition, ternary-between-literals, arithmetic, string concatenation, `${…}` interpolation — the
emitter never needs to be clever. It is a tree walk with a per-host printer. Roughly 25 productions.

If you find yourself writing an optimiser, a type inferencer, or a Rhai helper-function prelude, the
grammar has leaked and the right fix is to push that expression into a `script` step, not to grow the
emitter. That rule is the emitter's entire design discipline.

## The shape: one front end, two back ends

```text
workflows/<name>.workflow.yaml
        │
        ├─ 1. parse            (Yams — never a hand-written parser)
        ├─ 2. validate         (the Rec I JSON Schema — structure)
        ├─ 3. check grammar    (Rec H's closed operator set — every expression string)
        ├─ 4. resolve          (step ids → their results; arg refs; detect forward references)
        │      └── a validated tree, host-independent
        │
        ├── emitters/claude.sh ──→ workflows/<name>.js
        └── emitters/grok.sh   ──→ .grok/workflows/<name>.rhai
```

Steps 1–4 are shared and written once. Only step 5 is per host, and each back end is a printer over
the same tree. Note that steps 2–3 are **exactly `spec-gate.sh`** from
[Rec I](I-authoring-tooling.md) — build the gate first
([A2](../05-steps/a2-schema-and-gate.md)) and the emitter inherits it rather than re-validating.

## The language is Swift

Swift is first-party ([§10](../10-language-policy.md)), which rules out the obvious reach for Node —
JavaScript is interop-tier and `check-scripting-language-policy.sh` permits a tracked `.js` only
under `.claude/workflows/`. But the decisive argument is not the policy:

**The emitter and QuillCode's spec runner are the same program.** Both parse a spec, validate it
against the schema, check the expression grammar, resolve step ids, and walk the resulting tree. The
runner *executes* the walk; the emitter *prints* it. Written in different languages that is two
implementations of one grammar, and they will drift — which is
[F2](../02-findings/02-divergent-hand-ports.md) again, one level up.

So: one Swift package, one library, two thin executables.

```text
WorkflowSpec/                        a SwiftPM package
  Package.swift                      one dependency: Yams
  Sources/WorkflowSpec/              the library — parse · validate · grammar · resolve
  Sources/workflow-emit/             executable: --host claude|grok  → prints a dialect; --validate
  Sources/workflow-run/              executable: runs the tree (QuillCode's runner)
  Tests/                             goldens + the stub-agent suite
emitters/claude.sh  emitters/grok.sh bash 5 wrappers over workflow-emit, so Rec G's tree
                                     and every call site stay exactly as written
```

**Where it lives.** During track A: `.claude/WorkflowSpec/` in InductiveKeyPath, next to
`.claude/emitters/` and `.claude/schemas/` (no repo surgery — the whole point of track A). From
[B7](../05-steps/b7-extract-core.md): `harness-core/WorkflowSpec/`, because `cc-harness sync` runs
the emitters and is itself in `core` ([Rec G](G-repo-and-marketplace-topology.md)). The wrappers find
the binary at `$(dirname "$0")/../WorkflowSpec/.build/release/workflow-emit` and build it if absent.
QuillCode links the library as a **local package** from your `harness-core` clone
(`.local(path: "../harness-core/WorkflowSpec")` — SPM cannot depend on a package that lives in a
repo subdirectory by URL); if that seam ever bites, the package is the natural thing to give its own
repo, and nothing here changes but the path. That is what [§5.1](../04-decisions.md#51-settled)'s
"spec runner location: with the emitter, extraction left open" means.

### Parsing the spec from Swift

Swift's standard library decodes JSON and nothing else, so the container carries a dependency. The
spec is **YAML**, decoded with **[Yams](https://github.com/jpsim/Yams)** into `Codable` types.

Yams is one SwiftPM dependency — the alternative, shelling out to `yq -o json` and decoding with
`JSONDecoder`, needs none, but it makes `WorkflowSpec` depend on an external binary at parse time,
which is the wrong seam for a library that QuillCode's runner also links. Parsing should be in
process; `yq` stays a tool of the *mechanism* layer, not of the spec library.

Decoding into `Codable` structs rather than a generic tree is what makes the rest of this cheap:
step ids, phases and the `[return]` block become typed values, and the schema check in
[A2](../05-steps/a2-schema-and-gate.md) catches shape errors before the emitter ever runs.

## Per-primitive emission

Straight from [Rec A's AST census](A-workflows-orchestrate.md#the-primitive-set). This table *is* the
emitter's specification; there is nothing else to design.

| Primitive | Claude (JS) | Grok (Rhai) | Degrades? |
|---|---|---|---|
| `log` | `log(…)` | `log(…)` | no |
| `agent` | `await agent(prompt, {schema?})` | `agent(prompt)` | schema is optional — 3 workflows return free text |
| `phase` | `phase("…")` | `phase("…")` | no — labels, and they recur inside loops |
| `parallel` | `await parallel([…])` | sequential loop | **yes** — record in the header |
| `pipeline` | `await pipeline(…)` | sequential loop | **yes** — record in the header |
| `branch` | `if` / `?:` | `if` / `if`-expression | no — Rhai has both |
| `foreach` | `for…of` | `for … in` | no — only 3 of 18 loops survive Move 1 |
| `return` | one top-level `return {…}` | one top-level return | no — **the terminal form**; `complete` does not exist |
| `script` | `await sh("scripts/x.sh …")` then `JSON.parse` | `sh(…)` then `parse_json` | no — this is where the 154 evicted sites land |
| `fragment` | a local function | a local function | no — expect exactly one survivor (`stopWithTriage`) |
| `on_null` | `?? fallback` | `if x == () { fallback }` | no — 19 guard sites |

**Degradation is declared, never silent.** When `parallel` or `pipeline` flattens, the generated Rhai
header must say so by name. That is the mechanism that stops
[F2](../02-findings/02-divergent-hand-ports.md) recurring in generated form: a reader of the `.rhai`
can see what it does *not* do.

## The provenance header — non-negotiable

Every generated file opens with it. It is what makes "these are build outputs" enforceable rather than
aspirational, and it is what [`cc-harness doctor --sync-drift`](E-harness-cli.md) reads.

```text
// GENERATED FROM issue-compliance-check.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.1.0   pack: plan-lifecycle@1.2.0   spec sha: 8f3a1c2
// degraded: pipeline → sequential (Rhai has no pipeline primitive)
```

## How to test it — goldens, then behaviour

Three layers, cheapest first:

1. **Golden files.** `tests/golden/<name>.{js,rhai}`; emit and `diff`. Catches every accidental
   change to the printer, and makes emitter diffs reviewable.
2. **Reproduce the pilot.** [A1](../05-steps/a1-pilot-eviction.md) hand-writes both dialects of
   `issue-compliance-check` *and* its spec. The emitter's acceptance test is that it reproduces both
   hand-written files. This is the reason A1 writes a spec nothing consumes yet — it is A3's fixture.
3. **Run it.** [Rec A](A-workflows-orchestrate.md)'s bonus capability, cashed in: a runtime you
   control means `cc-harness doctor` can execute a workflow against **stub agents**. Current workflow
   tests are source-contract only ("Not live agents"); this is the first real test surface the
   workflow layer would have. Add it once, after A4, and every subsequent spec edit is covered.

## What not to build

- **No optimiser.** Emit naïvely. The output is read by an agent runtime, not a CPU.
- **No round-trip (`.js` → spec).** [§5.1](../04-decisions.md#51-settled) settles that specs are
  *authored*; a decompiler would re-privilege the JS host, which is the thing being removed. The 13
  existing workflows are migrated by hand, once, in [A4](../05-steps/a4-migrate-workflows.md).
- **No third back end yet.** QuillCode reads specs natively
  ([Rec A, Move 3](A-workflows-orchestrate.md)) — that is the entire point of it being the reference
  implementation. If you find yourself writing `emitters/quill.sh`, the spec has drifted from what
  QuillCode can execute, and *that* is the bug.

## What the emitter retires

Say this out loud, because [Rec E](E-harness-cli.md) currently lists the parity gate as a permanent
`cc-harness doctor` input, and after A4 it cannot be:

`check-workflow-parity.sh` compares `meta.name`, `meta.description` and ordered phase titles across
the two dialects. Once both come from one spec, name-parity is **vacuous** — it will pass by
construction. Repoint it to **regenerate-and-diff**: emit from the spec, diff against the committed
output, fail on any difference. Same script, same call sites, and for the first time an actual
guarantee. This happens in [A4](../05-steps/a4-migrate-workflows.md).

---

**Leads to:** [A3 — write the emitters](../05-steps/a3-emitters.md) ·
[A4 — migrate the twelve](../05-steps/a4-migrate-workflows.md)
**Reads:** [Rec H](H-spec-format-and-grammar.md) · [Rec I](I-authoring-tooling.md) ·
[§7.5 worked example](../06-reference-schemas.md#75-worked-example--a-workflow-spec)
