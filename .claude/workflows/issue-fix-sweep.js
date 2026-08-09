export const meta = {
  name: 'issue-fix-sweep',
  description: 'Prepare all open bugs (reading persisted priority:P* labels) and return a priority-sorted list for the calling skill to drive. Does NOT run fixes — the skill calls issue-fix per bug so each result appears in the conversation window. Optional args.priority (e.g. "P2") limits to one tier. When NOT to use: use /issue-fix for a single known bug ID, or /issue-triage when you only need a priority report without attempting fixes.',
  whenToUse: 'Called by the issue-fix-sweep skill to enumerate and sort open kind:bug entries before a conversation-driven fix loop. Pass args.priority to scope to one tier (e.g. run P1 and P2 in parallel on separate worktrees). Returns { bugs, totalCount } — the skill loops, calling issue-fix per bug and reporting each result inline.',
  phases: [
    { title: 'Prepare', detail: 'enumerate open bugs; split by priority:P* label; warn on untagged; apply optional priority filter; sort; return list' },
  ],
}

// ─── Priority ordering ────────────────────────────────────────────────────────

const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }

// Parse a labels string (tab-separated TSV field) and return the first matching
// priority:P* value, or null if none found.
function parsePriority(labelsStr) {
  if (!labelsStr) return null
  var parts = labelsStr.split(/\s+/)
  for (var i = 0; i < parts.length; i++) {
    var m = parts[i].match(/^priority:(P[0-3])$/i)
    if (m) return m[1].toUpperCase()
  }
  return null
}

// ─── Phase 1: Prepare ─────────────────────────────────────────────────────────
//
// Pure JS — no LLM agents. Reads persisted priority:P* labels and splits bugs
// into tagged (has priority:P*) and untagged (no priority label at all).
// Returns { bugs, totalCount } for the skill to drive the fix loop.

phase('Prepare')

const enumerated = await agent(
  'Run this command and parse its tab-separated output:\n\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug\n\n' +
  'Each output line is: id\\tstatus\\tlabels\\ttitle\n' +
  'Return all bugs in the "bugs" array. If the command produces no output, return bugs: [].',
  {
    label: 'enumerate',
    phase: 'Prepare',
    schema: {
      type: 'object',
      properties: {
        bugs: {
          type: 'array',
          items: {
            type: 'object',
            properties: {
              id:     { type: 'string' },
              status: { type: 'string' },
              labels: { type: 'string' },
              title:  { type: 'string' },
            },
            required: ['id', 'status', 'title'],
          },
        },
      },
      required: ['bugs'],
    },
  }
)

if (!enumerated || enumerated.bugs.length === 0) {
  log('No open bugs found — nothing to sweep.')
  return { bugs: [], totalCount: 0 }
}

const totalCount = enumerated.bugs.length
log(totalCount + ' open bugs found — splitting by priority:P* label…')

// Pure-JS split: tagged vs untagged based on persisted priority:P* labels.
var taggedBugs = []
var untaggedIds = []

for (var i = 0; i < enumerated.bugs.length; i++) {
  var bug = enumerated.bugs[i]
  var priority = parsePriority(bug.labels || '')
  if (priority) {
    taggedBugs.push({ id: bug.id, title: bug.title, priority: priority })
  } else {
    untaggedIds.push(bug.id)
  }
}

if (untaggedIds.length > 0) {
  log(
    'Warning: ' + untaggedIds.length + ' bugs have no priority label and will be skipped.\n' +
    'Run: /issue-triage with these IDs: ' + untaggedIds.join(' ')
  )
}

// Sort tagged bugs P0→P3.
taggedBugs.sort(function(a, b) {
  return (pOrd[a.priority] !== undefined ? pOrd[a.priority] : 4) -
         (pOrd[b.priority] !== undefined ? pOrd[b.priority] : 4)
})

// Optional single-tier filter: args.priority = "P0"|"P1"|"P2"|"P3"
var priorityFilter = (args && args.priority) ? args.priority.toUpperCase() : null
if (priorityFilter) {
  taggedBugs = taggedBugs.filter(function(b) { return b.priority === priorityFilter })
  log('Priority filter active: ' + priorityFilter + ' only — ' + taggedBugs.length + ' matching bug(s).')
}

if (taggedBugs.length === 0) {
  var noTagMsg = priorityFilter
    ? 'No ' + priorityFilter + ' bugs to sweep.'
    : 'No tagged bugs to sweep — all ' + totalCount + ' open bugs lack a priority:P* label.'
  log(noTagMsg)
  return {
    bugs: [],
    totalCount,
    warning: noTagMsg + (!priorityFilter && untaggedIds.length > 0 ? ' Run `/issue-triage` for: ' + untaggedIds.join(' ') : ''),
  }
}

var sweepLabel = priorityFilter
  ? (taggedBugs.length + ' ' + priorityFilter + ' bug(s)')
  : (taggedBugs.length + ' tagged bugs sorted P0→P3')
log('Prepare complete: ' + sweepLabel + '. Returning list to skill for per-bug reporting.')

return { bugs: taggedBugs, totalCount }
