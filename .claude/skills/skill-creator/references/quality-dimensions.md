# Quality Dimensions (Trade-offs)

Four design dimensions used when authoring. They pull against each other: improving one
often costs another. They are **judgment aids**, not checklist gates and not
`skill-review` thresholds.

Do not call `skill-review` rule families "the four dimensions."

| Dimension | Question | Typical tension |
|---|---|---|
| **Discoverability** | Will the agent select this skill for the right user intents? | Richer triggers vs. description bloat and false positives |
| **Usability** | Can an agent follow the skill and complete the task correctly? | More guidance vs. noise and conflicting instructions |
| **Token efficiency** | How much context does each progressive-disclosure level cost? | Completeness vs. a lean body and deferred references |
| **Improvability** | Can the skill evolve without rewrites or mechanism stuck in prose? | Flexible prose vs. scripts/workflows that hard-code a path |

Examples of the trade-off (not rules):

- Extra trigger phrases raise **discoverability** but can spend **token efficiency** in
  always-loaded metadata and invite false activations.
- Worked examples raise **usability** but cost **token efficiency** and can freeze bad
  patterns, hurting **improvability**.
- Extracting steps to `scripts/` can raise **token efficiency** and **improvability**
  while reducing in-prose **usability** if the agent still needs judgment the script
  cannot encode.

**Enforceable rules** (structure, SDO form, body style, body content, resource focus,
workflow shape, complexity) do **not** trade off. They are conformance checks in
`skill-review` → `references/criteria.md`. After drafting, run `/skill-review`.

## Common iterate fixes

Map each fix to a dimension when possible:

- Strengthen trigger phrases in description (**discoverability**)
- Move long sections from SKILL.md to `references/` (**token efficiency**,
  **improvability**)
- Remove nuance clauses; restructure as conditionals instead (**usability**, SDO)
- Re-run `/skill-review` after material edits (**enforceable rules**)
