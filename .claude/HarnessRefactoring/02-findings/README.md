# Findings — what the tree actually looks like

*Plan §3, one file per finding.* Up: [Map](../README.md)

Four of these (F9–F11 plus the correction inside F3) were found during
[adversarial review](../audit/README.md) and are the reason the
[steps](../05-steps/README.md) gained three steps before the first extraction.

| # | Finding | One line | Severity |
|---|---|---|---|
| [F1](01-multi-runtime.md) | This is a multi-runtime system | 13 `.js` + 13 `.rhai` + 5 rules files; plugins can't see `.grok/` | shapes the architecture |
| [F2](02-divergent-hand-ports.md) | Hand-ports diverged; the gate can't see it | 154 decision sites in JS, **0** in Rhai; parity gate compares only names | live defect |
| [F3](03-portability-classifier.md) | Classifier measures the wrong axis | all 42 `project` verdicts are one path-hygiene finding; blind to cross-pack | wrong instrument |
| [F4](04-six-clusters.md) | Six clusters, not three | `plan-lifecycle` is a methodology, not a project | structural |
| [F5](05-shared-script-layer.md) | The shared-script layer makes splitting hard | 49 skills call shared scripts, 44 via `git rev-parse` | makes `core` mandatory |
| [F6](06-homebrew-prefix.md) | One Homebrew prefix hardcoded 829 times | Intel prefix + stripped `PATH` in hook context | mostly moot, one real fix |
| [F7](07-commands-as-skills.md) | 19 skills are commands in disguise | full `/name` signature, 17 parse args from prose | ergonomics |
| [F8](08-third-party-skills.md) | Third-party skills arrive under-engineered | 20 pfw skills: 4,767 prose lines, 0 executables, all symlinks | motivates `vendor` tier |
| [F9](09-not-a-dag.md) | **The packs are not a DAG** | 9 cross-pack edges, 3 cycles, `core →` two packs above it | **blocker** |
| [F10](10-plugin-root-insufficient.md) | **`${CLAUDE_PLUGIN_ROOT}` doesn't reach across packs** | ~26 call sites need a cross-pack ref; no variable exists | **blocker** |
| [F11](11-executable-index.md) | The executable index doesn't survive extraction | generated 76-entry catalog + SessionStart hook, all three parts break | blocker for [B8](../05-steps/b8-migrate-hooks.md) |

## Reading order if you only read three

[F9](09-not-a-dag.md) → [F10](10-plugin-root-insufficient.md) → [F2](02-divergent-hand-ports.md).
The first two decide whether extraction is even possible; the third is the defect the whole
"scripts decide, workflows orchestrate" thesis exists to close.
