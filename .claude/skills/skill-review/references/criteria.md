# Skill Review Criteria

## Two vocabularies — do not conflate

| Vocabulary | Members | Role |
|---|---|---|
| **Quality dimensions (trade-offs)** | discoverability, usability, token efficiency, improvability | Authoring judgment in `skill-creator`. They compete; optimizing one often costs another. **Not** Must-fix gates and **not** scored by this review. |
| **Enforceable rules** | structure; description (SDO); body style; body content; interface over examples; resource focus & altitude; workflow shape (graphy-ness); complexity (scriptability + decomposition); verification-trigger reliability | Threshold/conformance checks. They do not trade off — a skill either meets them or gets findings. |

Do not call a rule family a "quality dimension." Do not invent Must-fix findings for the four
trade-offs.

Assume nothing about the skill's quality until it has been read. Run
`git rev-parse --show-toplevel` to establish `ROOT`; use absolute paths prefixed with `ROOT`.

## Standard references to load first

Load these as the **standard** (not review targets):

1. `<ROOT>/.claude/skills/skill-creator/SKILL.md` — four quality dimensions, SDO rules, body style, structure, and word budget.
2. `<ROOT>/.claude/skills/skill-creator/references/sdo.md` and `<ROOT>/.claude/skills/skill-creator/references/failure-type-matching.md`.

Then read the target `SKILL.md` and every file under its `references/`, `scripts/`, and
`assets/` directories (review targets, not standards).

## Signals key reference

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" <name-or-path>
```

| Keys | Rule family |
|---|---|
| `FRONTMATTER_PRESENT`, `NAME_MATCHES_DIR`, `DESCRIPTION_PRESENT`, `UNREFERENCED_RESOURCES` | Structure |
| `DESC_CHARS`, `DESC_THIRD_PERSON`, `DESC_NUANCE_HITS` | Description (SDO) |
| `SECOND_PERSON_HITS` | Body style |
| `BODY_WORDS`, `STEP_LABELS`, `STEP_SEQUENCE_OK`, `MAX_TABLE_ROWS`, `SECTIONS_OVER_300_WORDS` | Body content (map-not-a-manual) |
| `SHELL_FENCE_BLOCKS`, `SHELL_COMMAND_LINES`, `REPEATABLE_TOOL_HITS` | Body content (repeatable-process) |
| `SCRIPTABILITY_RUN`, `NUMBERED_LIST_MAXRUN` | Complexity (scriptability + numbered-list smell) |
| `AGENT_DISPATCH_HITS`, `LOOP_LANGUAGE_HITS`, `FANOUT_HELPER_REFS`, `AGENT_DETERMINISM_HINTS` | Workflow shape |
| `VALE_IMPERATIVE`, `VALE_FILLER`, `VALE_LEADINS`, `VALE_AMBIGUOUSREFS`, `VALE_TERMINOLOGY`, `VALE_ERRORS`, `VALE_WARNINGS` | Prose (body style + correctness) |
| `SECTION_COUNT`, `MAX_HEADING_DEPTH`, `PROSE_BRANCH_COUNT`, `RESOURCE_COUNT`, `INVOCATION_FANOUT` | Complexity (decomposition + promotion) |
| `PORTABILITY_SELF_TOPLEVEL_REFS`, `PORTABILITY_SKILLDIR_IN_SCRIPT` | Portability |

Signals are heuristic — a hit is a candidate, not a verdict. Absent or zero signals still
require reading the rule family they map to.

## Rule families

| Rule family | File |
|---|---|
| Structure | `references/rules/structure.md` |
| Description (SDO) | `references/rules/sdo.md` |
| Body style | `references/rules/body-style.md` |
| Body content | `references/rules/body-content.md` |
| Interface over examples | `references/rules/interface.md` |
| Bundled-resource focus and altitude | `references/rules/resources.md` |
| Workflow shape (graphy-ness) | `references/rules/graphy-ness.md` |
| Complexity | `references/rules/complexity.md` |
| Verification-trigger reliability | `references/rules/verification-trigger.md` |
| Portability | `references/rules/portability.md` |
| Test coverage | `references/rules/test-coverage.md` |

To change any rule threshold, edit the target rule file under `references/rules/`.
Keep `RULE_FAMILIES` in `skill-review.js` and `skill-review.rhai` in lockstep with the
filenames here (verified by `scripts/check-rule-families-sync.sh`).
