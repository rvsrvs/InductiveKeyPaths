# E — The `harness` CLI

*Plan §4.5.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F10 — cross-pack refs have no mechanism](../findings/10-plugin-root-insufficient.md) ·
[F9 — the packs are not a DAG](../findings/09-not-a-dag.md) ·
[F3 — the classifier](../findings/03-portability-classifier.md)

```text
harness exec <script> [args…]       # resolve + run a script from whichever pack owns it
harness new <archetype> <name>      # scaffold repo + wire pack set
harness pack add|rm <pack>          # edit this project's settings.json opt-ins
harness pack list                   # installed vs available, with versions
harness pack split <glob> <newrepo> # extract into a new pack, history intact
harness sync [--grok|--claude]      # materialise pack trees into .grok/ and .claude/
harness graph [--mermaid]           # pack DAG + unmet requires:
harness link <projectA> <projectB>  # declare/inspect project dependency edges
harness vendor pull <pack>          # fetch upstream, show diff vs fork, never auto-merge
harness doctor                      # relocatability + parity + invocation + dangling refs
harness doctor --cycles             # cross-pack edge set; fails on an inverted or cyclic edge
harness doctor --sync-drift         # installed pack version vs the stamp in .grok/
```

**`harness exec` is the load-bearing command, not a convenience.** It is the answer to
[§3.10](../findings/10-plugin-root-insufficient.md): it resolves a script to its owning installed
pack and fails loudly naming the missing pack. Everything else in the refactor is blocked on it,
because `${CLAUDE_PLUGIN_ROOT}` cannot express a cross-pack reference and 44 skills currently need
one.

Build order: `harness exec`, then `harness doctor` (= `check-portability.sh` +
`check-workflow-parity.sh` + a dangling-reference sweep + an invocation check + the cycle check),
then `harness pack split`. All three before the first extraction.
`harness sync` is `portable-pack`'s `deploy.sh` retargeted, not new code.

## Other obligations landed on this CLI elsewhere in the plan

| Obligation | Source |
|---|---|
| No `.sh` carries a hardcoded interpreter path | [F6](../findings/06-homebrew-prefix.md) |
| No artifact contains `rev-parse --show-toplevel` | [F10](../findings/10-plugin-root-insufficient.md) |
| Regenerate / emit the executable index from the installed pack set | [F11](../findings/11-executable-index.md) |
| `--sync-drift` against the `.grok/` provenance stamp | [Rec B](B-pack-repos.md) |
| Validate the bounded spec grammar (with `spec-gate.sh`) | [Rec H](H-spec-format-and-grammar.md) · [Rec I](I-authoring-tooling.md) |
| `harness workflow add-step\|add-phase\|set-return` structural mutations | [Rec I](I-authoring-tooling.md) |
| Concatenate core rules + project rules, in that order | [Rec G](G-repo-and-marketplace-topology.md) |
| Shell out to `git filter-repo` for `pack split` | [Rec F](F-git-mechanics.md) |
| Possibly *run* a workflow against stub agents | [Rec A](A-workflows-orchestrate.md) |

---

**Leads to:** [Sequence steps 1, 5, 6](../05-migration-sequence.md)
**Audit:** [H1 — resolution adopted](../audit/02-design-holes.md#h1--cross-pack-resource-resolution-has-no-mechanism-blocker)
