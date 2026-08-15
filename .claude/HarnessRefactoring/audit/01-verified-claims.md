# Audit §1 — Claims verified correct

*REVIEW-FINDINGS §1.* Up: [Audit index](README.md) · [Map](../README.md)

Re-derived and confirmed unchanged:

| Claim | Plan § | Package location | Verified |
|---|---|---|---|
| 71 skills / 13 JS / 13 Rhai / 61 scripts / 44 libs / 240 `.sh` / 805 tracked | 2 | [current state](../01-current-state.md) | ✅ exact |
| 5 skills declare `portable:`; 19 document a `/name` signature | 2 | [current state](../01-current-state.md) | ✅ exact |
| 5 `.grok/rules/*.md` | 3.1 | [F1](../02-findings/01-multi-runtime.md) | ✅ exact |
| Parity gate compares only `meta.name`, `meta.description`, ordered phase titles | 3.2 | [F2](../02-findings/02-divergent-hand-ports.md) | ✅ `check-workflow-parity.sh:86–108` |
| 0 deterministic ops across all 13 Rhai files | 3.2 | [F2](../02-findings/02-divergent-hand-ports.md) | ✅ exact |
| JS/Rhai line counts for the 5 tabled workflows | 3.2 | [F2](../02-findings/02-divergent-hand-ports.md) | ✅ all 10 figures exact |
| Every `SCOPE=project` verdict comes from `OWN_RESOURCE_TOPLEVEL_REF` | 3.3 | [F3](../02-findings/03-portability-classifier.md) | ✅ 42 project (all one finding) / 29 portable |
| 240 of 240 `.sh` hardcode `/opt/homebrew`; 829 total refs | 3.6 | [F6](../02-findings/06-homebrew-prefix.md) | ✅ 240 files; 240+438+151=829 |
| pfw: 20 skills, 4,767 prose lines, 0 executables, consumed as 20 symlinks | 3.8 | [F8](../02-findings/08-third-party-skills.md) | ✅ exact |
| ~~`plugin.json` has no dependency field~~ | 7.2 | [§7.2](../06-reference-schemas.md#72-pluginjson--at-packclaude-pluginpluginjson) | ❌ **withdrawn** — see below |
| Three marketplace `source` forms; optional `renames` | 7.1 | [§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) | ✅ all three plus `renames` found in `claude-plugins-official` |
| `git-filter-repo` is the right tool and is installed | 4.6 | [Rec F](../03-recommendations/F-git-mechanics.md) | ✅ `/opt/homebrew/bin/git-filter-repo` |
| bash 5 available | 3.6 | [F6](../02-findings/06-homebrew-prefix.md) | ✅ 5.3.15 |
| `session-subagent-audit.sh` fan-in = 17 | 3.5 | [F5](../02-findings/05-shared-script-layer.md) | ✅ |

Reproduction: `ls -d skills/*/ | wc -l`, `check-workflow-parity.sh`, the
[§2 loop](../01-current-state.md) over `check-portability.sh`, and `python3 -c "import json…"` over
each installed `marketplace.json`.

## The one withdrawn claim

"`plugin.json` has no dependency field" was checked by reading 40 installed manifests and observing
that none carried one. That establishes that nobody *uses* the field — not that the schema lacks it.
`claude plugin validate --strict` accepts `"dependencies": ["core@rvs-harness"]` silently while
warning on any genuinely unknown key, and rejects the object form with a type error. Full evidence in
[§7](07-second-review.md#a1--pluginjson-does-have-a-dependencies-field-changes-the-design); the
consequence is in [§8](../08-native-mechanisms.md).

**The method lesson, for the next pass over this package:** *absence from a corpus is not absence
from a schema.* Where a claim is about what the toolchain permits, probe the validator.
