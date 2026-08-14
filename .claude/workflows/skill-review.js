export const meta = {
  name: 'skill-review',
  description: 'Deep skill review — compute signals, fan each enforceable rule family out to its own agent, then synthesize a verdict',
  whenToUse: 'When asked to review, audit, or check a skill against enforced rules; invoked by /skill-review after capturing signals.',
  phases: [
    { title: 'Signals', detail: 'run skill-signals.sh once; read criteria.md preamble once' },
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

// Enforceable rule families — keys are the filenames under references/rules/.
// Not the four quality dimensions (discoverability / usability / token efficiency / improvability).
const RULE_FAMILIES = [
  { key: 'structure', title: 'Structure' },
  { key: 'sdo', title: 'Description (SDO)' },
  { key: 'body-style', title: 'Body style' },
  { key: 'body-content', title: 'Body content' },
  { key: 'interface', title: 'Interface over examples' },
  { key: 'resources', title: 'Bundled-resource focus and altitude' },
  { key: 'graphy-ness', title: 'Workflow shape (graphy-ness)' },
  { key: 'scriptability', title: 'Scriptability' },
  { key: 'decomposition', title: 'Decomposition' },
  { key: 'verification-trigger', title: 'Verification-trigger reliability' },
  { key: 'portability', title: 'Portability' },
  { key: 'test-coverage', title: 'Test coverage' },
  { key: 'plan-projection-sync', title: 'Plan-projection sync' },
]

const target = args.target
// skillDir is the absolute path of the skill-review skill directory, passed by the invoking
// skill via ${CLAUDE_SKILL_DIR} in its args block (resource-resolution.md Workflow args Variant).
// This avoids in-workflow git rev-parse own-resource reconstruction (workflow-review §17.8).
const skillDir = args.skillDir

// Signals + preamble: run the deterministic gate and read the vocabulary preamble in parallel.
// The preamble (criteria.md) is injected at the top of every per-family agent prompt so agents
// retain the two-vocabulary guard and signals key reference without reloading the full file.
phase('Signals')
const STRING_SCHEMA = { type: 'object', properties: { content: { type: 'string' } }, required: ['content'] }
const [signalsResult, preambleResult] = await parallel([
  () =>
    agent(
      `Run this command and return its stdout verbatim, nothing else:\n` +
        `/opt/homebrew/bin/bash "${skillDir}/scripts/skill-signals.sh" "${target}"`,
      { schema: STRING_SCHEMA, label: 'signals', phase: 'Signals' }
    ).then((r) => { log(`signals: ${r?.content ? 'ok' : 'FAILED'}`); return r }),
  () =>
    agent(
      `Read this file and return its entire content as a plain string — no truncation, no paraphrase:\n` +
        `${skillDir}/references/criteria.md`,
      { schema: STRING_SCHEMA, label: 'preamble', phase: 'Signals' }
    ).then((r) => { log(`preamble: ${r?.content ? 'loaded' : 'empty'}`); return r }),
])
const signals = signalsResult?.content ?? ''
if (!signals) {
  log('skill-review: signals script failed — returning early with Needs fixes')
  return { verdict: 'Needs fixes', findings: [], target, error: 'signals script failed' }
}
const preambleText = preambleResult?.content ?? ''

// Review: one agent per rule family. Barrier before synthesis — the verdict needs every finding.
phase('Review')
const reviews = await parallel(
  RULE_FAMILIES.map((d) => () =>
    agent(
      `You are an independent skill reviewer evaluating ONE enforceable rule family of a skill.\n` +
        `Vocabulary guard and signals key reference:\n${preambleText}\n\n` +
        `Standard references, load only if your rule family needs them:\n` +
        `  ${skillDir}/../skill-creator/SKILL.md\n` +
        `  ${skillDir}/../skill-creator/references/sdo.md\n` +
        `  ${skillDir}/../skill-creator/references/failure-type-matching.md\n` +
        `Target skill: ${target}. Read its SKILL.md; for the resource rule also read every file under its references/, scripts/, assets/.\n\n` +
        `Deterministic signals already computed for this skill — use as your objective basis:\n${signals}\n\n` +
        `Read ${skillDir}/references/rules/${d.key}.md — the rule for "${d.title}".\n` +
        `Evaluate ONLY the "${d.title}" rule family. Apply that family's thresholds to the signals and the skill text, and confirm each candidate against the text before flagging it. ` +
        `Do not score the four quality dimensions (discoverability, usability, token efficiency, improvability) — those are authoring trade-offs in skill-creator, not gates. ` +
        `Return findings as objects of {priority, item, location}; return an empty array if the rule family is clean.`,
      { schema: FINDINGS_SCHEMA, label: `review:${d.key}`, phase: 'Review' }
    ).then((r) => {
      if (!r) { log(`review:${d.key} (${d.title}) — no result`); return r }
      const must = r.findings.filter((f) => f.priority === 'Must fix').length
      const should = r.findings.filter((f) => f.priority === 'Should fix').length
      const info = r.findings.filter((f) => f.priority === 'Informational').length
      const parts = []
      if (must)   parts.push(`${must} Must fix`)
      if (should) parts.push(`${should} Should fix`)
      if (info)   parts.push(`${info} Informational`)
      log(`review:${d.key} (${d.title}) — ${parts.length ? parts.join(', ') : 'clean'}`)
      return r
    })
  )
)

const allFindings = reviews.filter(Boolean).flatMap((r) => r.findings)

// Synthesize: dedupe across rule families and assign the verdict.
phase('Synthesize')
log(`Synthesizing ${allFindings.length} finding${allFindings.length === 1 ? '' : 's'} across ${RULE_FAMILIES.length} rule families…`)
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
  log('skill-review: synthesize agent returned null — falling back to raw findings')
  const hasMust = allFindings.some((f) => f.priority === 'Must fix')
  return { verdict: hasMust ? 'Needs fixes' : 'Ready', findings: allFindings, target }
}

// Post-completion audit (optional): /opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" --since-minutes 90 --sidechains
return { verdict: synth.verdict, findings: synth.findings, target }
