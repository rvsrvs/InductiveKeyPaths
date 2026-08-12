# Description (SDO)

| Rule | Check |
|---|---|
| Third person — starts with "This skill should be used when…" | |
| Triggering conditions only — no workflow summary, no capability list | |
| No nuance clauses — no "Do NOT use when…" | |
| Under 500 characters | |
| `DESCRIPTION_TRIGGER_DENSITY=0` | Must fix — description contains no trigger phrases |

Flag violations as **Must fix**. Quote the offending text and provide a compliant rewrite.

## Semantic matching precision (conditional)

SDO format rules gate *form* but not *retrieval power*. When the skill body addresses **error resolution, debugging, or technology-specific workarounds** — recognizable by specific error strings, "use when you encounter…" trigger phrases, or named framework/API behaviors — the description must include at least one concrete trigger marker beyond the skill's own name and category:

- Exact error string or symptom pattern (e.g. `PrismaClientKnownRequestError`, `ENOENT: no such file`)
- Named tool, framework, command, or API referenced in the body
- Specific scenario or symptom that would not be obvious from the category name alone

A problem-solving skill whose description remains at category level (e.g. "This skill should be used when debugging database connections") when the body contains specific error strings is **Should fix**. This check does **not** apply to process/workflow skills (e.g. `code-review`, `git-commit`, `skill-review`) whose trigger IS a category, user action, or workflow stage — those descriptions are correct at category level.

## Vocabulary

- **retrieval power** — the probability that an agent presented with a candidate skill name will correctly locate this skill from memory or a `skills/` listing; higher = more discoverable.
- **problem-solving skill** — a skill whose body describes a reasoning or analytical process (e.g. diagnose, choose, design); contrast with **process/workflow skill** — a skill whose body describes a deterministic sequence of tool calls or script invocations.
