// GENERATED FROM plan-review.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: plan-lifecycle   spec sha: 731ee0f
export const meta = {
  name: 'plan-review',
  description: 'Deep plan review — fan six evaluation dimensions out in parallel, adversarially verify each Must-fix, then synthesize a verdict',
  whenToUse: 'When a plan file needs a go/no-go verdict before implementation begins — invoked by /plan-lifecycle:plan-review and by plan-implement at the start of Phase 1.',
  phases: [
    { title: 'Review', detail: 'one agent per evaluation dimension (structure, gates, code, interfaces, traceability, pre-landed), in parallel' },
    { title: 'Verify', detail: 'adversarially refute each Must-fix finding against actual repo state' },
    { title: 'Synthesize', detail: 'dedupe findings, drop refuted Must-fixes, assign a verdict' },
  ],
}

const planFile = args && args.planFile
if (!planFile) return { error: 'args.planFile is required' }

const plan = (args && args.plan) ?? ''

const CONTEXT_SCHEMA = {
  properties: {
    dimensionCount: { type: 'integer' },
    dimensionDir: { type: 'string' },
    dimensions: { items: { type: 'string' }, type: 'array' },
    preamble: { type: 'string' },
  },
  required: ['dimensionDir', 'preamble', 'dimensions', 'dimensionCount'],
  type: 'object',
}

const REVIEW_DIMENSION_SCHEMA = {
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

const TRIAGE_SCHEMA = {
  properties: {
    allCount: { type: 'integer' },
    allFindings: { items: { type: 'object' }, type: 'array' },
    capped: { type: 'boolean' },
    dedupedCount: { type: 'integer' },
    mustFix: { items: { type: 'object' }, type: 'array' },
    mustFixCount: { type: 'integer' },
  },
  required: ['allFindings', 'allCount', 'mustFix', 'mustFixCount', 'dedupedCount', 'capped'],
  type: 'object',
}

const VERIFY_FINDING_SCHEMA = {
  properties: {
    item: { type: 'string' },
    location: { type: 'string' },
    reason: { type: 'string' },
    refuted: { type: 'boolean' },
    revisedPriority: { enum: ['Must fix', 'Should fix', 'Informational', 'drop'], type: 'string' },
  },
  required: ['refuted', 'reason', 'revisedPriority', 'item', 'location'],
  type: 'object',
}

const ADJUST_SCHEMA = {
  properties: {
    count: { type: 'integer' },
    findings: { items: { type: 'object' }, type: 'array' },
    heuristicVerdict: { type: 'string' },
  },
  required: ['findings', 'count', 'heuristicVerdict'],
  type: 'object',
}

const SYNTHESIZE_SCHEMA = {
  properties: {
    designConcerns: {
      items: {
        properties: {
          deferHorizon: { enum: ['next-session', 'next-plan', 'next-minor', 'next-major', 'open', ''], type: 'string' },
          item: { type: 'string' },
          owner: { type: 'string' },
          rationale: { type: 'string' },
          resolutionPath: { type: 'string' },
        },
        required: ['item', 'rationale', 'owner', 'resolutionPath', 'deferHorizon'],
        type: 'object',
      },
      type: 'array',
    },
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
    verdict: {
      enum: ['Ready to implement', 'Needs fixes before implementation', 'Needs revision'],
      type: 'string',
    },
  },
  required: ['verdict', 'findings', 'designConcerns'],
  type: 'object',
}

const GATE_SCHEMA = {
  properties: {
    designConcerns: { items: { type: 'object' }, type: 'array' },
    findings: { items: { type: 'object' }, type: 'array' },
    promoted: { type: 'boolean' },
    promotedCount: { type: 'integer' },
    verdict: { type: 'string' },
  },
  required: ['verdict', 'findings', 'designConcerns', 'promoted', 'promotedCount'],
  type: 'object',
}

phase('Review')

const context = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec plan-review-context.sh'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'context', phase: 'Review', schema: CONTEXT_SCHEMA }
)
if (!context) {
  return {
    error: 'could not read the plan-review dimension briefs',
    plan: plan,
    planFile: planFile,
    status: 'DISCOVER_ERROR',
    verdict: 'Needs revision',
  }
}
if (planFile === '') {
  return {
    error: 'planFile argument is absent — cannot locate the plan',
    plan: plan,
    planFile: '',
    status: 'DISCOVER_ERROR',
    verdict: 'Needs revision',
  }
}
if (context.dimensionCount === 0) {
  return {
    error: 'no evaluation dimensions found',
    plan: plan,
    planFile: planFile,
    status: 'DISCOVER_ERROR',
    verdict: 'Needs revision',
  }
}

log(`Reviewing plan ${plan} across ${context.dimensionCount} dimension(s)…`)

const review_results = (await parallel(
  context.dimensions.map((dimension) => () => agent(
    `You are an independent plan reviewer evaluating ONE dimension of a plan.

The plan file is plans/${planFile}.

Read ${context.dimensionDir}/${dimension}.md. Its H1 names the dimension you are
evaluating and its body is your review brief — follow it exactly, and evaluate ONLY
that dimension. Where the brief says "the plan file named in your prompt", it means
plans/${planFile}.

${context.preamble}

Return findings as objects of {priority, item, location} (priority one of "Must fix",
"Should fix", "Informational"); return an empty array if this dimension is clean.`,
    { label: `review:${dimension}`, phase: 'Review', schema: REVIEW_DIMENSION_SCHEMA }
  ))
)).filter(Boolean)
const review = { results: review_results, count: review_results.length }
if (review.count === 0) {
  return {
    error: 'every dimension agent returned nothing',
    plan: plan,
    planFile: planFile,
    status: 'AGENT_ERROR',
    verdict: 'Needs revision',
  }
}

