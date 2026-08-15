# A2 · JSON Schema, taplo, and `spec-gate.sh`

*Track A, step 2. New — [Rec I](../03-recommendations/I-authoring-tooling.md) had no step.*
Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [A0](a0-freeze-grammar.md) (the schema encodes the frozen grammar) and
[A1](a1-pilot-eviction.md) (you have one real spec to validate against).

**Action**

1. `brew install taplo` — the one new dependency.
2. Write the JSON Schema for `*.workflow.toml`: `[meta]`, `[[args]]`, `[[phases]]`, `[[steps]]`,
   `[[steps.branch]]`, `[return]`. Arrays-of-tables preserve order, which `phases`/`steps` require.
3. Write `scripts/spec-gate.sh` modeled directly on `js-syntax-gate.sh` — same shape, same blocking
   semantics. It runs `taplo lint --schema` **plus** the [A0](a0-freeze-grammar.md) grammar check on
   every expression string.
4. Wire it into the same call sites as the JS gate: `git-commit`'s pre-commit and `workflow-review`.

**Done when**

```bash
taplo lint --schema .claude/schemas/workflow.json \
  .claude/workflows/issue-compliance-check.workflow.toml   # exits 0
bash .claude/scripts/spec-gate.sh .claude/workflows/issue-compliance-check.workflow.toml  # exits 0

# and a deliberately broken spec must fail — this is the half people forget to test
sed 's/kind *= *"script"/kind = "sriptc"/' <spec> >/tmp/bad.toml
bash .claude/scripts/spec-gate.sh /tmp/bad.toml   # exits non-zero
```

**Back out by** — remove the gate from its two call sites; the schema is inert on its own.

**Size** — 1–2 days.

---

**Reads:** [Rec I](../03-recommendations/I-authoring-tooling.md) ·
[Rec H](../03-recommendations/H-spec-format-and-grammar.md)
