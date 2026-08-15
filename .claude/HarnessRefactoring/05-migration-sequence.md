# Migration sequence

*Plan §6.* Up: [Map](README.md)

Ordered — each step depends on the one before. Revised in review: a pilot moved to the front, three
prerequisite steps inserted before the first extraction, and hooks given a step of their own.

```mermaid
graph TD
  S0["0 · Pilot: evict issue-compliance-check<br/>in place, no repo surgery"]
  S1["1 · Break the 9 cross-pack edges<br/>+ build harness exec"]
  S2["2 · Fix relocatability<br/>to plugin-root / harness exec"]
  S3["3 · Declare tier / pack / invocation<br/>on all 71"]
  S4["4 · Create both repos<br/>+ empty marketplace"]
  S5["5 · Prove the loop<br/>throwaway 2-pack test"]
  S6["6 · Build harness doctor<br/>+ pack split"]
  S7["7 · Extract core<br/>own repo, pinned by ref"]
  S8["8 · Migrate hooks<br/>into core/hooks.json"]
  S9["9 · Extract knowledge<br/>1 workflow pair"]
  S10["10 · Extract vcs, swift,<br/>meta, plan-lifecycle"]
  S11["11 · Evict remaining<br/>deterministic logic"]
  S12["12 · Split commands<br/>out of skills"]
  S13["13 · Collapse families"]
  S14["14 · Retarget portable-pack<br/>+ archetypes"]

  S0 --> S1 --> S2 --> S3 --> S4 --> S5 --> S6 --> S7 --> S8 --> S9 --> S10 --> S11 --> S12 --> S13 --> S14
```

0. **Pilot the eviction, in place, before touching anything structural.** Take
   `issue-compliance-check` (88 JS lines), write `scripts/issue-compliance-eval.sh` to the
   [§7.5](06-reference-schemas.md#75-worked-example--a-workflow-spec) contract, cut the JS to 2 agent
   calls, re-port the Rhai against the same script, add bats coverage. About a day. It closes a live
   defect — today the Rhai lets *the model* decide compliance from prose — and it proves the "scripts
   decide, workflows orchestrate" thesis before you spend weeks on repo surgery that delivers no
   behaviour change. Steps 1–10 are pure structure; if the project stalls in there, this is the one
   thing you will be glad you did first.
   → [F2](findings/02-divergent-hand-ports.md) · [Rec A](recommendations/A-workflows-orchestrate.md)
1. **Break the nine cross-pack edges and build `harness exec`.**
   [F9](findings/09-not-a-dag.md) + [F10](findings/10-plugin-root-insufficient.md). Move
   `check-portability.sh`, `decision-signals.sh`, `skill-signals.sh` into `core/scripts/`; resolve
   `core → plan-archive`; reissue the dual-dispatch template. Nothing below is safe until the graph
   in [Rec B](recommendations/B-pack-repos.md) is actually true.
2. **Fix relocatability.** Rewrite own-resource refs to `${CLAUDE_PLUGIN_ROOT}/…` (or
   `${CLAUDE_SKILL_DIR}`, already used by 9 skills) and cross-pack refs to `harness exec`. Mechanical
   only for the first class — the second needed step 1 first.
   → also covers the out-of-scope skills `law-verify` / `vision-consistency-review`
   ([Rec D](recommendations/D-command-split-and-collapse.md))
3. **Declare `tier`, `pack`, `invocation` under `metadata:` on all 71.** Cheap and reversible.
   `invocation` needs judgment, not a script. The pack assignment is already derived in
   [Rec B](recommendations/B-pack-repos.md).
   → [Rec C](recommendations/C-frontmatter-axes.md)
4. **Create the two repos and a marketplace that lists nothing.** `plugins: []` is valid and
   installable. Stand it up *before* moving a skill, so there is somewhere correct to relocate to.
   → [Rec G](recommendations/G-repo-and-marketplace-topology.md) · [§7.1](06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson)
5. **Prove the loop with two throwaway packs.** Not one — the one-skill case only tests
   `${CLAUDE_PLUGIN_ROOT}`, which was never the risk. Make pack B call a script in pack A via
   `harness exec` and register one hook, then confirm both resolve *from the cache*, not your source
   tree. This is the cheapest possible test of the two things that can invalidate steps 7–10.
   (Interactive: `/plugin marketplace add`, `/plugin install` — run from a terminal `claude` session.)
6. **Build `harness exec`, `harness doctor` and `harness pack split`.** Doctor must include
   `--cycles`, or step 1's work silently regresses on the first new skill.
   → [Rec E](recommendations/E-harness-cli.md)
7. **Extract `core` into its own repo; pin it from the marketplace.** Tag `v0.1.0`, reference by
   `git-subdir` with explicit `ref` **and** `sha`. Exercises the harder source form while the pack
   is small.
8. **Migrate the hooks.** All 5 declarations in `.claude/settings.json` (PreToolUse ×3, SessionStart,
   PostToolUse) move to `core/hooks/hooks.json` with handlers under `core/hooks-handlers/`.
   `$CLAUDE_PROJECT_DIR` → `${CLAUDE_PLUGIN_ROOT}` is a semantic change, not a rename — it repoints
   from project tree to plugin cache, so verify each handler still finds its inputs. **Delete the
   project-level declarations in the same commit:** project settings hooks and plugin hooks both
   fire, so a partial migration double-runs every guard.
   → also carries the executable-index fix ([F11](findings/11-executable-index.md)) ·
   [§7.4](06-reference-schemas.md#74-hookshooksjson)
9. **Extract `knowledge`.** Most independent; exactly one workflow pair (`wiki-audit`) — proves the
   multi-runtime split and the relative-path source form.
10. **Extract `vcs`, `swift`, `meta`, then `plan-lifecycle`.** Last: most skills, deepest coupling,
    depends on `vcs`.
11. **Evict the remaining deterministic logic.** 154 decision sites and 20 regex literals → bash
    scripts with bats coverage; re-port Rhai against those scripts. Now done inside each pack repo,
    following the pattern step 0 established. Worth doing even if no emitter is ever written.
12. **Split commands out of skills, per pack.** Apply the
    [Rec D](recommendations/D-command-split-and-collapse.md) table, emitting the native
    `disable-model-invocation` / `argument-hint` / `allowed-tools` fields. After extraction, because
    conversion requires `references/`/`scripts/` to have moved to pack level.
13. **Collapse families, one pack at a time.** Forced for `discovered`; optional for `explicit`.
    Last, because it changes names and therefore what `enabledPlugins` resolves to.
14. **Retarget `portable-pack`; write the archetypes.** Then validate by running
    `harness new swiftui-app` and building something real.

---

**Audit:** [gaps closed — why steps 0, 5 and 8 look like this](audit/04-gaps-closed.md)
