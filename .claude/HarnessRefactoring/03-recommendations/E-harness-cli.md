# E — The `harness` CLI

*Plan §4.5.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F10 — cross-pack refs have no mechanism](../02-findings/10-plugin-root-insufficient.md) ·
[F9 — the packs are not a DAG](../02-findings/09-not-a-dag.md) ·
[F3 — the classifier](../02-findings/03-portability-classifier.md)

```text
cc-harness exec <script> [args…]       # resolve + run a script from whichever pack owns it
cc-harness new <archetype> <name>      # scaffold repo + wire pack set
cc-harness pack add|rm <pack>          # edit this project's settings.json opt-ins
cc-harness pack list                   # installed vs available, with versions
cc-harness pack split <glob> <newrepo> # extract into a new pack, history intact
cc-harness sync                        # Grok workflows → ~/.grok or <repo>/.grok; rules; INDEX.md; .githooks/
cc-harness graph [--mermaid]           # pack DAG + unmet dependencies:
harness link <projectA> <projectB>  # declare/inspect project dependency edges
cc-harness vendor pull <pack>          # fetch upstream, show diff vs fork, never auto-merge
cc-harness doctor                      # relocatability + parity + invocation + dangling refs
cc-harness doctor --cycles             # cross-pack edge set; fails on an inverted or cyclic edge
cc-harness doctor --sync-drift         # installed pack version vs the stamp in .grok/
```

**`cc-harness exec` is the load-bearing command, not a convenience.** It is the answer to
[§3.10](../02-findings/10-plugin-root-insufficient.md): it resolves a script to its owning pack and
fails loudly naming a missing one. Everything else in the refactor is blocked on it, because
`${CLAUDE_PLUGIN_ROOT}` cannot express a cross-pack reference and ~26 call sites need one.

**It resolves in four arms, and the first two are not optional:**

```text
1. $CC_HARNESS_DEV_ROOT, if set          → <root>/.claude/scripts/, <root>/.claude/skills/*/scripts/
2. the enclosing git repo's worktree  → .claude/scripts/, .claude/skills/*/scripts/
3. the installed pack set             → the plugin cache, via installed_plugins.json
4. fail, naming the pack that would have owned it
```

Arms 1–2 are working-tree mode. Without them, [B2](../05-steps/b2-relocatability.md) rewrites every
call site to a form that resolves to nothing until [B7](../05-steps/b7-extract-core.md) — weeks
later. They also remain the way you develop a pack after extraction. Add
`cc-harness exec --which <script>`, printing the resolved path and the arm that produced it.

`harness` reaches `PATH` two ways: a `~/.local/bin` symlink (all three runtimes; the route that wins
on this machine because `~/.local/bin` precedes the plugin dirs), and `core/bin/cc-harness`, which
Claude Code **appends** to the Bash tool's `PATH` for every enabled plugin (documented, order
[empirical](../08-native-mechanisms.md)) — the fallback on a machine without the symlink. Do the
symlink; without it Grok Build and QuillCode have no route at all and the multi-runtime premise is
fiction. `cc-harness doctor` checks that whichever copy `PATH` resolves first is the same version as the
installed `core`.

Build order: [B0](../05-steps/b0-harness-exec.md) `cc-harness exec` alone; then
[B6](../05-steps/b6-doctor-and-split.md) `cc-harness doctor` (= `check-portability.sh` +
`check-workflow-parity.sh` + a dangling-reference sweep + an invocation check + the cycle check) and
`cc-harness pack split`. Both before the first extraction. `cc-harness sync` is `portable-pack`'s
`deploy.sh` retargeted, not new code, and it is also built in [B6](../05-steps/b6-doctor-and-split.md)
— [B8](../05-steps/b8-migrate-hooks.md) (index, `.githooks/`) and [B9](../05-steps/b9-extract-knowledge.md)
(Grok workflows) both call it. Claude-side workflows need no sync: the pack ships them
([§9.5](../09-target-state.md#95-workflows--the-one-component-that-still-needs-sync)).

**Cross-pack *reference* reads go through the same door.** One [F9](../02-findings/09-not-a-dag.md)
edge is a skill reading a document in another pack (`workflow-review` →
`coding-standards/references/workflow/…`). `cc-harness exec` runs scripts, so that call becomes
`cc-harness exec resolve-coding-standard.sh <name>` — the `standards` pack already ships that resolver
([Rec B](B-pack-repos.md#standards--the-cross-cutting-pack)). No new verb is needed as long as every
pack that exposes documents also exposes a resolver script; `doctor`'s dangling-reference sweep is
what tells you when one does not.

**No unmet-requires check is needed:** `plugin.json` has a native `dependencies` array and the
docs say Claude Code "auto-installs required plugins and enables them transitively"
([§8](../08-native-mechanisms.md)), so the pack graph is declared in the manifests and resolved by
the harness rather than by this CLI. Grok Build has no such field — packs are enabled one by one in
`~/.grok/config.toml` — so `cc-harness doctor` keeps a *Grok-side* unmet-dependency check
([§9.7](../09-target-state.md#97-your-machine--every-scope-both-hosts)).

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
