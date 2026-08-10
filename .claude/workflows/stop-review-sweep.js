export const meta = {
  name: 'stop-review-sweep',
  description: 'Enumerate false-positive STOP bugs (completeness class), run phase-commit-gate.sh against each, close confirmed false-positives, and label ambiguous cases needs-review. When NOT to use: for non-completeness STOP bugs (scope, test-validity, test-failure) — those require manual review and this workflow will not close them.',
  whenToUse: 'When open kind:bug entries whose titles contain "STOP" and "(completeness)" have accumulated and need triage. Pass args.bugIds (array of id strings) to target specific bugs, or omit to sweep all matching open bugs.',
  phases: [
    { title: 'Enumerate', detail: 'collect target bug IDs from args.bugIds or open-bug default; parse plan-label + phase-id from each body' },
    { title: 'Gate',      detail: 'pipeline: run phase-commit-gate.sh per bug via agent; return { bug, commit, passed }' },
    { title: 'Close',     detail: 'close PASS bugs with SHA comment; label FAIL bugs needs-review' },
  ],
}

// ─── Schemas ─────────────────────────────────────────────────────────────────

const ENUMERATE_SCHEMA = {
  type: 'object',
  properties: {
    bugs: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id:         { type: 'string' },
          title:      { type: 'string' },
          labels:     { type: 'string' },
          planLabel:  { type: 'string' },
          phaseId:    { type: 'string' },
        },
        required: ['id', 'title', 'planLabel', 'phaseId'],
      },
    },
  },
  required: ['bugs'],
}

const GATE_SCHEMA = {
  type: 'object',
  properties: {
    passed:  { type: 'boolean' },
    commit:  { type: 'string' },
    output:  { type: 'string' },
  },
  required: ['passed', 'output'],
}

const RECORD_SCHEMA = {
  type: 'object',
  properties: {
    action:  { type: 'string', enum: ['closed', 'labelled', 'error'] },
    bugId:   { type: 'string' },
    detail:  { type: 'string' },
  },
  required: ['action', 'bugId'],
}

// ─── Phase 1: Enumerate ───────────────────────────────────────────────────────
//
// If args.bugIds is a non-empty array, use those directly (each must come with
// its plan-label + phase-id, which the caller encodes as "planLabel:phaseId"
// or we parse from the bug body).  Otherwise, run plan-bug-enumerate.sh and
// filter to open kind:bug entries whose title contains both "STOP" and
// "(completeness)".

phase('Enumerate')

const enumPrompt = args && args.bugIds && Array.isArray(args.bugIds) && args.bugIds.length > 0
  ? (
    'For each of these bug IDs, read the bug body with:\n\n' +
    '  git -C "$(git rev-parse --show-toplevel)" bug bug show <id>\n\n' +
    'Bug IDs: ' + args.bugIds.join(' ') + '\n\n' +
    'Parse planLabel and phaseId from the body line:\n' +
    '  stop-cause: plan=<planLabel> phase=<phaseId> class=completeness\n' +
    'Also read the title from the bug show output.\n' +
    'Return bugs[] with id, title, planLabel, phaseId for each. ' +
    'If a bug body does not contain a stop-cause line, omit that bug from the array and log it.'
  )
  : (
    'Run this command and parse its tab-separated output:\n\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug\n\n' +
    'Each output line is: id\\tstatus\\tlabels\\ttitle\n\n' +
    'Filter to rows whose title contains both "STOP" and "(completeness)".\n' +
    'For each matching bug, read the bug body to extract planLabel and phaseId:\n\n' +
    '  git -C "$(git rev-parse --show-toplevel)" bug bug show <id>\n\n' +
    'Parse from the body line:\n' +
    '  stop-cause: plan=<planLabel> phase=<phaseId> class=completeness\n\n' +
    'Return bugs[] with id, title, labels (raw CSV string from TSV col 3), planLabel, phaseId. ' +
    'If no bugs match, return bugs: [].'
  )

const enumResult = await agent(enumPrompt, { schema: ENUMERATE_SCHEMA, label: 'enumerate', phase: 'Enumerate' })

if (!enumResult || enumResult.bugs.length === 0) {
  log('Enumerate: no completeness STOP bugs found — nothing to sweep.')
  return { status: 'COMPLETE', swept: 0, closed: 0, labelled: 0, results: [] }
}

const bugs = enumResult.bugs.filter(Boolean)
log('Enumerate: ' + bugs.length + ' completeness STOP bug(s) found — running gate…')

// ─── Phase 2: Gate ────────────────────────────────────────────────────────────
//
// pipeline() is correct here: each bug is gated independently; there is no
// cross-item dependency.  We log as each result arrives via .then().

phase('Gate')

