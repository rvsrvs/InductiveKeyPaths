export const meta = {
  name: 'workflow-create',
  description: 'Author a new .claude/workflows/*.js script from a stated orchestration intent. When NOT to use: write the script directly in a single-agent session when the script is short or its shape is immediately obvious — this workflow adds value only when the author→review boundary benefits from checkpointing and structured output.',
  whenToUse: 'When asked to create or scaffold a new workflow script and the intent is non-trivial. Invoke via /meta:workflow-create; do not call directly.',
  phases: [
    { title: 'Author', detail: 'confirm workflow shape, draft meta/schemas, write script body' },
    { title: 'Review', detail: 'run /meta:workflow-review on the new script and fix findings' },
    { title: 'Wrap', detail: 'create a trigger skill wrapper (only when args.wrap is true)' },
  ],
}

const AUTHOR_SCHEMA = {
  type: 'object',
  properties: {
    isWorkflowShaped: { type: 'boolean' },
    reason: { type: 'string' },
    workflowName: { type: 'string' },
    scriptPath: { type: 'string' },
    phasesCount: { type: 'integer' },
    controlFlow: { type: 'string' },
  },
  required: ['isWorkflowShaped', 'reason'],
}

const REVIEW_SCHEMA = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    findingsFixed: { type: 'integer' },
    remainingFindings: { type: 'array', items: { type: 'string' } },
  },
  required: ['pass'],
}

const WRAP_SCHEMA = {
  type: 'object',
  properties: {
    wrapped: { type: 'boolean' },
    skillPath: { type: 'string' },
  },
  required: ['wrapped'],
}

phase('Author')
const authorResult = await agent(
  `Author a new .claude/workflows/*.js script for the following intent:

"${args.intent}"

Steps:
1. Assess whether the work is genuinely workflow-shaped (fan-out over independent items, find→verify→synthesize, loop-until-dry). If not, set isWorkflowShaped=false and explain in reason.
2. Draft the meta literal: name, description (must include a When-NOT-to-use clause), optional whenToUse, and phases array. Pure literal — no variables, spreads, or function calls.
3. Pick control-flow shape: pipeline() by default; parallel() only when a barrier is genuinely needed.
4. Define a JSON Schema for every agent() call whose result is consumed as structured data.
5. Write the complete script body to .claude/workflows/<name>.js following all rules in .claude/skills/workflow-create/references/authoring-rules.md.

Return your assessment including the path where the script was written.`,
  { schema: AUTHOR_SCHEMA }
)

if (!authorResult) {
  log('Author: agent returned no result — stopping')
  return { status: 'AGENT_ERROR', phase: 'Author' }
}

if (!authorResult.isWorkflowShaped) {
  log(`Not workflow-shaped: ${authorResult.reason}`)
  return { status: 'NOT_WORKFLOW_SHAPED', reason: authorResult.reason }
}

log(`Script authored: ${authorResult.scriptPath} (${authorResult.controlFlow}, ${authorResult.phasesCount} phase(s))`)

phase('Review')
const reviewResult = await agent(
  `Run /meta:workflow-review on ${authorResult.scriptPath}. Fix all findings before returning. Report whether it passes and how many findings were fixed.`,
  { schema: REVIEW_SCHEMA }
)

if (!reviewResult) {
  log('Review: agent returned no result — stopping')
  return { status: 'AGENT_ERROR', phase: 'Review' }
}

log(`Review: ${reviewResult.pass ? 'pass' : 'fail'} (${reviewResult.findingsFixed || 0} finding(s) fixed)`)

if (!reviewResult.pass) {
  log('Review: failed — ' + (reviewResult.remainingFindings || []).join('; '))
  return { status: 'REVIEW_FAILED', findings: reviewResult.remainingFindings || [] }
}

if (!args.wrap) {
  return { status: 'COMPLETE', scriptPath: authorResult.scriptPath }
}

phase('Wrap')
const wrapResult = await agent(
  `Create a thin trigger skill for the workflow at ${authorResult.scriptPath}. Follow the wrap recipe at .claude/skills/workflow-promote/references/wrap-recipe.md. The skill must: (1) run the pre-flight gate, (2) parse any args, (3) invoke the Workflow tool by name with those args, (4) handle the returned status object. Return whether the skill was created and its path.`,
  { schema: WRAP_SCHEMA }
)

if (!wrapResult) {
  log('Wrap: agent returned no result — stopping')
  return { status: 'AGENT_ERROR', phase: 'Wrap' }
}

log(`Skill wrapper ${wrapResult.wrapped ? 'created: ' + wrapResult.skillPath : 'skipped'}`)
return { status: 'COMPLETE', scriptPath: authorResult.scriptPath, skillPath: wrapResult.skillPath }
