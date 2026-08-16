export const meta = {
  name: 'issue-fix-sweep',
  description: 'Enumerate open kind:bug entries, sort P0→P3, apply optional priority filter, and return the sorted list. The calling skill drives the per-bug loop — posting a text message before and after each issue-fix Workflow call — so results are visible in the conversation window. Optional args.priority limits to one tier.',
  whenToUse: 'When the issue-fix-sweep skill needs a priority-sorted bug list to iterate over. Returns { bugs: [{id, priority}], totalCount, untaggedCount }. The skill then loops, calling Workflow({ name: "issue-fix", args: { bugId } }) one at a time and posting each result as a text message.',
  phases: [
    { title: 'Enumerate', detail: 'run plan-bug-enumerate.sh; extract id+priority via awk; sort P0→P3; apply optional priority filter; return list to skill' },
  ],
}

// ─── Enumerate open bugs and return a sorted list to the calling skill ────────
//
// The skill drives the per-bug loop (text messages → conversation window).
// This workflow only does the enumeration so the LLM never has to copy
// raw script output around or figure out what format to pass.

phase('Enumerate')

const ENUM_SCHEMA = {
  type: 'object',
  properties: {
    bugs: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id:       { type: 'string' },
          priority: { type: 'string', enum: ['P0', 'P1', 'P2', 'P3'] },
        },
        required: ['id', 'priority'],
      },
    },
    totalOpen:     { type: 'number' },
    untaggedCount: { type: 'number' },
  },
  required: ['bugs', 'totalOpen'],
}

const priorityFilter = (args && args.priority) ? args.priority.toUpperCase() : null

const enumResult = await agent(
  'Run this pipeline and return the result:\n\n' +
  '# 1. Capture total open bug count\n' +
  'TOTAL=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug | wc -l | tr -d \' \')\n\n' +
  '# 2. Extract id+priority for tagged bugs (awk stops at first priority:P* label per line)\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug \\\n' +
  "  | awk -F'\\t' 'match($3, /priority:(P[0-3])/) { print $1 \"\\t\" substr($3, RSTART+9, 2) }'" +
  (priorityFilter ? " | grep '\\t" + priorityFilter + "$'" : '') + '\n\n' +
  'Return:\n' +
  '  bugs          — array of { id, priority } for every output line from the awk pipeline\n' +
  '  totalOpen     — integer from $TOTAL (total open bugs including untagged)\n' +
  '  untaggedCount — totalOpen minus bugs.length\n\n' +
  'If the script produces no output, return { bugs: [], totalOpen: 0, untaggedCount: 0 }.',
  { label: 'enumerate', phase: 'Enumerate', schema: ENUM_SCHEMA }
)

if (!enumResult || enumResult.bugs.length === 0) {
  log('No open tagged bugs found — nothing to sweep.')
  // totalCount is totalOpen (all open bugs, tagged + untagged) — the skill uses it
  // for the "(of TOTAL total open)" display even when no tagged bugs remain.
  return { bugs: [], totalCount: enumResult ? enumResult.totalOpen : 0, untaggedCount: 0 }
}

const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }
const sorted = enumResult.bugs.slice().sort(function(a, b) {
  return (pOrd[a.priority] !== undefined ? pOrd[a.priority] : 4) -
         (pOrd[b.priority] !== undefined ? pOrd[b.priority] : 4)
})

const untaggedCount = (enumResult.untaggedCount !== undefined)
  ? enumResult.untaggedCount
  : (enumResult.totalOpen - enumResult.bugs.length)

if (untaggedCount > 0) {
  log('Warning: ' + untaggedCount + ' bug(s) have no priority:P* label and were skipped. Run /plan-lifecycle:issue-triage.')
}
if (priorityFilter) {
  log('Priority filter: ' + priorityFilter + ' — ' + sorted.length + ' bug(s).')
}

log('Enumerate complete: ' + sorted.length + ' tagged bugs sorted P0→P3 (of ' + enumResult.totalOpen + ' total open). Returning list to skill.')

return {
  bugs:          sorted,
  totalCount:    enumResult.totalOpen,
  untaggedCount,
}
