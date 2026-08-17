# Audit §5 — Resolved in the follow-up interview

*REVIEW-FINDINGS §5.* Up: [Audit index](README.md) · [Map](../README.md)

These are the *provenance* of the [decision matrix](../04-decisions.md) — how each settled row was
arrived at.

| Question | Decision |
|---|---|
| Cross-pack resolution (H1) | `cc-harness exec` shim installed by `core` |
| Grok delivery (H3) | Sync + provenance stamp + `doctor --sync-drift`; `.grok/workflows/` gitignored |
| Hooks | All 5 into `core/hooks/hooks.json`; project declarations deleted in the same commit |
| Frontmatter axes | Nested under `metadata:`; emit native `disable-model-invocation` on conversion |
| Eviction sequencing | `issue-compliance-check` promoted to a step-0 pilot, in place |
| Spec origin | **Authored** — `*.workflow.yaml` canonical; JS and Rhai both generated |
| bash lookup | Probe `/opt/homebrew` then `/usr/local`, then fail 78 — survives a stripped `PATH` |
| Rules ownership | `core` ships defaults, project appends; `cc-harness sync` concatenates in that order |
| `stop-review-sweep` | Live via the executable index (C6/H4) |
| Spec expression grammar | Rhai-emittable, plus arithmetic and string concat; parsing stays in scripts |
| Spec authoring tooling | JSON Schema + taplo + `spec-gate.sh` + `harness workflow` subcommands |
| `invocation` derivation | Mechanical rule, ambiguous cases flagged rather than guessed |
| Xcode / ACP | **Confirmed** — Xcode supports ACP explicitly; free client, no shim |
| Spec runner location | In-fork for now; extraction to a `swift-workflow-spec` package left open |
| 16 residue skills | 13 `discovered`; `inductive-keypath`/`law-verify` out of scope; `xcode-build-expert` deferred |

## The `invocation` derivation, in full

→ applied in [Rec D](../03-recommendations/D-command-split-and-collapse.md)

Rule: documented `/name` signature or `argument-hint` → explicit; referenced by another skill →
discovered; both → both; neither → flag. Result: **25 discovered, 12 explicit, 8 both, 26 flagged**.
[§4.4](../03-recommendations/D-command-split-and-collapse.md)'s existing family verdicts
(`wiki-*`/`skill-*` explicit; `git-*`/`swift-*-expert` discovered) resolve 10 of the flagged, leaving
16 for judgment. Of those, 13 came back `discovered` — the residue skewed toward `core` primitives
and domain experts, exactly the population nothing calls by name and nobody types. The other 3 left
scope: `inductive-keypath` and `law-verify` are too project-specific to extract, and
`xcode-build-expert` is deferred pending Xcode's built-in MCP services.

**Final: 43 discovered · 17 explicit · 8 both · 3 out of scope = 71.**

Two consequences the decision carries, both recorded in plan §4.4:

- Deferring `xcode-build-expert` orphans two *prose* cross-references (`swift-macro-expert:33`,
  `swift-syntax-expert:30`). Nothing breaks at runtime, but `cc-harness doctor`'s dangling-reference
  sweep will flag them permanently unless they are rewritten. Its own scripts have no external
  callers. `swift` drops 14 → 13.
- Out-of-scope ≠ untouched. `law-verify` and `vision-consistency-review` both reach
  `.claude/scripts/session-subagent-audit.sh` — a `core` script — through `git rev-parse
  --show-toplevel`. They still need the [step B2](../05-steps/b2-relocatability.md) `cc-harness exec` rewrite
  or they break when `core` leaves the repo.
