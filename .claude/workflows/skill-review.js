export const meta = {
  name: 'skill-review',
  description: 'Deep skill review — compute signals, fan each enforceable rule family out to its own agent, then synthesize a verdict',
  phases: [
    { title: 'Signals', detail: 'run skill-signals.sh once for the target' },
    { title: 'Review', detail: 'one agent per enforceable rule family, in parallel' },
    { title: 'Synthesize', detail: 'dedupe findings and assign a verdict' },
  ],
}

const FINDINGS_SCHEMA = {
  type: 'object',
  properties: {
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          priority: { type: 'string', enum: ['Must fix', 'Should fix', 'Informational'] },
          item: { type: 'string' },
          location: { type: 'string' },
        },
        required: ['priority', 'item', 'location'],
      },
    },
  },
  required: ['findings'],
}

const SYNTH_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['Ready', 'Needs fixes', 'Needs redesign'] },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          priority: { type: 'string', enum: ['Must fix', 'Should fix', 'Informational'] },
          item: { type: 'string' },
          location: { type: 'string' },
        },
        required: ['priority', 'item', 'location'],
      },
    },
  },
  required: ['verdict', 'findings'],
}

// Enforceable rule families from criteria.md — not the four quality dimensions
// (discoverability / usability / token efficiency / improvability) in skill-creator.
// Order matches ## sections in criteria.md (excluding Verdict).
const RULE_FAMILIES = [
  { key: 'structure', title: 'Structure' },
  { key: 'sdo', title: 'Description (SDO)' },
  { key: 'body-style', title: 'Body style' },
  { key: 'body-content', title: 'Body content' },
  { key: 'interface', title: 'Interface over examples' },
  { key: 'resources', title: 'Bundled-resource focus and altitude' },
  { key: 'graphy-ness', title: 'Workflow shape (graphy-ness)' },
  { key: 'complexity', title: 'Complexity (scriptability + decomposition)' },
  { key: 'verification-trigger', title: 'Verification-trigger reliability' },
]

const target = args.target

// Signals: run the deterministic gate once; every rule-family agent consumes its output.
phase('Signals')
const signals = await agent(
  `Run this command and return its stdout verbatim, nothing else:\n` +
    `bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" "${target}"`,
  { label: 'signals' }
)
if (!signals) {
  return { verdict: 'Needs fixes', findings: [], target, error: 'signals script failed' }
}

// Review: one agent per rule family. Barrier before synthesis — the verdict needs every finding.
phase('Review')
const reviews = await parallel(
  RULE_FAMILIES.map((d) => () =>
    agent(
      `You are an independent skill reviewer evaluating ONE enforceable rule family of a skill.\n` +
        `Run \`git rev-parse --show-toplevel\` for ROOT.\n` +
        `Read <ROOT>/.claude/skills/skill-review/references/criteria.md — the full criteria.\n` +
        `Standard references, load only if your rule family needs them: <ROOT>/.claude/skills/skill-creator/SKILL.md, ` +
        `<ROOT>/.claude/skills/skill-creator/references/sdo.md, <ROOT>/.claude/skills/skill-creator/references/failure-type-matching.md.\n` +
        `Target skill: ${target}. Read its SKILL.md; for the resource rule also read every file under its references/, scripts/, assets/.\n\n` +
        `Deterministic signals already computed for this skill — use as your objective basis:\n${signals}\n\n` +
        `Evaluate ONLY the "${d.title}" rule family. Apply that family's thresholds from criteria.md to the signals and the skill text, and confirm each candidate against the text before flagging it. ` +
        `Do not score the four quality dimensions (discoverability, usability, token efficiency, improvability) — those are authoring trade-offs in skill-creator, not gates. ` +
        `Return findings as objects of {priority, item, location}; return an empty array if the rule family is clean.`,
      { schema: FINDINGS_SCHEMA, label: `review:${d.key}`, phase: 'Review' }
    )
  )
)

const allFindings = reviews.filter(Boolean).flatMap((r) => r.findings)

// Synthesize: dedupe across rule families and assign the verdict.
phase('Synthesize')
const synth = await agent(
  `You are synthesizing a skill review from per-rule-family findings (JSON):\n` +
    `${JSON.stringify(allFindings, null, 2)}\n\n` +
    `Deduplicate findings that describe the same issue across rule families. Assign a verdict:\n` +
    `- "Needs redesign" when the skill needs fundamental restructuring (several Must-fix structural issues, or body far over budget with pervasive map-not-a-manual problems).\n` +
    `- "Needs fixes" when there is at least one Must fix but no redesign is warranted.\n` +
    `- "Ready" when there are no Must-fix findings.\n` +
    `Do not invent findings for the four quality dimensions (discoverability, usability, token efficiency, improvability).\n` +
    `Return {verdict, findings}, where findings is the consolidated recommendation table as {priority, item, location} objects.`,
  { schema: SYNTH_SCHEMA, label: 'synthesize' }
)

if (!synth) {
  const hasMust = allFindings.some((f) => f.priority === 'Must fix')
  return { verdict: hasMust ? 'Needs fixes' : 'Ready', findings: allFindings, target }
}

return { verdict: synth.verdict, findings: synth.findings, target }
