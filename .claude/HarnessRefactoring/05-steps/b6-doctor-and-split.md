# B6 · `cc-harness doctor` and `cc-harness pack split`

*Track B, step 6. Was sequence step 6, minus the duplicated `cc-harness exec` — that is
[B0](b0-harness-exec.md).* Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [B5](b5-prove-the-loop.md), because B5 tells you how much `doctor` has to do.
If `dependencies` turns out to be genuinely transitive, the unmet-requires check is unnecessary.

**Action**

`cc-harness doctor` is an aggregate, not new logic — `check-portability.sh`, `check-workflow-parity.sh`,
a dangling-reference sweep, an invocation check and the cycle check. Build these:

| Check | Why | Source |
|---|---|---|
| `--cycles` | without it, [B1](b1-break-edges.md)'s work silently regresses on the first new skill | [F9](../02-findings/09-not-a-dag.md) |
| no `.sh` carries a hardcoded interpreter path | [F6](../02-findings/06-homebrew-prefix.md) | Rec E |
| no artifact contains `rev-parse --show-toplevel` | [F10](../02-findings/10-plugin-root-insufficient.md) | Rec E |
| `RELOCATABLE=yes\|no` + a new `CROSS_PACK_REF` finding | the classifier is blind to the actual blocker | [F3](../02-findings/03-portability-classifier.md) |
| `--sync-drift` against the `.grok/` provenance stamp | otherwise a pack upgrade leaves every project stale | [Rec B](../03-recommendations/B-pack-repos.md) |
| **`<pack>/bin` really is on `PATH`, and the first `harness` on `PATH` matches the installed `core` version** | the presence is documented, the order is empirical; the symlink and the pack copy must not drift apart | [§8](../08-native-mechanisms.md) |
| Grok-side unmet dependency (`~/.grok/config.toml` enables a pack whose `dependencies` are not enabled) | Grok has no `dependencies` field | [Rec E](../03-recommendations/E-harness-cli.md) |
| `workflow-emit` builds and reports its version | `sync` depends on it | [Rec J](../03-recommendations/J-emitter-implementation.md) |
| **the plugin cache layout still matches arm 3** | same reason | [§8](../08-native-mechanisms.md) |
| unqualified cross-pack skill references | [B3](b3-frontmatter-axes.md)'s sweep needs an enforcer | [SR-B7](../audit/07-second-review.md#b7--extraction-renames-every-skill-and-command-and-nothing-accounts-for-it) |

The last three are new relative to [Rec E](../03-recommendations/E-harness-cli.md), and the two
marked in bold are the ones that convert an undocumented convention into a loud failure rather than a
silent one.

Also in this step, because [B8](b8-migrate-hooks.md) and [B9](b9-extract-knowledge.md) call it:
**`cc-harness sync`**, which is `portable-pack`'s `deploy.sh` retargeted (manifest walk, write-scope
fence, provenance stamp, its 2 bats suites). Its jobs, all idempotent: (1) run `emitters/grok.sh` over
every installed pack's specs and write the `.rhai` into `~/.grok/workflows/` for user-scope packs or
`<repo>/.grok/workflows/` for project-scope packs, maintaining a `.gitignore` there listing exactly the
files it wrote; (2) concatenate `core/rules/*` with the project's own rules, core first; (3) merge
every installed pack's `index.yaml` into `.claude/scripts/INDEX.md`; (4) materialise `.githooks/` and
set `core.hooksPath` when unset. Claude-side workflows are **not** a sync job — the pack ships them.
`sync` builds `workflow-emit` on demand ([Rec J](../03-recommendations/J-emitter-implementation.md)).

`cc-harness pack split` shells out to `git filter-repo` — repeated `--path` args, because packs span
multiple non-adjacent directories ([Rec F](../03-recommendations/F-git-mechanics.md)). Do **not** use
`git subtree split`; it takes exactly one prefix.

**Done when**

```bash
cc-harness doctor                      # exits 0 on the current tree
cc-harness doctor --cycles             # exits 0; deliberately re-add a core→meta ref and it exits 1
cc-harness pack split --dry-run 'skills/wiki-*' /tmp/throwaway-knowledge   # lists the right paths
cc-harness sync --dry-run              # lists what it would write, writes nothing, exits 0
```

**Back out by** — additive; nothing consumes `doctor` until you wire it into a gate.

**Size** — 3–5 days.

---

**Reads:** [Rec E](../03-recommendations/E-harness-cli.md) ·
[Rec F](../03-recommendations/F-git-mechanics.md) ·
[§8 native mechanisms](../08-native-mechanisms.md)
