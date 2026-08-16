// GENERATED FROM session-refine.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: meta   spec sha: 5d5870f
export const meta = {
  name: 'session-refine',
  description: 'Gather persistent record and synthesize CRUD proposals for memory and skill layer improvements',
  whenToUse: 'When the user asks to improve or tune the harness, after a plan phase completes and recurring friction was felt, or when learnings.md has grown and has not been pruned in a while.',
  phases: [
    { title: 'Gather', detail: 'run session-refine-context.sh (persistent record) and session-context-growth.sh (session stats) in parallel' },
    { title: 'Synthesize', detail: 'one agent proposes CRUD operations from the persistent record, the session stats and the session brief' },
  ],
}

const sessionBrief = (args && args.sessionBrief) ?? ''

const transcript = (args && args.transcript) ?? ''

const sessionId = (args && args.sessionId) ?? ''

const mostRecent = (args && args.mostRecent) ?? false

const SYNTHESIZE_SCHEMA = {
  properties: {
    proposals: {
      items: {
        properties: {
          citation: { type: 'string' },
          confidence: { enum: ['high', 'med'], type: 'string' },
          content: { type: 'string' },
          op: { enum: ['CAPTURE', 'NEW_MEMORY', 'NEW_SKILL', 'SDO_FIX', 'LANG_GATE'], type: 'string' },
          target: { type: 'string' },
        },
        required: ['op', 'target', 'content', 'citation', 'confidence'],
        type: 'object',
      },
      type: 'array',
    },
  },
  required: ['proposals'],
  type: 'object',
}

phase('Gather')

const [record, stats] = await parallel([
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-refine-context.sh'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'gather:persistent-record', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-context-growth.sh ${transcript !== '' ? '--transcript "' + transcript + '"' : sessionId !== '' ? '--session-id "' + sessionId + '"' : mostRecent ? '--most-recent' : ''}'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'gather:session-stats', phase: 'Gather' }
  ),
])
const gather = [record, stats]

phase('Synthesize')

const synthesize = await agent(
  `You are a harness synthesis agent. Your job is to propose CRUD operations that improve the
project's memory and skill layers based on recurring patterns, friction signals, and the
persistent record below.

**CRUD schema** — propose only operations from this table:

| op | Target | When to propose |
|---|---|---|
| CAPTURE | learnings.md (one-liner lesson) | A non-obvious lesson or correction recurred |
| NEW_MEMORY | memory/<slug>.md + MEMORY.md pointer | A structured observation with Why/How-to-apply; too long for a one-liner |
| NEW_SKILL | New skill stub via skill-creator | A recurring judgment task has no skill covering it |
| SDO_FIX | description: field in an existing skill | A skill description contains a workflow summary, capability list, or nuance clause |
| LANG_GATE | Issue + gate recommendation | A banned language (Python, zsh, bash3, Perl) appeared in generated scripts or workflow files more than once across sessions |

**Required output fields per proposal:** op, target, content, citation, confidence.

**Confidence assignment rule:**
- high — requires a direct citation: a RECURRING tag in the recurrence table, an explicit
  user correction, or a verbatim lesson from the session brief. No citation = not high.
- med — plausible from context but no direct citation; inference from patterns.
- Below med — silently drop; do not include.

**CAPTURE vs NEW_MEMORY decision rule:**
- One-liner (single action-oriented sentence, no longer than 120 characters, no
  Why/How-to-apply body needed) → CAPTURE (goes into learnings.md)
- Structured body (needs a Why section, a How-to-apply section, or is longer than one
  sentence) → NEW_MEMORY (goes into memory/<slug>.md with a MEMORY.md pointer)

**Language compliance sweep** — scan the LEARNINGS and MEMORY INDEX for any mention of
banned language violations: Python scripts, zsh scripts, bash3 (#!/bin/bash) shebangs,
Perl scripts, or workflow files with wrong extensions. For each violation pattern found:
- If it appears once → CAPTURE (one-liner reminder in learnings.md).
- If it appears in 2 or more sessions or recurs despite a prior CAPTURE → LANG_GATE: propose
  filing an issue to tighten the matching pre-commit hook (block-zsh-hazards.sh for
  zsh/bash3, the scripting-language-policy guard for Python/Perl, a new gate for workflow
  extensions). Include the specific gate recommendation in content.
- Assign confidence: high when the citation is a RECURRING tag; med when inferred from a
  single learning entry.

Include only confidence: high and confidence: med proposals. Order by confidence descending,
then by actionability. Be concrete and evidence-based — do not propose an operation unless
the citation supports it.

---

PERSISTENT RECORD:
${record}

SESSION STATS (from session-context-growth.sh):
${stats}

SESSION BRIEF:
${sessionBrief !== '' ? sessionBrief : '(No session brief provided — synthesize from persistent record only.)'}`,
  { label: 'synthesis', phase: 'Synthesize', schema: SYNTHESIZE_SCHEMA }
)
if (!synthesize) return { failedAgent: 'synthesis', status: 'AGENT_ERROR' }

return { persistentRecord: record, proposals: synthesize.proposals, status: 'PROPOSALS_READY' }
