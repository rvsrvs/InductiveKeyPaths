export const meta = {
  name: 'issue-fix-sweep',
  description: 'Enumerate open kind:bug entries, sort P0→P3, and process each via the issue-fix sub-workflow — logging each result immediately. Already-closed bugs disappear from enumeration, so re-invoking naturally resumes from the first still-open bug. Optional args.priority limits to one tier.',
  whenToUse: 'When you want to process all open kind:bug entries end-to-end: enumerate, assess, fix or close, and record each result. No args required for a full sweep; pass args.priority ("P2" etc.) to limit to one priority tier.',
  phases: [
    { title: 'Enumerate', detail: 'run plan-bug-enumerate.sh; extract id+priority via awk; sort P0→P3; apply optional priority filter' },
    { title: 'Fix',       detail: 'for each bug call workflow(issue-fix); log result immediately; accumulate counts' },
  ],
}

// ─── Phase 1: Enumerate ───────────────────────────────────────────────────────
//
// Ask one agent to run the enumeration script, pipe through awk to extract just
// id+priority (compact — avoids truncation of full TSV with titles), and return
// a sorted array. If the agent truncates, missed bugs stay open and appear on
// the next run. No args.bugsRaw needed — the workflow is self-contained.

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
    totalOpen: { type: 'number' },
  },
  required: ['bugs', 'totalOpen'],
}

const priorityFilter = (args && args.priority) ? args.priority.toUpperCase() : null

const enumResult = await agent(
  'Run this pipeline and return the result:\n\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug \\\n' +
  "  | awk -F'\\t' 'match($3, /priority:(P[0-3])/) { print $1 \"\\t\" substr($3, RSTART+9, 2) }'" +
  (priorityFilter ? " | grep '\\t" + priorityFilter + "$'" : '') + '\n\n' +
  'Each output line is: id<TAB>priority (e.g. "abc123\\tP2").\n' +
  'Return:\n' +
  '  bugs      — array of { id, priority } for every output line\n' +
  '  totalOpen — total line count from plan-bug-enumerate.sh BEFORE the awk filter\n' +
  '              (run: plan-bug-enumerate.sh --kind bug | wc -l)\n\n' +
  'If the script produces no output, return { bugs: [], totalOpen: 0 }.',
  { label: 'enumerate', phase: 'Enumerate', schema: ENUM_SCHEMA }
)

if (!enumResult || enumResult.bugs.length === 0) {
  log('No open tagged bugs found — nothing to sweep.')
  return { totalCount: enumResult ? enumResult.totalOpen : 0, swept: 0, fixed: 0, closedStale: 0, closedNA: 0, failed: 0, errors: 0 }
}

const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }
var bugs = enumResult.bugs.slice().sort(function(a, b) {
  return (pOrd[a.priority] !== undefined ? pOrd[a.priority] : 4) -
         (pOrd[b.priority] !== undefined ? pOrd[b.priority] : 4)
})

var untaggedCount = enumResult.totalOpen - enumResult.bugs.length
if (untaggedCount > 0) {
  log('Warning: ' + untaggedCount + ' bug(s) have no priority:P* label and were skipped. Run /issue-triage.')
}
if (priorityFilter) {
  log('Priority filter: ' + priorityFilter + ' only — ' + bugs.length + ' bug(s).')
} else {
  log(bugs.length + ' tagged bugs, sorted P0→P3. Starting fix loop…')
}

// ─── Phase 2: Fix loop ────────────────────────────────────────────────────────
//
// Each bug is processed by the issue-fix sub-workflow. Results are logged
// immediately so progress is visible in the conversation window.
//
// Resume: already-closed bugs disappear from plan-bug-enumerate.sh output.
// Re-invoking the skill re-enumerates open bugs, resuming automatically.

phase('Fix')

var fixed = 0, closedStale = 0, closedNA = 0, failed = 0, errors = 0

for (var i = 0; i < bugs.length; i++) {
  var bug = bugs[i]
  log('[' + (i + 1) + '/' + bugs.length + '] ' + bug.priority + ' — ' + bug.id.slice(0, 8) + '…')

  const result = await workflow('issue-fix', { bugId: bug.id })

  if (result) {
    log('→ ' + (result.action || 'unknown') + ': ' + (result.summary || '').slice(0, 120))
    if      (result.action === 'fixed')                fixed++
    else if (result.action === 'closed-stale')         closedStale++
    else if (result.action === 'closed-notapplicable') closedNA++
    else if (result.action === 'error')                errors++
    else                                               failed++
  } else {
    log('→ error: issue-fix returned null')
    errors++
  }
}

log('Sweep complete — Fixed:' + fixed + ' | Stale:' + closedStale + ' | N/A:' + closedNA + ' | Failed:' + failed + ' | Errors:' + errors)
return {
  totalCount: enumResult.totalOpen,
  swept:      bugs.length,
  fixed,
  closedStale,
  closedNA,
  failed,
  errors,
}
