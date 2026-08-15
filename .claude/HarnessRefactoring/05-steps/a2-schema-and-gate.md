# A2 · JSON Schema and `spec-gate.sh`

*Track A, step 2. New — [Rec I](../03-recommendations/I-authoring-tooling.md) had no step.*
Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [A0](a0-freeze-grammar.md) (the schema encodes the frozen grammar) and
[A1](a1-pilot-eviction.md) (you have one real spec to validate against).

**Size** grows here relative to the old plan: this step now stands up the `WorkflowSpec` package
skeleton rather than installing a linter. That work is not lost — [A3](a3-emitters.md) builds
directly on it.

**Action**

1. Write the JSON Schema for `*.workflow.yaml` at `.claude/schemas/workflow.json`: `meta`, `args`,
   `phases`, `steps`, `steps[].branch`, `return`; step ids and arg names constrained to
   `^[A-Za-z_][A-Za-z0-9_]*$` ([Rec H](../03-recommendations/H-spec-format-and-grammar.md)). YAML
   sequences preserve order, which `phases`/`steps` require. No new tool dependency — YAML LSP support
   is already in your editors and `yq` is already required.
2. Stand up the `WorkflowSpec` package at **`.claude/WorkflowSpec/`** (it moves to `core` in
   [B7](b7-extract-core.md) — [Rec J](../03-recommendations/J-emitter-implementation.md#the-language-is-swift))
   far enough to decode the schema with [Yams](https://github.com/jpsim/Yams) and expose
   `workflow-emit --validate`. This is the front end [A3](a3-emitters.md) builds on, so it is not
   throwaway work. Add `.claude/WorkflowSpec/.build/` to `.gitignore`. (Yams is the one dependency
   [§5.1](../04-decisions.md#51-settled) approved; do not add others without a decision row.)
3. Write `scripts/spec-gate.sh` modeled directly on `js-syntax-gate.sh` — same shape, same blocking
   semantics. It shells out to `workflow-emit --validate`, which runs the schema check **plus** the
   [A0](a0-freeze-grammar.md) grammar check on every expression string.
4. Wire it into the same call sites as the JS gate: `git-commit`'s pre-commit and `workflow-review`.

**Done when**

```bash
SPEC="$REPO/.claude/workflows/issue-compliance-check.workflow.yaml"
swift run --package-path "$REPO/.claude/WorkflowSpec" workflow-emit --validate "$SPEC"   # exits 0
bash "$REPO/.claude/scripts/spec-gate.sh" "$SPEC"                                         # exits 0

# and deliberately broken specs must fail — the half people forget to test
sed 's/kind: script/kind: sriptc/' "$SPEC" > /tmp/bad.yaml
bash "$REPO/.claude/scripts/spec-gate.sh" /tmp/bad.yaml            # exits non-zero (schema)
sed 's/id: evaluate/id: eval-uate/' "$SPEC" > /tmp/bad2.yaml
bash "$REPO/.claude/scripts/spec-gate.sh" /tmp/bad2.yaml           # exits non-zero (hyphenated id)
```

**Back out by** — remove the gate from its two call sites; the schema is inert on its own.

**Size** — 2–3 days.

---

**Reads:** [Rec I](../03-recommendations/I-authoring-tooling.md) ·
[Rec H](../03-recommendations/H-spec-format-and-grammar.md)
