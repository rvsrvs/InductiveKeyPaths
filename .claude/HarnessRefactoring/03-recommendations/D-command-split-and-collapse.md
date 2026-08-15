# D — Command/skill split, then family collapse

*Plan §4.4.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F7 — 19 skills are commands in disguise](../02-findings/07-commands-as-skills.md)
Depends on: [Rec C — the `invocation` axis](C-frontmatter-axes.md)

The invoke/discover distinction is **real, not personal**: Claude Code implements it as separate
component types with different frontmatter schemas, and MCP formalises the same axis as control
ownership (prompts = user-controlled, tools = model-controlled).

| `metadata.invocation` | Becomes | Work | Native fields emitted |
|---|---|---|---|
| `explicit` | `commands/<name>.md` | Move file; drop `name:`; use `$ARGUMENTS`; relocate `scripts/`+`references/` to pack level | `argument-hint`, `allowed-tools`, `disable-model-invocation: true` |
| `discovered` | stays a skill | Rewrite description into trigger phrases | — |
| `both` | skill **and** thin command | Skill keeps implementation; command takes `$ARGUMENTS` and loads it via the Skill tool | `argument-hint`, `allowed-tools` on the command; no `disable-model-invocation` |

**The axis already exists natively — use it.** Command frontmatter in the shipped Anthropic
marketplace uses `description` (60/60), `allowed-tools` (39), `argument-hint` (28),
`hide-from-slash-command-tool` (5) and `disable-model-invocation` (2). `disable-model-invocation:
true` *is* `invocation: explicit`, enforced by the harness rather than by convention. Emit it on
conversion; otherwise `metadata.invocation` is documentation that nothing checks.

**Structural constraint, corrected in rev 4:** a command file cannot own an **adjacent resource
directory**. It *can* live in a subdirectory, which namespaces it — `commands/wiki/lint.md` →
`/wiki:lint`, validated clean ([§8](../08-native-mechanisms.md)). The earlier wording ("a single flat
file and cannot own a directory") was too strong and cost [family collapse](#family-collapse) an
option. What still holds: skills carrying `references/`/`tests/`/`assets/` can only convert after
those move to pack level — hence the split happens *after* extraction.

## Mechanical derivation of `invocation` across all 71

Rule: a documented `/name` signature or an `argument-hint` → **explicit**; referenced by another
skill → **discovered**; both signals → **both**; neither → needs judgment.

| Verdict | Count |
|---|---|
| `discovered` | 25 |
| `explicit` | 12 |
| `both` | 8 |
| needs judgment | 26 |

Applying the family verdicts this section already reaches (`wiki-*`/`skill-*` explicit, `git-*` and
`swift-*-expert` discovered) resolves 10 more, leaving **16 that genuinely need your call**:

```text
bash-length  context-review  for-each  gh-pr-merge  inductive-keypath  law-verify
obsidian-cli  obsidian-defuddle  obsidian-markdown  parallel-agents  phase-ledger
pipeline-map  plan-brainstorm  scout  swift-testing-pro  xcode-build-expert
```

The rule invents no judgments — the residue is exactly the set where the signals are silent. Note
its shape: most are `core` primitives (`for-each`, `scout`, `parallel-agents`, `bash-length`) and
domain experts (`xcode-build-expert`, `swift-testing-pro`), which is the population you would expect
to be discovered-only, since nothing calls them by name and nobody types them.

Reproduce with the loop in [§2](../01-current-state.md) plus the `argument-hint` frontmatter check.

## Residue resolved

**Residue resolved.** 13 of the 16 are `discovered`; 3 leave the initial scope:

| Skill | Verdict | Reason |
|---|---|---|
| `bash-length` · `context-review` · `for-each` · `gh-pr-merge` · `obsidian-cli` · `obsidian-defuddle` · `obsidian-markdown` · `parallel-agents` · `phase-ledger` · `pipeline-map` · `plan-brainstorm` · `scout` · `swift-testing-pro` | `discovered` | Nothing calls them by name and nobody types them |
| `inductive-keypath` · `law-verify` | **out of initial scope** | Deeply project-specific; stay in `.claude/` and are not extracted |
| `xcode-build-expert` | **deferred** | Likely subsumed by Xcode's built-in MCP services; do not port it, revisit after |

Final tally: **43 discovered · 17 explicit · 8 both · 3 out of scope** = 71.

Two consequences worth carrying into the sequence:

- **Deferring `xcode-build-expert` leaves two prose cross-references** — `swift-macro-expert:33` and
  `swift-syntax-expert:30` both say "see `xcode-build-expert`". Prose, not executable, so nothing
  breaks at runtime, but `harness doctor`'s dangling-reference sweep will flag them. Rewrite both to
  point at the MCP path, or the sweep produces two permanent false positives. Its own two scripts
  (`detect-build-environment.sh`, `list-schemes.sh`, with bats coverage) have no external callers, so
  they leave with it cleanly. `swift` drops from 14 skills to 13.
- **"Out of scope" is not "untouched."** `law-verify` and `vision-consistency-review` both call
  `.claude/scripts/session-subagent-audit.sh` through `git rev-parse --show-toplevel` — a **`core`**
  script. They still need the [§3.10](../02-findings/10-plugin-root-insufficient.md) rewrite to
  `harness exec` in [step B2](../05-steps/b2-relocatability.md), or they break the moment `core` moves out
  of the repo. Staying in `.claude/` exempts a skill from *extraction*, never from *relocatability*.

## Family collapse

**Family collapse**, keyed on `invocation:`:

| Family | Now | Invocation | Verdict |
|---|---|---|---|
| `skill-*` | 4 | explicit | collapse (maintenance) |
| `workflow-*` | 3 | explicit | collapse (maintenance) |
| `wiki-*` | 6 | explicit | collapse (maintenance) |
| `project-*` | 4 | explicit | collapse (maintenance) |
| `issue-*` | 5 | explicit | collapse (maintenance) |
| `session-*` | 2 | explicit | collapse (maintenance) |
| `gh-pr-*` | 3 | mixed | collapse |
| `plan-*` / `phase-*` | 9 | mixed | partial — keep `plan-lifecycle` as router |
| `obsidian-*` | 3 | mixed | merge 2; keep `defuddle` |
| `git-*` | 3 | discovered | **keep** — different trigger signals |
| `swift-*-expert` | 4 | discovered | **keep** — must be noticed independently |

Collapsing `explicit` families is a **maintenance** call (flat multi-command families are idiomatic —
`hookify` ships 4, `ralph-wiggum` 3; menu entries do not compete). Collapsing `discovered` families is
a **correctness** call, because their descriptions do compete. Only the second is forced.

**A third option for the `explicit` families.** Namespace them instead of merging them:
`commands/wiki/{lint,audit,query,…}.md` gives `/wiki:lint`, `/wiki:audit`, `/wiki:query` — six
distinct entry points, one menu group, and the change is a `git mv`. For `wiki-*`, `project-*`,
`issue-*`, `skill-*`, `workflow-*` and `session-*` this is very likely better than collapsing into a
router. See [B13](../05-steps/b13-collapse-families.md).

---

**Leads to:** [Steps B12–B13](../05-steps/README.md) ·
[Decisions — `invocation` derivation complete](../04-decisions.md)
**Audit:** [the derivation in full](../audit/05-interview-resolutions.md#the-invocation-derivation-in-full)
