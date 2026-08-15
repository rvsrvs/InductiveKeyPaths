# Source locations

*Plan §1.* Up: [Map](README.md)

| What | Path |
|---|---|
| Claude harness (skills, scripts, workflows, hooks) | `/Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/slot3/.claude/` |
| Grok harness (Rhai workflow mirrors + rules) | `/Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/slot3/.grok/` |
| Dual-runtime contract (authoritative) | `.grok/workflows/README.md` |
| Portability classifier | `.claude/skills/skill-review/scripts/check-portability.sh` — **moves to `core/scripts/` in [step 1](05-migration-sequence.md)** |
| Parity gate (JS ↔ Rhai) | `.claude/scripts/check-workflow-parity.sh` |
| Runtime detector | `.claude/scripts/detect-agent-harness.sh` |
| Deploy machinery (to be retargeted) | `.claude/skills/portable-pack/scripts/deploy.sh` |
| Third-party vendored skills (symlink targets) | `~/.pfw/skills/` → symlinked from `~/.claude/skills/pfw-*` |
| QuillCode (own harness, future ACP agent) | `/Users/rvs/Development/QuillCode` |
| QuillCode ACP/provider plan | `/Users/rvs/Development/QuillCode/PLAN-local-model-repurpose.md` |
| Installed marketplaces (schema reference) | `~/.claude/plugins/marketplaces/` |
| Worked example of a workflow spec | see [§7.5](06-reference-schemas.md#75-worked-example--a-workflow-spec) — rebuild if lost, it is small |

## Other artifacts named across the plan

| What | Path | Where it comes up |
|---|---|---|
| AST census script | `.claude/scripts/workflow-census.mjs` (acorn + acorn-walk) | [Rec A](recommendations/A-workflows-orchestrate.md) · [C1](audit/03-corrected-facts.md) |
| Generated executable index | `.claude/scripts/INDEX.md` (76 entries) | [F11](findings/11-executable-index.md) |
| Index builder | `.claude/scripts/build-executable-index.sh` | [F11](findings/11-executable-index.md) |
| SessionStart surfacing hook | `.claude/scripts/surface-executable-index.sh` | [F11](findings/11-executable-index.md) |
| JS syntax gate (model for `spec-gate.sh`) | `.claude/scripts/js-syntax-gate.sh` | [Rec I](recommendations/I-authoring-tooling.md) |
| Hook declarations to migrate (5) | `.claude/settings.json` | [step 8](05-migration-sequence.md) · [§7.4](06-reference-schemas.md#74-hookshooksjson) |
