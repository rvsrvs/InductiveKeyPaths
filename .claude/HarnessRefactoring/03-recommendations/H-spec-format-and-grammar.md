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

That grammar is the 27 productions below — trivially emittable to both JS and Rhai, and validatable by
`cc-harness doctor` without a bespoke parser. It also makes the emitter's job mechanical rather than
clever, which is what makes the "N hosts, one source" claim survive contact.

## Productions

**This list is closed.** Nothing outside it is a spec expression, and `spec-gate.sh` rejects a spec
whose `when:` or `${…}` does not parse against exactly these rules. Adding a production — above all,
adding an operator to 6, 8, 10, 12 or 13 — is a deliberate edit to this file plus the schema plus both
printers, not something that quietly starts working. Notation: `X*` zero or more, `X?` optional,
`|` alternation, `"x"` a literal token. Productions 1–14 are listed loosest-binding first, so the
list *is* the precedence table; every binary operator is left-associative except the ternary (3),
which is right-associative.

1. `Condition → Expression` — the whole of a `when:` value; must evaluate to a boolean.
2. `Expression → Ternary`
3. `Ternary → Or | Or "?" Expression ":" Expression`
4. `Or → And | Or "||" And`
5. `And → Equality | And "&&" Equality`
6. `Equality → Relational | Equality EqOp Relational`
7. `EqOp → "==" | "!="`
8. `Relational → Additive | Relational RelOp Additive`
9. `RelOp → "<" | ">" | "<=" | ">="`
10. `Additive → Multiplicative | Additive AddOp Multiplicative`
11. `AddOp → "+" | "-"` — `+` is both numeric addition and string concatenation, as in Rhai and JS.
12. `Multiplicative → Unary | Multiplicative MulOp Unary`
13. `MulOp → "*" | "/"`
14. `Unary → Primary | "!" Unary | "-" Unary`
15. `Primary → Literal | Path | "(" Expression ")"`
16. `Literal → StringLiteral | NumberLiteral | BooleanLiteral | NullLiteral`
17. `StringLiteral → "'" ( any character except "'" ) * "'"` — single quotes only; the outer YAML
    scalar owns the double quotes.
18. `NumberLiteral → "-"? Digit+ ( "." Digit+ )?`
19. `BooleanLiteral → "true" | "false"`
20. `NullLiteral → "null"`
21. `Path → Root ( "." Field )*`
22. `Root → "args" | StepId`
23. `StepId → Identifier` — the `id:` of a *prior* step; forward and self references are rejected.
24. `Field → Identifier` — a key of that step's JSON result; dotted access only, never `[…]`.
25. `Identifier → [A-Za-z_][A-Za-z0-9_]*`
26. `Interpolation → "${" Expression "}"`
27. `Template → ( TextChar | Interpolation )*` — any string-valued spec field (`prompt:`, `run:`,
    `return:` values, `label:`); `TextChar` is any character that does not begin an `Interpolation`.

The permitted operator set, enumerated once so it can be diffed:
`== != < > <= >= && || ! + - * / ?:` and `.` (field access). That is the whole of it — fourteen
operators and one accessor.

## Excluded

Deliberately absent, with the reason. This is the artifact that stops the GitHub Actions failure
mode: each row is a thing somebody will want, and the answer is a `script` step, not a production.

| Not in the grammar | Why | Where it goes instead |
|---|---|---|
| Function calls of any kind (`length()`, `contains()`, `toJSON()`) | The accretion vector. GitHub Actions began exactly here | `kind: script` |
| Regex, `match`, `test` | Rhai has none; a helper function per host is the divergence Rec A exists to kill | `kind: script` |
| `split`, `replace`, `substring`, `trim`, case folding | **The line is parsing, not producing** — a spec may compose a string, never decompose one | `kind: script` |
| Indexing and slicing (`x[0]`, `x[1:2]`) | Implies collections, implies iteration | `kind: script`, or `foreach` |
| Iteration, comprehension, `map`/`filter`/`reduce` | Orchestration-level looping is the `foreach` primitive, not an expression | `foreach` |
| Assignment, local variables, `let` | An expression language with state is a language | step `id` + its result *is* the binding |
| Arbitrary nesting of `${…}` (interpolation inside interpolation) | Unparseable without a real lexer; no corpus site needs it | restructure the step |
| `??` / null-coalescing | Duplicates the `on_null` step modifier ([Rec A](A-workflows-orchestrate.md#the-primitive-set)) at a second layer | `on_null` |
| Bitwise, shift, modulo, `**` | Zero sites in the 13-workflow census; cost without demand | `kind: script` |
| Comparison against anything but a literal or a path | Keeps every comparison statically checkable | `kind: script` |
| Type coercion rules of its own | The two printers would diverge silently on the edge cases | compare like with like |
| Environment, filesystem, date, or random access | Impurity; a spec expression must be replayable | `kind: script` |

Two of these are worth stating positively, because they are what the closed list *buys*: every
expression is total and side-effect-free, and every expression's operand types are decidable from the
schema alone. That is what lets `spec-gate.sh` be a validator rather than an interpreter.

## Lexical rules

**Step ids and arg names are identifiers — `[A-Za-z_][A-Za-z0-9_]*`, no hyphens** (production 25).
Once `-` is subtraction (11), `write-label.ok` parses as `write - label.ok`. The schema enforces the
pattern and `spec-gate.sh` rejects a hyphenated id;
[§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec) uses `write_label` for that reason.
Workflow *names* (`meta.name`) keep their hyphens — they are never referenced from an expression.

**Every `${…}` value is quoted.** A ternary (3) contains a colon-space, which YAML reads as a mapping
separator in a plain scalar, so any spec field carrying an `Interpolation` must be a quoted scalar or
a block scalar (`>-`, `|-`) — never a plain one. String literals inside an expression therefore use
single quotes (17), leaving the double quotes to YAML. `spec-gate.sh` rejects an unquoted plain scalar
containing `${`.

**Watch this boundary.** Arithmetic and concatenation are exactly where GitHub Actions' expression
layer began accreting. The operator set above is enumerated as a closed set so that adding one is a
deliberate edit to the grammar rather than something that quietly starts working.

**The cautionary precedent is GitHub Actions.** It solved exactly this problem — declarative step
graph, `${{ }}` expression sublanguage, matrix fan-out — and its expression layer accreted functions
until it became a language nobody can statically check. Bounding the grammar *up front*, and writing
down what is deliberately excluded, is the whole lesson.

---

**Leads to:** [Rec I — authoring tooling enforces the grammar](I-authoring-tooling.md) ·
[§7.5 worked example](../06-reference-schemas.md#75-worked-example--a-workflow-spec) ·
[Decisions — grammar settled](../04-decisions.md)
