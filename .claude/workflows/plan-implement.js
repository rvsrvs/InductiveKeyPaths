export const meta = {
  name: 'plan-implement',
  description: 'Run all remaining phases of a plan unattended with per-phase review gate',
  phases: [
    { title: 'Discover', detail: 'read ledger and plan file to find remaining phases' },
    { title: 'Implement', detail: 'phase-implement subagent for each phase' },
    { title: 'Review', detail: 'phase-review subagent verifies each commit' },
  ],
}

const LEDGER_SCHEMA = {
  type: 'object',
  properties: {
    completedPhases: { type: 'array', items: { type: 'string' } },
  },
  required: ['completedPhases'],
}

const PHASES_SCHEMA = {
  type: 'object',
  properties: {
    phases: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          title: { type: 'string' },
          isFinal: { type: 'boolean' },
        },
        required: ['id', 'title', 'isFinal'],
      },
    },
  },
  required: ['phases'],
}

const REVIEW_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['PASS', 'FAIL'] },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          category: {
            type: 'string',
            enum: ['scope', 'completeness', 'test-validity', 'test-failure'],
          },
          severity: { type: 'string', enum: ['blocking', 'warning'] },
          description: { type: 'string' },
          file: { type: 'string' },
          evidence: { type: 'string' },
        },
        required: ['category', 'severity', 'description'],
      },
    },
  },
  required: ['verdict', 'findings'],
}

// Discover: read ledger and plan file in parallel (barrier justified —
// both results needed before the loop can start).
phase('Discover')
const [ledger, planData] = await parallel([
  () => agent(
    `Run: cat "$(git rev-parse --show-toplevel)/.claude/progress/Plan${args.plan}.md" 2>/dev/null || echo "[]"\n` +
    `Parse the output as a list of completed phase IDs (lines beginning with "Phase ").\n` +
    `If the file is absent or empty, return completedPhases: [].`,
    { schema: LEDGER_SCHEMA, label: 'ledger', phase: 'Discover' }
  ),
  () => agent(
    `Read Plan${args.plan}.md at the repo root.\n` +
    `Return the ordered list of ALL phases (including Exports and Commit & Tag).\n` +
    `For each phase, provide its id (Dewey-decimal string), title, and isFinal: true only for the last phase (Commit & Tag).`,
    { schema: PHASES_SCHEMA, label: 'parse-plan', phase: 'Discover' }
  ),
])

if (!ledger || !planData) {
  return { status: 'DISCOVER_ERROR', plan: args.plan }
}

let remaining = planData.phases
  .filter(p => !ledger.completedPhases.includes(p.id))

if (args.endPhase) {
  // Numeric-aware Dewey-decimal comparison to handle IDs like "1.10" vs "1.2".
  const cmpId = (a, b) => {
    const as = a.split('.').map(Number)
    const bs = b.split('.').map(Number)
    for (let i = 0; i < Math.max(as.length, bs.length); i++) {
      const diff = (as[i] ?? 0) - (bs[i] ?? 0)
      if (diff !== 0) return diff
    }
    return 0
  }
  remaining = remaining.filter(p => cmpId(p.id, args.endPhase) <= 0)
}

if (remaining.length === 0) {
  log('All phases already complete per ledger.')
  return { status: 'COMPLETE', completedPhases: [], isFinalPhase: false }
}

log(`Running ${remaining.length} phase(s): ${remaining.map(p => p.id).join(', ')}`)

// Serial loop — each phase must commit before the next begins.
for (const p of remaining) {
  phase('Implement')
  const impl = await agent(
    `Read and follow .claude/skills/phase-implement/SKILL.md, with one exception: skip Step 8a entirely.\n` +
    `Do not push, create a PR, or merge — the orchestrating skill handles that.\n` +
    `Plan: ${args.plan}  Phase: ${p.id}`,
    { label: `impl:${p.id}` }
  )
  if (!impl) {
    return { status: 'AGENT_ERROR', phase: p.id, stage: 'implement' }
  }

  phase('Review')
  const review = await agent(
    `Read and follow .claude/skills/phase-review/SKILL.md exactly.\n` +
    `Plan: ${args.plan}  Phase: ${p.id}`,
    { schema: REVIEW_SCHEMA, label: `review:${p.id}` }
  )
  if (!review || review.verdict !== 'PASS') {
    return {
      status: 'STOPPED',
      phase: p.id,
      findings: review?.findings ?? [],
    }
  }

  log(`Phase ${p.id} PASS — ${p.title}`)
}

const lastPhase = remaining[remaining.length - 1]
return {
  status: 'COMPLETE',
  completedPhases: remaining.map(p => p.id),
  isFinalPhase: lastPhase.isFinal,
}
