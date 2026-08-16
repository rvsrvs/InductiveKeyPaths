// GENERATED FROM skill-review.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: meta   spec sha: f617f94
export const meta = {
  name: 'skill-review',
  description: 'Deep skill review — compute signals, fan each enforceable rule family out to its own agent, then synthesize a verdict',
  whenToUse: 'When asked to review, audit, or check a skill against enforced rules; invoked by /meta:skill-review after capturing signals.',
  phases: [
    { title: 'Signals', detail: 'read the rule-family list and the vocabulary preamble, and run skill-signals.sh once' },
    { title: 'Review', detail: 'one agent per enforceable rule family, in parallel' },
    { title: 'Synthesize', detail: 'dedupe findings and assign a verdict' },
  ],
}

const target = args && args.target
if (!target) return { error: 'args.target is required' }

const CONTEXT_SCHEMA = {
  properties: {
    families: { items: { type: 'string' }, type: 'array' },
    familyCount: { type: 'integer' },
    preamble: { type: 'string' },
    skillDir: { type: 'string' },
  },
  required: ['skillDir', 'preamble', 'families', 'familyCount'],
  type: 'object',
}

const REVIEW_FAMILY_SCHEMA = {
  properties: {
    findings: {
      items: {
        properties: {
          item: { type: 'string' },
          location: { type: 'string' },
          priority: { enum: ['Must fix', 'Should fix', 'Informational'], type: 'string' },
        },
        required: ['priority', 'item', 'location'],
        type: 'object',
      },
      type: 'array',
    },
  },
  required: ['findings'],
  type: 'object',
}

const SYNTHESIZE_SCHEMA = {
  properties: {
    findings: {
      items: {
        properties: {
          item: { type: 'string' },
          location: { type: 'string' },
          priority: { enum: ['Must fix', 'Should fix', 'Informational'], type: 'string' },
        },
        required: ['priority', 'item', 'location'],
        type: 'object',
      },
      type: 'array',
    },
    verdict: { enum: ['Ready', 'Needs fixes', 'Needs redesign'], type: 'string' },
  },
  required: ['verdict', 'findings'],
  type: 'object',
}

phase('Signals')

const context = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec skill-review-context.sh'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'context', phase: 'Signals', schema: CONTEXT_SCHEMA }
)
if (!context) return { error: 'could not read the skill-review rule families', target: target, verdict: 'Needs fixes' }
if (context.familyCount === 0) return { error: 'no enforceable rule families found', target: target, verdict: 'Needs fixes' }

const signals = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec skill-signals.sh "${target}"'

Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
  { label: 'signals', phase: 'Signals' }
)
if (!signals) return { error: 'signals script failed', target: target, verdict: 'Needs fixes' }

log(`Reviewing ${target} against ${context.familyCount} enforceable rule family(ies).`)

phase('Review')

const review_results = (await parallel(
  context.families.map((family) => () => agent(
    `You are an independent skill reviewer evaluating ONE enforceable rule family of a skill.

Vocabulary guard and signals key reference:
${context.preamble}

Standard references, load only if your rule family needs them:
  ${context.skillDir}/../skill-creator/SKILL.md
  ${context.skillDir}/../skill-creator/references/sdo.md
  ${context.skillDir}/../skill-creator/references/failure-type-matching.md

Target skill: ${target}. Read its SKILL.md; for the resource rule also read every
file under its references/, scripts/, assets/.

Deterministic signals already computed for this skill — use as your objective basis:
${signals}

Read ${context.skillDir}/references/rules/${family}.md. Its H1 names the rule family
you are evaluating; evaluate ONLY that one. Apply that family's thresholds to the
signals and the skill text, and confirm each candidate against the text before flagging
it. Do not score the four quality dimensions (discoverability, usability, token
efficiency, improvability) — those are authoring trade-offs in skill-creator, not gates.

Return findings as objects of {priority, item, location}; return an empty array if the
rule family is clean.`,
    { label: `review:${family}`, phase: 'Review', schema: REVIEW_FAMILY_SCHEMA }
  ))
)).filter(Boolean)
const review = { results: review_results, count: review_results.length }
if (review.count === 0) return { error: 'every rule-family reviewer returned nothing', target: target, verdict: 'Needs fixes' }

phase('Synthesize')

const synthesize = await agent(
  `You are synthesizing a skill review from per-rule-family findings (JSON):
${JSON.stringify(review.results, null, 2)}

Deduplicate findings that describe the same issue across rule families. Assign a verdict:
- "Needs redesign" when the skill needs fundamental restructuring (several Must-fix
  structural issues, or body far over budget with pervasive map-not-a-manual problems).
- "Needs fixes" when there is at least one Must fix but no redesign is warranted.
- "Ready" when there are no Must-fix findings.
Do not invent findings for the four quality dimensions (discoverability, usability, token
efficiency, improvability).
Return {verdict, findings}, where findings is the consolidated recommendation table as
{priority, item, location} objects.`,
  { label: 'synthesize', phase: 'Synthesize', schema: SYNTHESIZE_SCHEMA }
)
if (!synthesize) {
  return {
    error: 'the synthesizing agent returned nothing; findings are unconsolidated',
    findings: review.results,
    target: target,
    verdict: 'Needs fixes',
  }
}

return { findings: synthesize.findings, target: target, verdict: synthesize.verdict }