const gateResults = await pipeline(
  bugs,
  function(bug) {
    return agent(
      'Run the following command exactly and report the exit code and raw stdout:\n\n' +
      'REPO="$(git rev-parse --show-toplevel)"\n' +
      '/opt/homebrew/bin/bash "$REPO/.claude/scripts/phase-commit-gate.sh" \'' + bug.planLabel + '\' \'' + bug.phaseId + '\'\n\n' +
      'Return passed=true if the script exits 0; passed=false if it exits 1 or any other non-zero code.\n' +
      'Return the full stdout of the script as output (e.g. "COMMIT=<sha>\\nCLEAN=yes" or "COMMIT=MISSING").\n' +
      'If COMMIT=<sha> (not MISSING), return that SHA string in commit; otherwise return commit: "".',
      { schema: GATE_SCHEMA, label: 'gate:' + bug.id, phase: 'Gate' }
    ).then(function(r) {
      if (!r) {
        log('gate:' + bug.id + ' — no result (agent error)')
        return { bug: bug, commit: '', passed: false }
      }
      log('gate:' + bug.id + ' — ' + (r.passed ? 'PASS commit=' + (r.commit || '?') : 'FAIL') + ' — ' + r.output.split('\n')[0])
      return { bug: bug, commit: r.commit || '', passed: r.passed }
    })
  }
)

const validGateResults = gateResults.filter(Boolean)
const passCount = validGateResults.filter(function(g) { return g.passed }).length
log('Gate complete: ' + passCount + '/' + validGateResults.length + ' passed — proceeding to Close phase.')

// ─── Phase 3: Close ───────────────────────────────────────────────────────────
//
// PASS → close the bug with a comment recording the confirmed-good SHA.
// FAIL → add the needs-review label so a human can inspect.
// All git-bug mutations run via agent prompts (not inline) so the bespoke JS
// dialect's no-filesystem rule is observed. The brief requires all git-bug ops
// run under with_store_lock (flock) to avoid bleve index deadlock.

phase('Close')

const closeResults = await pipeline(
  validGateResults,
  function(gateResult) {
    const bug = gateResult.bug
    if (gateResult.passed) {
      const sha = gateResult.commit || '(sha not captured)'
      return agent(
        'Run these commands in order. All git-bug write operations must be wrapped under\n' +
        'the shared store lock to prevent bleve index deadlock. Use with_store_lock by\n' +
        'sourcing the library:\n\n' +
        'REPO="$(git rev-parse --show-toplevel)"\n\n' +
        'Step 1 — add a confirming comment:\n' +
        '  source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"\n' +
        '  with_store_lock git bug bug comment add ' + bug.id + ' --message "false-positive confirmed; commit at ' + sha + ' — phase-commit-gate.sh exits 0"\n\n' +
        'Step 2 — close the bug:\n' +
        '  with_store_lock git bug bug status close ' + bug.id + '\n\n' +
        'Wait for each step to succeed before running the next. Report any error output.\n' +
        'Return action="closed", bugId="' + bug.id + '", detail="commit ' + sha + '".',
        { schema: RECORD_SCHEMA, label: 'close:' + bug.id, phase: 'Close' }
      ).then(function(r) {
        if (!r) {
          log('close:' + bug.id + ' — no result (agent error)')
          return { action: 'error', bugId: bug.id, detail: 'close agent returned null' }
        }
        log('close:' + bug.id + ' — ' + r.action + ' (SHA: ' + sha + ')')
        return r
      })
    } else {
      return agent(
        'Run these commands in order. All git-bug write operations must be wrapped under\n' +
        'the shared store lock to prevent bleve index deadlock.\n\n' +
        'REPO="$(git rev-parse --show-toplevel)"\n\n' +
        'Step 1 — add the needs-review label:\n' +
        '  source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"\n' +
        '  with_store_lock git bug bug label new ' + bug.id + ' needs-review\n\n' +
        'Step 2 — add an explanatory comment:\n' +
        '  with_store_lock git bug bug comment add ' + bug.id + ' --message "stop-review-sweep: phase-commit-gate.sh exits 1 (COMMIT=MISSING) — cannot confirm false-positive; labelled needs-review for manual inspection"\n\n' +
        'Wait for each step to succeed before running the next. Report any error output.\n' +
        'Return action="labelled", bugId="' + bug.id + '", detail="needs-review label added".',
        { schema: RECORD_SCHEMA, label: 'label:' + bug.id, phase: 'Close' }
      ).then(function(r) {
        if (!r) {
          log('label:' + bug.id + ' — no result (agent error)')
          return { action: 'error', bugId: bug.id, detail: 'label agent returned null' }
        }
        log('label:' + bug.id + ' — ' + r.action)
        return r
      })
    }
  }
)

const validCloseResults = closeResults.filter(Boolean)
var closedCount = 0
var labelledCount = 0
var errorCount = 0
for (var i = 0; i < validCloseResults.length; i++) {
  var cr = validCloseResults[i]
  if (cr.action === 'closed') closedCount++
  else if (cr.action === 'labelled') labelledCount++
  else errorCount++
}

log(
  'Sweep complete — closed: ' + closedCount +
  ', labelled needs-review: ' + labelledCount +
  ', errors: ' + errorCount +
  ' (of ' + bugs.length + ' total)'
)

return {
  status: 'COMPLETE',
  swept: bugs.length,
  closed: closedCount,
  labelled: labelledCount,
  errors: errorCount,
  results: validCloseResults,
}
