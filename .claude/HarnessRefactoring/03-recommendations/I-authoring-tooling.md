# I — Authoring tooling: never hand-edit a tightly specified file

*Plan §4.9.* Up: [Recommendations index](README.md) · [Map](../README.md)
Depends on: [Rec H — the bounded grammar](H-spec-format-and-grammar.md)

There is no tooling for `.workflow.yaml` as such — it is a format being invented. The point of
choosing YAML is that you inherit *generic* YAML tooling, which is the whole argument against a
bespoke container. It is also the format everything else we author already uses
([§10](../10-language-policy.md)).

**Note the direction of travel: today's format is the worse one.** `js-syntax-gate.sh` says so
outright — the workflow dialect is a hybrid no off-the-shelf JS linter can parse, so `node --check`
is the only available gate. An LLM editing a workflow today gets exactly one bit of feedback: does
it parse. YAML + JSON Schema is a strict upgrade on precisely that axis.

**The JSON Schema is the keystone.** Write it once; it powers everything below and `cc-harness doctor`.

| Layer | Tool | What it prevents |
|---|---|---|
| Authoring | YAML LSP (VS Code / Zed / nvim), pointed at the schema | Writing an invalid spec at all — completion from the schema |
| Validation | `workflow-emit --validate` | Field-level errors, not "syntax error at line 40" |
| Normalisation | `yq -P` | Whitespace and key-order churn; diffs become semantic-only |
| Mutation | `harness workflow add-step\|add-phase\|set-return` | Structural edits touching text at all |
| Gate | `spec-gate.sh` | A malformed spec reaching a commit |

**No new tool dependency.** YAML LSP support ships with the editors already in use, `yq` is already
required by the mechanism layer, and validation is the spec library itself — the same
`WorkflowSpec` code the emitter and QuillCode's runner use
([Rec J](J-emitter-implementation.md#parsing-the-spec-from-swift)). One parser, one schema, one set
of error messages.

**`spec-gate.sh` is modeled directly on `js-syntax-gate.sh`** — same shape, same call sites
(`git-commit` pre-commit and `workflow-review`), same blocking semantics. It shells out to
`workflow-emit --validate`, which runs the JSON Schema check plus the
[§4.8](H-spec-format-and-grammar.md) grammar check. Unlike the JS gate it validates *meaning*, not
just parseability.

**`harness workflow` subcommands** make the common mutations CLI operations rather than text edits —
the `npm install` versus hand-editing `package.json` distinction. Scope them to the structural
operations (add/remove a step or phase, set the return block, rename a step id and update every
reference to it); anything finer is not worth the surface area.

Net effect: an LLM or a human editing a spec has four feedback channels — schema completion,
field-level lint, a canonical formatter, and a blocking gate — where the current JS dialect offers
one.

**Structural validation:** YAML sequences preserve order, which `phases`/`steps` require, so the
container is adequate. One YAML-specific gate item: **every `${…}` value must be quoted**, because a
ternary contains a colon-space and YAML reads that as a mapping separator in a plain scalar. `spec-gate.sh`
should reject an unquoted expression rather than let the parser emit a confusing error. The schema plus the bounded grammar of [§4.8](H-spec-format-and-grammar.md)
is what makes it *sufficient*.

---

**Leads to:** [Rec E — `cc-harness doctor` / `harness workflow`](E-harness-cli.md) ·
[Decisions — authoring tooling settled](../04-decisions.md)
