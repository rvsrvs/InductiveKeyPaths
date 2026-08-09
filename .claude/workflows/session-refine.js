export const meta = {
  name: 'session-refine',
  description: 'Gather persistent record and synthesize CRUD proposals for memory and skill layer improvements',
  whenToUse: 'When the user asks to improve or tune the harness, after a plan phase completes and recurring friction was felt, or when learnings.md has grown and has not been pruned in a while.',
  phases: [
    { title: 'Gather', detail: 'run session-refine-context.sh (persistent record) + session-context-growth.sh (session stats) in parallel' },
    { title: 'Synthesize', detail: 'synthesis agent proposes CRUD operations from persistent record, session stats, and session brief' },
  ],
}

// ── Schemas ───────────────────────────────────────────────────────────────────

const CONTEXT_SCHEMA = {
  type: 'object',
  properties: { output: { type: 'string' } },
  required: ['output'],
}

const PROPOSALS_SCHEMA = {
  type: 'object',
  properties: {
    proposals: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          op:         { type: 'string', enum: ['CAPTURE', 'NEW_MEMORY', 'NEW_SKILL', 'SDO_FIX', 'LANG_GATE'] },
          target:     { type: 'string' },
          content:    { type: 'string' },
          citation:   { type: 'string' },
          confidence: { type: 'string', enum: ['high', 'med'] },
        },
        required: ['op', 'target', 'content', 'citation', 'confidence'],
      },
    },
  },
  required: ['proposals'],
}

// ── Args ──────────────────────────────────────────────────────────────────────

// args: { sessionBrief?: string, transcript?: string, sessionId?: string, mostRecent?: boolean }
const sessionBrief = (args && args.sessionBrief) ? String(args.sessionBrief) : ''
const transcript   = (args && args.transcript)   ? String(args.transcript)   : ''
const sessionId    = (args && args.sessionId)    ? String(args.sessionId)    : ''
const mostRecent   = (args && args.mostRecent)   ? Boolean(args.mostRecent)  : false

// Priority: explicit transcript > session-id > most-recent > auto-detect (no flag).
const contextGrowthFlag =
  transcript ? `--transcript '${transcript}'` :
  sessionId  ? `--session-id '${sessionId}'`  :
  mostRecent ? '--most-recent'                  :
  ''

// ── Phase: Gather ─────────────────────────────────────────────────────────────

phase('Gather')

const [ctxResult, statsResult] = await parallel([
  () => agent(
    `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-refine/scripts/session-refine-context.sh"`,
    { schema: CONTEXT_SCHEMA, label: 'gather:persistent-record', phase: 'Gather' }
  ),
  () => agent(
    `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-context-growth.sh" ${contextGrowthFlag}`,
    { schema: CONTEXT_SCHEMA, label: 'gather:session-stats', phase: 'Gather' }
  ),
])
log('context: done')

if (!ctxResult) {
  log('AGENT_ERROR: context agent returned null')
  return { status: 'AGENT_ERROR', failedAgent: 'gather' }
}

const persistentRecord = ctxResult.output
const sessionStats = statsResult ? statsResult.output : ''

// ── Phase: Synthesize ─────────────────────────────────────────────────────────

phase('Synthesize')

const propsResult = await agent(
  `You are a harness synthesis agent. Your job is to ` +
  `propose CRUD operations that improve the project's memory and skill layers based on ` +
  `recurring patterns, friction signals, and the persistent record below.\n\n` +

  `**CRUD schema** — propose only operations from this table:\n\n` +
  `| op | Target | When to propose |\n` +
  `|---|---|---|\n` +
  `| CAPTURE | learnings.md (one-liner lesson) | A non-obvious lesson or correction recurred |\n` +
  `| NEW_MEMORY | memory/<slug>.md + MEMORY.md pointer | A structured observation with Why/How-to-apply; too long for a one-liner |\n` +
  `| NEW_SKILL | New skill stub via skill-creator | A recurring judgment task has no skill covering it |\n` +
  `| SDO_FIX | description: field in an existing skill | A skill description contains a workflow summary, capability list, or nuance clause |\n` +
  `| LANG_GATE | Issue + gate recommendation | A banned language (Python, zsh, bash3, Perl) appeared in generated scripts or workflow files more than once across sessions |\n\n` +

  `**Required output fields per proposal:** op, target, content, citation, confidence.\n\n` +

  `**Confidence assignment rule:**\n` +
  `- high — requires a direct citation: a RECURRING tag in the recurrence table, an explicit ` +
  `user correction, or a verbatim lesson from the session brief. No citation = not high.\n` +
  `- med — plausible from context but no direct citation; inference from patterns.\n` +
  `- Below med — silently drop; do not include.\n\n` +

  `**CAPTURE vs NEW_MEMORY decision rule:**\n` +
  `- One-liner (single action-oriented sentence, ≤ 120 characters, no Why/How-to-apply body ` +
  `needed) → CAPTURE (goes into learnings.md)\n` +
  `- Structured body (needs a Why section, a How-to-apply section, or is longer than one ` +
  `sentence) → NEW_MEMORY (goes into memory/<slug>.md with a MEMORY.md pointer)\n\n` +

  `**Language compliance sweep** — scan the LEARNINGS and MEMORY INDEX for any mention of ` +
  `banned language violations: Python scripts, zsh scripts, bash3 (#!/bin/bash) shebangs, ` +
  `Perl scripts, or workflow files with wrong extensions. For each violation pattern found:\n` +
  `- If it appears once → CAPTURE (one-liner reminder in learnings.md).\n` +
  `- If it appears in 2 or more sessions or recurs despite a prior CAPTURE → LANG_GATE: propose ` +
  `filing an issue to tighten the matching pre-commit hook (block-zsh-hazards.sh for ` +
  `zsh/bash3, scripting-language-policy guard for Python/Perl, a new gate for workflow ` +
  `extensions). Include the specific gate recommendation in content.\n` +
  `- Assign confidence: high when the citation is a RECURRING tag; med when inferred from a ` +
  `single learning entry.\n\n` +

  `Include only confidence: high and confidence: med proposals. Order by confidence descending, ` +
  `then by actionability. Be concrete and evidence-based — do not propose an operation unless ` +
  `the citation supports it.\n\n` +

  `---\n\n` +
  `PERSISTENT RECORD:\n${persistentRecord}\n\n` +
  (sessionStats
    ? `SESSION STATS (from session-context-growth.sh):\n${sessionStats}\n\n`
    : '') +
  (sessionBrief
    ? `SESSION BRIEF:\n${sessionBrief}`
    : `(No session brief provided — synthesize from persistent record only.)`),
  { schema: PROPOSALS_SCHEMA, label: 'synthesis', phase: 'Synthesize' }
)
log('synthesis: done')

if (!propsResult) {
  log('AGENT_ERROR: synthesis agent returned null')
  return { status: 'AGENT_ERROR', failedAgent: 'synthesis' }
}

return {
  status: 'PROPOSALS_READY',
  persistentRecord,
  proposals: propsResult.proposals,
}
