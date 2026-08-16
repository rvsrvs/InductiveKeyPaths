// GENERATED FROM issue-fix.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: plan-lifecycle   spec sha: 545f09e
export const meta = {
  name: 'issue-fix',
  description: 'Assess a single bug: close stale/not-applicable with rationale, or fix with tests + build verify + commit, then record the outcome. When NOT to use: invoke /plan-lifecycle:issue-review directly when you only need to inspect, annotate, or label a bug without attempting a fix.',
  whenToUse: 'When asked to fix or close a specific git-bug entry by ID. Also called by issue-fix-sweep for each bug in a serial sweep.',
  phases: [
    { title: 'Read', detail: 'load the full bug record as JSON' },
    { title: 'Assess', detail: 'classify as close-stale, close-notapplicable, or fix' },
    { title: 'Fix', detail: 'implement minimal fix + write tests; build + run tests + commit' },
    { title: 'Record', detail: 'comment + close (fixed/dismissed) or comment only (failed, left open)' },
  ],
}

const bugId = args && args.bugId
if (!bugId) return { error: 'args.bugId is required' }

const READ_SCHEMA = {
  properties: {
    body: { type: 'string' },
    comments: { items: { type: 'string' }, type: 'array' },
    id: { type: 'string' },
    labels: { items: { type: 'string' }, type: 'array' },
    status: { type: 'string' },
    title: { type: 'string' },
  },
  required: ['id', 'title', 'status', 'labels', 'body', 'comments'],
  type: 'object',
}

const ASSESS_SCHEMA = {
  properties: {
    action: { enum: ['close-stale', 'close-notapplicable', 'fix'], type: 'string' },
    reason: { type: 'string' },
  },
  required: ['action', 'reason'],
  type: 'object',
}

const DISMISS_SCHEMA = {
  properties: {
    attempts: { type: 'integer' },
    closed: { type: 'boolean' },
    commented: { type: 'boolean' },
    id: { type: 'string' },
  },
  required: ['id', 'commented', 'closed', 'attempts'],
  type: 'object',
}

const IMPLEMENT_SCHEMA = {
  properties: {
    blocker: { type: 'string' },
    filesChanged: { items: { type: 'string' }, type: 'array' },
    fixDescription: { type: 'string' },
    implemented: { type: 'boolean' },
    testDescription: { type: 'string' },
  },
  required: ['implemented', 'fixDescription'],
  type: 'object',
}

const VERIFY_SCHEMA = {
  properties: {
    buildPassed: { type: 'boolean' },
    commitSha: { type: 'string' },
    committed: { type: 'boolean' },
    failureDetail: { type: 'string' },
    testsPassed: { type: 'boolean' },
  },
  required: ['buildPassed', 'testsPassed', 'committed'],
  type: 'object',
}

const CLOSE_FIXED_SCHEMA = {
  properties: {
    attempts: { type: 'integer' },
    closed: { type: 'boolean' },
    commented: { type: 'boolean' },
    id: { type: 'string' },
  },
  required: ['id', 'commented', 'closed', 'attempts'],
  type: 'object',
}

phase('Read')

const read = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec issue-review.sh --id ${bugId} --json'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'read', phase: 'Read', schema: READ_SCHEMA }
)
if (!read) return { action: 'error', bugId: bugId, success: false, summary: `Could not read bug ${bugId}` }
if (bugId === '') return { action: 'error', bugId: '', success: false, summary: 'No bugId provided in args' }

log(`Read: "${read.title}" (${read.status}) — labels: ${JSON.stringify(read.labels, null, 2)}`)

phase('Assess')

