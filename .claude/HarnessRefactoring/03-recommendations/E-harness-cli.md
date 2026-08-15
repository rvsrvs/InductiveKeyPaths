# E — The `harness` CLI

*Plan §4.5.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F10 — cross-pack refs have no mechanism](../02-findings/10-plugin-root-insufficient.md) ·
[F9 — the packs are not a DAG](../02-findings/09-not-a-dag.md) ·
[F3 — the classifier](../02-findings/03-portability-classifier.md)

```text
harness exec <script> [args…]       # resolve + run a script from whichever pack owns it
harness new <archetype> <name>      # scaffold repo + wire pack set
harness pack add|rm <pack>          # edit this project's settings.json opt-ins
harness pack list                   # installed vs available, with versions
harness pack split <glob> <newrepo> # extract into a new pack, history intact
harness sync [--grok|--claude]      # materialise pack trees into .grok/ and .claude/
harness graph [--mermaid]           # pack DAG + unmet dependencies:
harness link <projectA> <projectB>  # declare/inspect project dependency edges
harness vendor pull <pack>          # fetch upstream, show diff vs fork, never auto-merge
harness doctor                      # relocatability + parity + invocation + dangling refs
harness doctor --cycles             # cross-pack edge set; fails on an inverted or cyclic edge
harness doctor --sync-drift         # installed pack version vs the stamp in .grok/
```

**`harness exec` is the load-bearing command, not a convenience.** It is the answer to
[§3.10](../02-findings/10-plugin-root-insufficient.md): it resolves a script to its owning pack and
fails loudly naming a missing one. Everything else in the refactor is blocked on it, because
`${CLAUDE_PLUGIN_ROOT}` cannot express a cross-pack reference and ~26 call sites need one.

**It resolves in four arms, and the first two are not optional:**

```text
1. $HARNESS_DEV_ROOT, if set          → <root>/.claude/scripts/, <root>/.claude/skills/*/scripts/
2. the enclosing git repo's worktree  → .claude/scripts/, .claude/skills/*/scripts/
3. the installed pack set             → the plugin cache, via installed_plugins.json
4. fail, naming the pack that would have owned it
```

Arms 1–2 are working-tree mode. Without them, [B2](../05-steps/b2-relocatability.md) rewrites every
call site to a form that resolves to nothing until [B7](../05-steps/b7-extract-core.md) — weeks
later. They also remain the way you develop a pack after extraction. Add
`harness exec --which <script>`, printing the resolved path and the arm that produced it.

`harness` reaches `PATH` two ways: `core/bin/harness` is auto-prepended by Claude Code (free, but
[empirical](../08-native-mechanisms.md)), and a `~/.local/bin` symlink covers Grok Build and
QuillCode, which get no injection. Both, or the multi-runtime premise is fiction.

Build order: [B0](../05-steps/b0-harness-exec.md) `harness exec` alone; then
[B6](../05-steps/b6-doctor-and-split.md) `harness doctor` (= `check-portability.sh` +
`check-workflow-parity.sh` + a dangling-reference sweep + an invocation check + the cycle check) and
`harness pack split`. Both before the first extraction. `harness sync` is `portable-pack`'s
`deploy.sh` retargeted, not new code.

**One check the earlier draft listed is now unnecessary:** unmet `requires:`. `plugin.json` has a
native `dependencies` array ([§8](../08-native-mechanisms.md)), so the pack graph is declared and
resolved by the harness rather than by this CLI.

## Other obligations landed on this CLI elsewhere in the plan

| Obligation | Source |
|---|---|
| No `.sh` carries a hardcoded interpreter path | [F6](../02-findings/06-homebrew-prefix.md) |
| No artifact contains `rev-parse --show-toplevel` | [F10](../02-findings/10-plugin-root-insufficient.md) |
| Regenerate / emit the executable index from the installed pack set | [F11](../02-findings/11-executable-index.md) |
| `--sync-drift` against the `.grok/` provenance stamp | [Rec B](B-pack-repos.md) |
| Validate the bounded spec grammar (with `spec-gate.sh`) | [Rec H](H-spec-format-and-grammar.md) · [Rec I](I-authoring-tooling.md) |
| `harness workflow add-step\|add-phase\|set-return` structural mutations | [Rec I](I-authoring-tooling.md) |
| Concatenate core rules + project rules, in that order | [Rec G](G-repo-and-marketplace-topology.md) |
| Shell out to `git filter-repo` for `pack split` | [Rec F](F-git-mechanics.md) |
| Possibly *run* a workflow against stub agents | [Rec A](A-workflows-orchestrate.md) · [Rec J](J-emitter-implementation.md) |
| Assert `<pack>/bin` is still on `PATH`, and that the cache layout still matches arm 3 | [§8 — both are empirical](../08-native-mechanisms.md) |
| Flag unqualified cross-pack skill references (`skill-review` vs `meta:skill-review`) | [§8](../08-native-mechanisms.md) · [B3](../05-steps/b3-frontmatter-axes.md) |

---

**Leads to:** [Steps B0, B1, B5, B6](../05-steps/README.md)
**Audit:** [H1 — resolution adopted](../audit/02-design-holes.md#h1--cross-pack-resource-resolution-has-no-mechanism-blocker)
