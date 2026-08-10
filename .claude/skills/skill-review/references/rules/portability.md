# Portability

**Canonical rulebook:** `skill-creator/references/resource-resolution.md` — the single source
of truth for the five resolution buckets, the derived-scope algorithm, the declared-contract
semantics, and the closure definition. `portability.md` contains thresholds only; do not restate
the rulebook here.

## Thresholds

| Signal | Threshold | Severity |
|---|---|---|
| `PORTABILITY_SELF_TOPLEVEL_REFS > 0` | Any own-resource `$(git rev-parse --show-toplevel)/.claude/skills` or `$(git rev-parse --show-toplevel)/.claude/scripts` reference in a `portable`-declared skill is a Must-fix contradiction; in an undeclared skill it is a Should fix. | **Must fix** (declared portable); **Should fix** (undeclared) |
| `PORTABILITY_SKILLDIR_IN_SCRIPT > 0` | `${CLAUDE_SKILL_DIR}` inside a `.sh` file — the variable is not exported to the shell environment. Always a Must fix regardless of declaration. | **Must fix** |
| Closure violation (portable-declared artifact depends on a project-bound artifact) | Transitive dependency chain breaks portability. | **Must fix** |

## Rule summary

A skill is **portable** iff:

1. It uses Bucket 1–4 (never Bucket 5) mechanisms for its own resources.
2. Every artifact it transitively invokes also satisfies condition 1.
3. No bundled `.sh` file contains `${CLAUDE_SKILL_DIR}`.

A `portable: true` frontmatter declaration is an optional checked contract — a
declared-portable skill that derives project-bound scope is a Must-fix contradiction.
Undeclared artifacts are derive-and-report only; own-resource toplevel refs are Should fix.

See `resource-resolution.md` for the correct resolution mechanism per bucket (Bucket 1:
`${CLAUDE_SKILL_DIR}`; Bucket 2: `BASH_SOURCE`; Bucket 3: `${CLAUDE_SKILL_DIR}/../`;
Bucket 4: `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/`; Bucket 5: `git rev-parse`).