const assess = await agent(
  `You are assessing a bug in the InductiveKeyPath Swift package — a library providing
inductive key paths and case paths for type-safe, composable traversal of Swift types.

Bug ${bugId}:
  Title:  ${read.title}
  Status: ${read.status}
  Labels: ${JSON.stringify(read.labels, null, 2)}
  Body:
${read.body}

Prior comments:
${JSON.stringify(read.comments, null, 2)}

Choose exactly one action:

  "close-stale"         — The referenced code, API, or condition no longer exists.
                          The bug is obsolete or was already resolved but never closed.

  "close-notapplicable" — A design decision renders it moot; it is a duplicate; it
                          describes intentional behaviour; it is a feature request; or
                          it is out of scope for this package.

  "fix"                 — A real, reproducible defect whose root cause is identifiable
                          in the current codebase and addressable without a new plan.

Return the chosen action and a clear one-paragraph reason.`,
  { label: `assess:${bugId}`, phase: 'Assess', schema: ASSESS_SCHEMA }
)
if (!assess) return { action: 'error', bugId: bugId, success: false, summary: 'Assessment agent returned null' }
if (assess.action !== 'fix') {
  phase('Record')

  const dismiss = await agent(
    `Run exactly this command, feeding it the here-document that follows on standard input:

  /opt/homebrew/bin/bash -c 'harness exec issue-close.sh --id ${bugId} --comment-stdin' <<'HARNESS_STDIN'
  ${assess.action === 'close-stale' ? 'Stale' : 'Not applicable'} — automated assessment (issue-fix): ${assess.reason}
  HARNESS_STDIN

  It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
    { label: 'dismiss', phase: 'Record', schema: DISMISS_SCHEMA }
  )
  if (!dismiss) {
    return {
      action: 'error',
      bugId: bugId,
      success: false,
      summary: `Could not comment or close bug ${bugId}`,
    }
  }
  if (dismiss.closed) {
    return {
      action: assess.action === 'close-stale' ? 'closed-stale' : 'closed-notapplicable',
      bugId: bugId,
      success: true,
      summary: assess.reason,
    }
  }
  if (!dismiss.closed) {
    return {
      action: 'failed',
      bugId: bugId,
      success: false,
      summary: `The bug was commented but ${dismiss.attempts} close attempt(s) did not take effect — left open for manual follow-up.`,
    }
  }
}

phase('Fix')

const implement = await agent(
  `Implement a targeted fix for this bug in the InductiveKeyPath Swift package.

Bug ${bugId}: ${read.title}
Root cause (from assessment): ${assess.reason}
Body:
${read.body}

Follow these steps exactly:

1. LOCATE — Use XcodeGrep and XcodeRead (or XcodeGlob) to find the file(s) responsible
   for the defect. Read the relevant source and test files before making any changes.

2. FIX — Apply the minimal targeted change to address the root cause. Do not refactor,
   rename, or clean up unrelated code. Do not add features.

3. TEST — Write a new @Test function (import Testing — use the Swift Testing framework)
   that reproduces the bug on the unfixed code (note this in a comment) and passes
   after the fix. Place it in the most appropriate existing test file.
   If a unit test genuinely cannot be written (external state, pure build issue),
   explain why in the "blocker" field but still set implemented=true.

Return:
  implemented     — true if code edits were made; false if nothing could be changed
  filesChanged    — paths of edited files (relative to repo root)
  fixDescription  — what was changed and why it fixes the root cause (1-2 sentences)
  testDescription — what the new test covers (1 sentence), or why one could not be written
  blocker         — only when implemented=false: what prevented the fix`,
  { label: `implement:${bugId}`, phase: 'Fix', schema: IMPLEMENT_SCHEMA }
)
if (!implement) {
  return {
    action: 'failed',
    bugId: bugId,
    success: false,
    summary: 'Implementation agent returned no result',
  }
}
if (!implement.implemented) {
  phase('Record')

  const record_blocked = await agent(
    `Run exactly this command, feeding it the here-document that follows on standard input:

  /opt/homebrew/bin/bash -c 'harness exec issue-review.sh --id ${bugId} --comment-stdin' <<'HARNESS_STDIN'
  Automated fix attempt (issue-fix): implementation could not proceed. ${implement.blocker} — left open for manual follow-up.
  HARNESS_STDIN

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'record_blocked', phase: 'Record' }
  )
  if (true) return { action: 'failed', bugId: bugId, success: false, summary: implement.blocker }
}

phase('Fix')

log(`Implement: changed ${JSON.stringify(implement.filesChanged, null, 2)} — ${implement.fixDescription}`)

const verify = await agent(
  `Verify the fix for bug ${bugId} and commit it if build and tests pass.

Changed files: ${JSON.stringify(implement.filesChanged, null, 2)}
Fix: ${implement.fixDescription}
Test: ${implement.testDescription}

Steps:

1. BUILD — Run BuildProject via the Xcode MCP tool. Zero warnings required (project
   treats warnings as errors). If it fails, collect ALL diagnostics, fix every issue
   in one pass, then rebuild once. If still failing, set buildPassed=false.

2. TEST — Run RunAllTests (or RunSomeTests for the affected suite). If tests fail,
   fix them in one repair pass, then re-run once. If still failing, set testsPassed=false.

3. COMMIT — Only if buildPassed=true AND testsPassed=true:
   Use the Skill tool to invoke the "vcs:git-commit" skill.
   Files to stage: ${JSON.stringify(implement.filesChanged, null, 2)}
   Title: fix(${bugId}): ${read.title}
   Body: ${implement.fixDescription} ${implement.testDescription}

Return: buildPassed, testsPassed, committed (true only if git-commit succeeded),
commitSha (if available), failureDetail (non-empty only on failure).`,
  { label: `verify:${bugId}`, phase: 'Fix', schema: VERIFY_SCHEMA }
)
if (!verify) return { action: 'failed', bugId: bugId, success: false, summary: 'Verify agent returned no result' }
if (verify.buildPassed && verify.testsPassed && verify.committed) {
  phase('Record')

  const close_fixed = await agent(
    `Run exactly this command, feeding it the here-document that follows on standard input:

  /opt/homebrew/bin/bash -c 'harness exec issue-close.sh --id ${bugId} --comment-stdin' <<'HARNESS_STDIN'
  Fixed by automated issue-fix sweep. ${implement.fixDescription} Test: ${implement.testDescription} Commit: ${verify.commitSha}
  HARNESS_STDIN

  It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
    { label: 'close_fixed', phase: 'Record', schema: CLOSE_FIXED_SCHEMA }
  )
  if (!close_fixed) {
    return {
      action: 'fixed',
      bugId: bugId,
      success: true,
      summary: `${implement.fixDescription} (the bug could not be closed — close it by hand)`,
    }
  }
  if (close_fixed.closed) return { action: 'fixed', bugId: bugId, success: true, summary: implement.fixDescription }
  if (!close_fixed.closed) {
    return {
      action: 'fixed',
      bugId: bugId,
      success: true,
      summary: `${implement.fixDescription} — the fix landed but ${close_fixed.attempts} close attempt(s) did not take effect; close the bug by hand.`,
    }
  }
}

const record_failed = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec issue-review.sh --id ${bugId} --comment-stdin' <<'HARNESS_STDIN'
Automated fix attempt (issue-fix): ${implement.fixDescription} — blocked by: ${verify.failureDetail !== '' ? verify.failureDetail : (verify.buildPassed ? 'Tests failed' : 'Build failed')}. Left open for manual follow-up.
HARNESS_STDIN

Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
  { label: 'record_failed', phase: 'Record' }
)

return {
  action: 'failed',
  bugId: bugId,
  success: false,
  summary: verify.failureDetail !== '' ? verify.failureDetail : (verify.buildPassed ? 'Tests failed' : 'Build failed'),
}