phase('Verify')

const triage = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec plan-review-findings.sh' <<'HARNESS_STDIN'
${JSON.stringify(review.results, null, 2)}
HARNESS_STDIN

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'triage', phase: 'Verify', schema: TRIAGE_SCHEMA }
)
if (!triage) {
  return {
    error: 'the finding set could not be deduped',
    plan: plan,
    planFile: planFile,
    status: 'TRIAGE_ERROR',
    verdict: 'Needs revision',
  }
}

log(`${triage.dedupedCount} deduped Must-fix finding(s); verifying ${triage.mustFixCount}. capped=${triage.capped} — a capped run verifies the first ${triage.mustFixCount} and the rest need a re-run.`)

const verify_results = (await parallel(
  triage.mustFix.map((finding) => () => agent(
    `You are adversarially verifying ONE "Must fix" finding from a plan review. Your default
posture is skepticism: try to REFUTE it. Do not edit any files.

Run \`git rev-parse --show-toplevel\` for ROOT. The plan file is plans/${planFile}.

Finding: ${finding.item}
Location: ${finding.location}

${context.preamble}

Read the cited location in the plan and confirm every repository-state claim with the
actual tool. Decide: is this finding real and correctly rated Must fix? Set
refuted=true if it is false, already satisfied, or based on a mistaken assumption. Set
revisedPriority to the correct priority ("Must fix" if it stands; "Should
fix"/"Informational" if it is real but over-rated; "drop" if it is a false positive).
Give a one-sentence reason grounded in what you verified.

Return \`item\` and \`location\` EXACTLY as given above — they are how your verdict is
matched back to the finding it judges.`,
    { label: `verify:${finding.location}`, phase: 'Verify', schema: VERIFY_FINDING_SCHEMA }
  ))
)).filter(Boolean)
const verify = { results: verify_results, count: verify_results.length }

phase('Synthesize')

const adjust = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec plan-review-adjust.sh' <<'HARNESS_STDIN'
{ "findings": ${JSON.stringify(triage.allFindings, null, 2)}, "verdicts": ${JSON.stringify(verify.results, null, 2)} }
HARNESS_STDIN

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'adjust', phase: 'Synthesize', schema: ADJUST_SCHEMA }
)
if (!adjust) {
  return {
    error: 'the verify verdicts could not be applied',
    plan: plan,
    planFile: planFile,
    status: 'ADJUST_ERROR',
    verdict: 'Needs revision',
  }
}

log(`Synthesizing ${adjust.count} adjusted finding(s)…`)

const synthesize = await agent(
  `You are synthesizing a plan review from per-dimension findings, already adjusted by an
adversarial verify pass (JSON):
${JSON.stringify(adjust.findings, null, 2)}

Deduplicate findings that describe the same issue across dimensions (keep the
highest-priority instance). Assign a verdict:
- "Needs revision" — structural problems that require plan-level redesign.
- "Needs fixes before implementation" — at least one Must fix OR Should fix remains, but no
  redesign is warranted.
- "Ready to implement" — NO Must-fix AND NO Should-fix findings remain (Informational
  findings do not block; a plan is ready only when every actionable finding is resolved).

Separately, extract any finding that is a structural concern which CANNOT be fixed by
editing the current plan (a gap in the overall plan sequence, a design decision that will
complicate future plans) into designConcerns as
{item, rationale, owner, resolutionPath, deferHorizon} — these are observations for future
planning, not Must-fix items for this plan; remove them from findings.

For each design concern, also supply:
- owner: who is responsible (person, role, or plan slug); empty string if genuinely unknown
- resolutionPath: how this gets fixed (prose, e.g. "file a follow-on plan for X"); empty
  string if unknown
- deferHorizon: one of next-session|next-plan|next-minor|next-major|open|'' (empty if
  unknown)

If any of these cannot be determined from the plan context, leave them as empty strings —
the workflow promotes that concern to a Must-fix finding requiring author clarification.

Return {verdict, findings, designConcerns}, where findings is the consolidated
recommendation table as {priority, item, location} objects.`,
  { label: 'synthesize', phase: 'Synthesize', schema: SYNTHESIZE_SCHEMA }
)
if (!synthesize) {
  return {
    designConcerns: '[]',
    findings: adjust.findings,
    plan: plan,
    planFile: planFile,
    status: 'COMPLETE',
    verdict: adjust.heuristicVerdict,
  }
}

const gate = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec plan-review-gate.sh' <<'HARNESS_STDIN'
{ "verdict": "${synthesize.verdict}", "findings": ${JSON.stringify(synthesize.findings, null, 2)}, "designConcerns": ${JSON.stringify(synthesize.designConcerns, null, 2)} }
HARNESS_STDIN

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'gate', phase: 'Synthesize', schema: GATE_SCHEMA }
)
if (!gate) {
  return {
    designConcerns: synthesize.designConcerns,
    error: 'the actionability gate could not run; findings and concerns are ungated',
    findings: synthesize.findings,
    plan: plan,
    planFile: planFile,
    status: 'GATE_ERROR',
    verdict: synthesize.verdict,
  }
}

log(`Actionability gate: ${gate.promotedCount} design concern(s) promoted to Must fix. Verdict: ${gate.verdict}.`)

return {
  designConcerns: gate.designConcerns,
  findings: gate.findings,
  plan: plan,
  planFile: planFile,
  status: 'COMPLETE',
  verdict: gate.verdict,
}
