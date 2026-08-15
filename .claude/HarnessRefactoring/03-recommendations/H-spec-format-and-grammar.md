# H — The spec format is the easy half; bound the expression language

*Plan §4.8.* Up: [Recommendations index](README.md) · [Map](../README.md)
Depends on: [Rec A — the primitive set](A-workflows-orchestrate.md)

The container is YAML — the format everything else we author uses ([§10](../10-language-policy.md)) —
and that choice is close to arbitrary. It is not where the risk lives.
[§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec)'s worked example already
smuggles a second language into string values:

```yaml
when: "evaluate.state == 'already-flagged'"
prompt: "… ${evaluate.state == 'compliant' ? 'compliance-ok' : 'needs-actionability'}"
```

That is an expression grammar, a scoping rule (step `id` → its result) and a string-interpolation
syntax — none of them specified. The census makes the stakes concrete: **200 branch points**
(104 `if` + 96 ternary) is the second-most-used construct after `log`. Every one is a place the
expression language either carries the load or hands it to a script.

**The bound, and it follows directly from Move 1:** *if an expression cannot be emitted to Rhai
without a helper function, it belongs in a script.* Rhai has no regex and no rich string methods, so
the grammar is forced small — and that is the point, not a limitation:

| Allowed in a spec expression | Belongs in a `script` step |
|---|---|
| field access on a prior step's JSON (`evaluate.state`) | regex, `match`, `split`, `replace` |
| comparison (`==`, `!=`, `<`, `>`) against a literal | any string *parsing* or reshaping |
| boolean composition (`&&`, `\|\|`, `!`) | sorting, grouping, dedup |
| ternary select between two literals | anything needing a loop |
| **arithmetic** (`+ - * /`, counts, indices) | anything a Rhai emitter would need a helper for |
| **string concatenation** (message building) | |
| `${…}` interpolation of the above into a prompt | |

Arithmetic and concatenation are included deliberately: both are native Rhai operators, so they
cost the emitter nothing, and excluding them would push trivial message-building into scripts, which
is worse ergonomics for no safety gain. **The line is parsing, not producing** — a spec may compose a
string, never decompose one.

That grammar is roughly 25 productions, trivially emittable to both JS and Rhai, and validatable by
`harness doctor` without a bespoke parser. It also makes the emitter's job mechanical rather than
clever, which is what makes the "N hosts, one source" claim survive contact.

**One lexical rule the arithmetic forces: step ids and arg names are identifiers —
`[A-Za-z_][A-Za-z0-9_]*`, no hyphens.** Once `-` is subtraction, `write-label.ok` parses as
`write - label.ok`. The schema enforces the pattern and `spec-gate.sh` rejects a hyphenated id;
[§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec) uses `write_label` for that reason.
Workflow *names* (`meta.name`) keep their hyphens — they are never referenced from an expression.

**Watch this boundary.** Arithmetic and concatenation are exactly where GitHub Actions' expression
layer began accreting. The schema should enumerate the permitted operators as a closed set, so
adding one is a deliberate edit to the grammar rather than something that quietly starts working.

**The cautionary precedent is GitHub Actions.** It solved exactly this problem — declarative step
graph, `${{ }}` expression sublanguage, matrix fan-out — and its expression layer accreted functions
until it became a language nobody can statically check. Bounding the grammar *up front*, and writing
down what is deliberately excluded, is the whole lesson.

---

**Leads to:** [Rec I — authoring tooling enforces the grammar](I-authoring-tooling.md) ·
[§7.5 worked example](../06-reference-schemas.md#75-worked-example--a-workflow-spec) ·
[Decisions — grammar settled](../04-decisions.md)
