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

**Structural constraint:** a command file cannot own an **adjacent resource directory** — because
**every `.md` under `commands/` becomes an invocable entry**, path segments joined with `:`
(observed live: `~/.claude/commands/create-plan/references/phase-gate.md` surfaces as
`create-plan:references:phase-gate`). The same rule is what lets a command live in a namespacing
subdirectory: `packs/knowledge/commands/wiki/lint.md` → `/knowledge:wiki:lint`
([§8](../08-native-mechanisms.md)), and [family collapse](#family-collapse) uses that. So skills
carrying `references/`/`tests/`/`assets/` convert only after those move to pack level — which is why
the split happens *after* extraction.

## Mechanical derivation of `invocation` across all 71

Rule: a documented `/name` signature or an `argument-hint`/`$ARGUMENTS` → **explicit**; referenced by
another skill through a `.claude/skills/<name>` path → **discovered**; both signals → **both**;
neither → needs judgment.

Run over the tree, that rule gives:

| Verdict | Count |
|---|---|
| `explicit` | 19 |
| `discovered` | 12 |
| `both` | 1 |
| needs judgment | 39 |

The 19 matches [F7](../02-findings/07-commands-as-skills.md)'s independently verified "19 of 71
document a `/name` signature", which is the check that the signal is being read correctly.

Layering on the [family verdicts](#family-collapse) and the residue resolution below leaves **five**
that the signals cannot settle. The full per-skill assignment:

| Class | Skills |
|---|---|
| `explicit` (19, by signal) | learning-capture · markdown-review · mermaid-diagram · package-standards-review · phase-review · plan-create · plan-implement · plan-lifecycle · portable-pack · project-add · project-create · project-distribute · project-review · script-review · session-audit · session-refine · skill-graph · verify · x-reader |
| `explicit` (12, by family) | issue-fix · issue-fix-sweep · issue-review · issue-triage · skill-creator · skill-optimize · wiki-audit · wiki-ingest · wiki-query · wiki-standards · workflow-promote · workflow-review |
| `both` (1) | swift-project-rules |
| `discovered` (12, by signal) | code-review · coding-standards · gh-pr-create · git-commit · issue-create · phase-implement · plan-archive · route-verify · skill-review · wiki-lint · wiki-maintenance · workflow-create |
| `discovered` (6, by family) | git-push · git-worktree · swift-compiler-expert · swift-macro-expert · swift-ownership-expert · swift-syntax-expert |
| `discovered` (13, residue) | bash-length · context-review · for-each · gh-pr-merge · obsidian-cli · obsidian-defuddle · obsidian-markdown · parallel-agents · phase-ledger · pipeline-map · plan-brainstorm · scout · swift-testing-pro |
| out of scope (2) | inductive-keypath · law-verify |
| deferred (1) | xcode-build-expert |
| `explicit` (3, by call) | gh-pr-review · plan-review · vision-consistency-review |
| `discovered` (2, by call) | land-branch · script-extract |

The last two rows are the five the signals could not settle. The line drawn through them: **"review
X" is something you invoke deliberately on a target**, so the three reviews are explicit;
`land-branch` and `script-extract` are *delegated* by other skills — `phase-implement` hands off the
final-phase landing, and `skill-review` triggers extraction — so they are discovered.

**Totals: 34 explicit · 1 both · 33 discovered · 3 out of scope/deferred = 71.** So
[B12](../05-steps/b12-split-commands.md) writes **35** command files.

The residue is exactly where the signals are silent, and its shape is what you would expect: `core`
primitives (`for-each`, `scout`, `parallel-agents`, `bash-length`) and domain experts, the population
nothing calls by name and nobody types.

> **A caution about the earlier tally.** A previous count of 43 discovered · 17 explicit · 8 both is
> recorded in places, and it is **not reproducible from the rule above** — re-deriving gives the
> table shown here. The likely cause is that "referenced by another skill" was read as any prose
> mention rather than a `.claude/skills/<name>` path. Prefer this table; it is regenerable, and the
> command below reproduces it.

```bash
cd .claude/skills
# explicit signal — matches F7's verified 19
for d in */; do n="${d%/}"; grep -qE "^\s*/$n( |$)" "$n/SKILL.md" && echo "$n"; done
# discovered signal
grep -rohE '\.claude/skills/[a-z0-9-]+' */SKILL.md | sed 's|.*/||' | sort -u
```

## Residue resolved

How the 39 "needs judgment" rows above were settled — the arithmetic, so it can be re-checked:
family verdicts settle 18 (12 `explicit`, 6 `discovered`); of the 21 left, 13 are the residue below,
3 leave the initial scope, and 5 were settled by reading their call sites (the "by call" rows above).
12 + 6 + 13 + 3 + 5 = 39 ✓.

| Skill | Verdict | Reason |
|---|---|---|
| `bash-length` · `context-review` · `for-each` · `gh-pr-merge` · `obsidian-cli` · `obsidian-defuddle` · `obsidian-markdown` · `parallel-agents` · `phase-ledger` · `pipeline-map` · `plan-brainstorm` · `scout` · `swift-testing-pro` | `discovered` | Nothing calls them by name and nobody types them |
| `inductive-keypath` · `law-verify` | **out of initial scope** | Deeply project-specific; stay in `.claude/` and are not extracted |
| `xcode-build-expert` | **deferred** | Likely subsumed by Xcode's built-in MCP services; do not port it, revisit after |

The tally is the one stated above — **34 explicit · 1 both · 33 discovered · 3 out of scope/deferred
= 71** — and nowhere else. (An older 43/17/8 figure survives only in the audit trail.)

Two consequences worth carrying into the sequence:

- **Deferring `xcode-build-expert` leaves two prose cross-references** — `swift-macro-expert:33` and
  `swift-syntax-expert:30` both say "see `xcode-build-expert`". Prose, not executable, so nothing
  breaks at runtime, but `cc-harness doctor`'s dangling-reference sweep will flag them. Rewrite both to
  point at the MCP path, or the sweep produces two permanent false positives. Its own two scripts
  (`detect-build-environment.sh`, `list-schemes.sh`, with bats coverage) have no external callers, so
  they leave with it cleanly. `swift` drops from 14 skills to 13 — and to **12** once
  `coding-standards` moves to `standards` ([Rec B](B-pack-repos.md)).
- **"Out of scope" is not "untouched."** `law-verify` and `vision-consistency-review` both call
  `.claude/scripts/session-subagent-audit.sh` through `git rev-parse --show-toplevel` — a **`core`**
  script. They still need the [§3.10](../02-findings/10-plugin-root-insufficient.md) rewrite to
  `cc-harness exec` in [step B2](../05-steps/b2-relocatability.md), or they break the moment `core` moves out
  of the repo. Staying in `.claude/` exempts a skill from *extraction*, never from *relocatability*.

## Family collapse

**Family collapse**, keyed on `invocation:`:

| Family | Now | Invocation | Verdict |
|---|---|---|---|
| `skill-*` | 4 | 3 explicit + `skill-review` discovered | namespace the explicit three |
| `workflow-*` | 3 | 2 explicit + `workflow-create` discovered | namespace the explicit two |
| `wiki-*` | 6 | 4 explicit + `wiki-lint`/`wiki-maintenance` discovered | namespace the explicit four |
| `project-*` | 4 | explicit | namespace |
| `issue-*` | 5 | 4 explicit + `issue-create` discovered | namespace the explicit four |
| `session-*` | 2 | explicit | namespace |
| `gh-pr-*` | 3 | mixed | collapse |
| `plan-*` / `phase-*` | 9 | mixed | partial — keep `plan-lifecycle` as router |
| `obsidian-*` | 3 | mixed | merge 2; keep `defuddle` |
| `git-*` | 3 | discovered | **keep** — different trigger signals |
| `swift-*-expert` | 4 | discovered | **keep** — must be noticed independently |

Collapsing `explicit` families is a **maintenance** call (flat multi-command families are idiomatic —
`hookify` ships 4, `ralph-wiggum` 3; menu entries do not compete). Collapsing `discovered` families is
a **correctness** call, because their descriptions do compete. Only the second is forced.

**The `explicit` families are namespaced, not collapsed.** `packs/knowledge/commands/wiki/{audit,ingest,query,standards}.md`
gives `/knowledge:wiki:audit`, `/knowledge:wiki:ingest`, … — every entry point stays distinct, they
group in the menu, and the change is a `git mv` rather than writing dispatch prose the harness does
for free. The `discovered` members of a mixed family (`wiki-lint`, `wiki-maintenance`,
`skill-review`, `workflow-create`, `issue-create`) stay skills and are untouched. Applies to
`wiki-*`, `project-*`, `issue-*`, `skill-*`, `workflow-*` and `session-*`. Collapse is reserved for
the `discovered` families, where descriptions genuinely compete, and for `obsidian-*` (merge 2, keep
`defuddle`). See [B13](../05-steps/b13-collapse-families.md).

---

**Leads to:** [Steps B12–B13](../05-steps/README.md) ·
[Decisions — `invocation` derivation complete](../04-decisions.md)
**Audit:** [the derivation in full](../audit/05-interview-resolutions.md#the-invocation-derivation-in-full)
