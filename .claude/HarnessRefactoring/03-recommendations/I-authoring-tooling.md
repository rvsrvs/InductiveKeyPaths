# I — Authoring tooling: never hand-edit a tightly specified file

*Plan §4.9.* Up: [Recommendations index](README.md) · [Map](../README.md)
Depends on: [Rec H — the bounded grammar](H-spec-format-and-grammar.md)

There is no tooling for `.workflow.toml` as such — it is a format being invented. The point of
choosing TOML is that you inherit *generic* TOML tooling, which is the whole argument against a
bespoke container.

**Note the direction of travel: today's format is the worse one.** `js-syntax-gate.sh` says so
outright — the workflow dialect is a hybrid no off-the-shelf JS linter can parse, so `node --check`
is the only available gate. An LLM editing a workflow today gets exactly one bit of feedback: does
it parse. TOML + JSON Schema is a strict upgrade on precisely that axis.

**The JSON Schema is the keystone.** Write it once; it powers everything below and `harness doctor`.

| Layer | Tool | What it prevents |
|---|---|---|
| Authoring | taplo LSP (VS Code / Zed / nvim) | Writing an invalid spec at all — completion from the schema |
| Validation | `taplo lint --schema` | Field-level errors, not "syntax error at line 40" |
| Normalisation | `taplo fmt` | Whitespace and key-order churn; diffs become semantic-only |
| Mutation | `harness workflow add-step\|add-phase\|set-return` | Structural edits touching text at all |
| Gate | `spec-gate.sh` | A malformed spec reaching a commit |

`taplo` is available via Homebrew (0.10.0); it is the one new dependency.

**`spec-gate.sh` is modeled directly on `js-syntax-gate.sh`** — same shape, same call sites
(`git-commit` pre-commit and `workflow-review`), same blocking semantics. It runs `taplo lint
--schema` plus the [§4.8](H-spec-format-and-grammar.md) grammar check. Unlike the JS gate it
validates *meaning*, not just parseability.

**`harness workflow` subcommands** make the common mutations CLI operations rather than text edits —
the `npm install` versus hand-editing `package.json` distinction. Scope them to the structural
operations (add/remove a step or phase, set the return block, rename a step id and update every
reference to it); anything finer is not worth the surface area.

Net effect: an LLM or a human editing a spec has four feedback channels — schema completion,
field-level lint, a canonical formatter, and a blocking gate — where the current JS dialect offers
one.

**Structural validation:** TOML arrays-of-tables preserve order, which `phases`/`steps` require, so
the container is adequate. The schema plus the bounded grammar of [§4.8](H-spec-format-and-grammar.md)
is what makes it *sufficient*.

---

**Leads to:** [Rec E — `harness doctor` / `harness workflow`](E-harness-cli.md) ·
[Decisions — authoring tooling settled](../04-decisions.md)
