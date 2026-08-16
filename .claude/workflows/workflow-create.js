// GENERATED FROM workflow-create.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: meta   spec sha: f725aa3
export const meta = {
  name: 'workflow-create',
  description: 'Author a new workflow spec from a stated orchestration intent. When NOT to use: write the script directly in a single-agent session when the script is short or its shape is immediately obvious — this workflow adds value only when the author→review boundary benefits from checkpointing and structured output.',
  whenToUse: 'When asked to create or scaffold a new workflow script and the intent is non-trivial. Invoke via /meta:workflow-create; do not call directly.',
  phases: [
    { title: 'Author', detail: 'confirm workflow shape, draft meta/schemas, write script body' },
    { title: 'Review', detail: 'run /meta:workflow-review on the new script and fix findings' },
    { title: 'Wrap', detail: 'create a trigger skill wrapper (only when args.wrap is true)' },
  ],
}

const intent = args && args.intent
if (!intent) return { error: 'args.intent is required' }

const wrap = (args && args.wrap) ?? false

const AUTHOR_SCHEMA = {
  properties: {
    controlFlow: { type: 'string' },
    isWorkflowShaped: { type: 'boolean' },
    phasesCount: { type: 'integer' },
    reason: { type: 'string' },
    scriptPath: { type: 'string' },
    workflowName: { type: 'string' },
  },
  required: ['isWorkflowShaped', 'reason'],
  type: 'object',
}

const REVIEW_SCHEMA = {
  properties: {
    findingsFixed: { type: 'integer' },
    pass: { type: 'boolean' },
    remainingFindings: { items: { type: 'string' }, type: 'array' },
  },
  required: ['pass', 'findingsFixed', 'remainingFindings'],
  type: 'object',
}

const WRAP_SKILL_SCHEMA = {
  properties: { skillPath: { type: 'string' }, wrapped: { type: 'boolean' } },
  required: ['wrapped'],
  type: 'object',
}

phase('Author')

const author = await agent(
  `Author a new workflow script for the following intent:

"${intent}"

Steps:
1. Assess whether the work is genuinely workflow-shaped (fan-out over independent items,
   find→verify→synthesize, loop-until-dry). If not, set isWorkflowShaped=false and explain
   in reason.
2. Draft the meta literal: name, description (must include a When-NOT-to-use clause),
   optional whenToUse, and phases array. Pure literal — no variables, spreads, or function
   calls.
3. Pick control-flow shape: pipeline() by default; parallel() only when a barrier is
   genuinely needed.
4. Define a JSON Schema for every agent() call whose result is consumed as structured data.
5. Write the complete script body, following every rule in the \`meta:workflow-create\`
   skill's references/authoring-rules.md.

Return your assessment including the path where the script was written.`,
  { label: 'author', phase: 'Author', schema: AUTHOR_SCHEMA }
)
if (!author) return { phase: 'Author', status: 'AGENT_ERROR' }
if (!author.isWorkflowShaped) return { reason: author.reason, status: 'NOT_WORKFLOW_SHAPED' }

log(`Script authored: ${author.scriptPath} (${author.controlFlow}, ${author.phasesCount} phase(s))`)

phase('Review')

const review = await agent(
  `Run /meta:workflow-review on ${author.scriptPath}. Fix all findings before returning. Report whether it passes, how many findings were fixed, and list any that remain (an empty list when none do).`,
  { label: 'review', phase: 'Review', schema: REVIEW_SCHEMA }
)
if (!review) return { phase: 'Review', status: 'AGENT_ERROR' }
if (!review.pass) return { findings: review.remainingFindings, status: 'REVIEW_FAILED' }
if (!wrap) return { scriptPath: author.scriptPath, status: 'COMPLETE' }

log(`Review: pass (${review.findingsFixed} finding(s) fixed)`)

phase('Wrap')

const wrap_skill = await agent(
  `Create a thin trigger skill for the workflow at ${author.scriptPath}. Follow the wrap recipe
in the \`meta:workflow-promote\` skill's references/wrap-recipe.md. The skill must: (1) run the
pre-flight gate, (2) parse any args, (3) invoke the Workflow tool by name with those args,
(4) handle the returned status object. Return whether the skill was created and its path.`,
  { label: 'wrap_skill', phase: 'Wrap', schema: WRAP_SKILL_SCHEMA }
)
if (!wrap_skill) return { phase: 'Wrap', status: 'AGENT_ERROR' }

log(`Skill wrapper written: ${wrap_skill.wrapped ? wrap_skill.skillPath : 'skipped'}`)

return { scriptPath: author.scriptPath, skillPath: wrap_skill.skillPath, status: 'COMPLETE' }
