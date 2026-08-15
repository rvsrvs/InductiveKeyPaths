# Recommendations — the design, A through I

*Plan §4, one file per recommendation.* Up: [Map](../README.md)

| Letter | Recommendation | The claim in one line | Answers |
|---|---|---|---|
| [A](A-workflows-orchestrate.md) | Workflows orchestrate, scripts decide, dialects are generated | Deterministic logic evicts to bash-emitting-JSON; one spec, per-host emitters; QuillCode is the reference impl | [F2](../02-findings/02-divergent-hand-ports.md) |
| [B](B-pack-repos.md) | Runtime-neutral pack repos | 7 packs + project-local; plugins deliver Claude, `harness sync` delivers Grok; `vendor` tier for forks | [F4](../02-findings/04-six-clusters.md) [F5](../02-findings/05-shared-script-layer.md) [F8](../02-findings/08-third-party-skills.md) |
| [C](C-frontmatter-axes.md) | Three orthogonal frontmatter axes | `tier` / `pack` / `invocation` declared under `metadata:`; `RELOCATABLE` derived | [F3](../02-findings/03-portability-classifier.md) [F7](../02-findings/07-commands-as-skills.md) |
| [D](D-command-split-and-collapse.md) | Command/skill split, then family collapse | 43 discovered · 17 explicit · 8 both · 3 out of scope; collapse forced only for `discovered` families | [F7](../02-findings/07-commands-as-skills.md) |
| [E](E-harness-cli.md) | The `harness` CLI | `harness exec` is load-bearing, not convenience — everything is blocked on it | [F9](../02-findings/09-not-a-dag.md) [F10](../02-findings/10-plugin-root-insufficient.md) |
| [F](F-git-mechanics.md) | Git mechanics | `git filter-repo`, not `subtree split`; clone per pack; never re-vendor | — |
| [G](G-repo-and-marketplace-topology.md) | Repo + marketplace topology | `core` separate + pinned by `ref`/`sha`; everything else mono; core owns the rules defaults | [F1](../02-findings/01-multi-runtime.md) |
| [H](H-spec-format-and-grammar.md) | Bound the expression language | The container is arbitrary; the grammar is the risk. Compose a string, never decompose one | — |
| [I](I-authoring-tooling.md) | Authoring tooling | JSON Schema + taplo + `spec-gate.sh` + `harness workflow`; four feedback channels instead of one | — |
| [J](J-emitter-implementation.md) | **How to build the emitters** | One Node front end, two printers; goldens then stub-agent runs; the bounded grammar is what keeps it small | [F2](../02-findings/02-divergent-hand-ports.md) |

## The two independent tracks

These do not all belong to one project. **A / H / I / J** are the *workflow-spec* track — they can
proceed with no repo surgery at all, and [step A1](../05-steps/a1-pilot-eviction.md) is exactly that
bet. **B / C / D / E / F / G** are the *packaging* track; it needs [E](E-harness-cli.md) first, and
delivers nothing observable until it finishes.

The [steps index](../05-steps/README.md) enforces the split: track A is A0–A5, track B is B0–B14,
and there is exactly one join — [A3](../05-steps/a3-emitters.md) must emit `wiki-audit` before
[B9](../05-steps/b9-extract-knowledge.md) extracts `knowledge`. Rev 4 added
[J](J-emitter-implementation.md) because A's "per-host emitters" had a design and no builder.
