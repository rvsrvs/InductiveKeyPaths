// GENERATED FROM plan-implement.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: plan-lifecycle   spec sha: fd0f2dc
export const meta = {
  name: 'plan-implement',
  description: 'Run all remaining phases of a plan unattended with per-phase review gate',
  whenToUse: 'When a PlanN.md plan has remaining phases to implement end-to-end and unattended serial execution with per-phase review gates is required. Invoke via /plan-lifecycle:plan-implement; do not call directly.',
  phases: [
    { title: 'Discover', detail: 'resolve the plan file, read its checklist marks and its phase list, and subtract one from the other' },
    { title: 'Implement', detail: 'a phase-implement subagent for each remaining phase, briefed by a pre-dispatched scout' },
    { title: 'Review', detail: 'file-type review gates, the deterministic completeness gates, then a phase-review subagent' },
  ],
}

const plan = args && args.plan
if (!plan) return { error: 'args.plan is required' }

const endPhase = (args && args.endPhase) ?? ''

const DISCOVER_SCHEMA = {
  properties: { planFile: { type: 'string' }, planId: { type: 'string' }, resolved: { type: 'boolean' } },
  required: ['planId', 'planFile', 'resolved'],
  type: 'object',
}

const LEDGER_SCHEMA = {
  properties: { completedPhases: { items: { type: 'string' }, type: 'array' } },
  required: ['completedPhases'],
  type: 'object',
}

const PLAN_DATA_SCHEMA = {
  properties: {
    phases: {
      items: {
        properties: { id: { type: 'string' }, isFinal: { type: 'boolean' }, title: { type: 'string' } },
        required: ['id', 'title', 'isFinal'],
        type: 'object',
      },
      type: 'array',
    },
  },
  required: ['phases'],
  type: 'object',
}

const REMAINING_SCHEMA = {
  properties: {
    ids: { type: 'string' },
    lastIsFinal: { type: 'boolean' },
    remaining: {
      items: {
        properties: { id: { type: 'string' }, isFinal: { type: 'boolean' }, title: { type: 'string' } },
        required: ['id', 'title', 'isFinal'],
        type: 'object',
      },
      type: 'array',
    },
    remainingCount: { type: 'integer' },
  },
  required: ['remaining', 'remainingCount', 'ids', 'lastIsFinal'],
  type: 'object',
}

const FILE_TYPE_REVIEW_SCHEMA = {
  properties: { reason: { type: 'string' }, verdict: { enum: ['PASS', 'FAIL'], type: 'string' } },
  required: ['verdict'],
  type: 'object',
}

const GATES_SCHEMA = {
  properties: {
    checklistOutput: { type: 'string' },
    checklistPassed: { type: 'boolean' },
    commitOutput: { type: 'string' },
    commitPassed: { type: 'boolean' },
    failedGate: { type: 'string' },
    output: { type: 'string' },
    passed: { type: 'boolean' },
    recovery: { type: 'string' },
  },
  required: ['passed', 'failedGate', 'output'],
  type: 'object',
}

const REVIEW_SCHEMA = {
  properties: {
    findings: {
      items: {
        properties: {
          category: { enum: ['scope', 'completeness', 'test-validity', 'test-failure'], type: 'string' },
          description: { type: 'string' },
          evidence: { type: 'string' },
          file: { type: 'string' },
          severity: { enum: ['blocking', 'warning'], type: 'string' },
        },
        required: ['category', 'severity', 'description'],
        type: 'object',
      },
      type: 'array',
    },
    stopClass: { enum: ['scope', 'completeness', 'test-validity', 'test-failure'], type: 'string' },
    verdict: { enum: ['PASS', 'FAIL'], type: 'string' },
  },
  required: ['verdict', 'findings', 'stopClass'],
  type: 'object',
}

phase('Discover')

const discover = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec plan-implement-discover.sh ${plan}'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'discover', phase: 'Discover', schema: DISCOVER_SCHEMA }
)
if (!discover) return { plan: plan, status: 'DISCOVER_ERROR' }
if (!discover.resolved) return { plan: plan, status: 'DISCOVER_ERROR' }

const [ledger, plan_data] = await parallel([
  () => agent(
    `Read plans/${discover.planFile} at the repo root.

  A phase is COMPLETE when EVERY item under its "### Checklist" is marked "[x]" (none
  left as "[ ]", "[~]", or "[!]").

  Return the ordinals of all complete phases as completedPhases. Extract the ordinal from
  each "## Phase N" header — for example "## Phase 0 — Housekeeping" → "0",
  "## Phase 2.1 — ..." → "2.1".

  This is the SOURCE=file resume trace: a phase's checklist marks are committed together
  with that phase, so committed "[x]" marks are the durable record of completion.

  If no phase is fully checked, return completedPhases: [].`,
    { label: 'ledger', phase: 'Discover', schema: LEDGER_SCHEMA }
  ),
  () => agent(
    `Read plans/${discover.planFile} at the repo root.

  Return the ordered list of ALL phases (including Exports and Commit & Tag). For each
  phase, provide its id, title, and isFinal: true only for the last phase
  (Commit & Tag).

  The id must be exactly the ordinal from the "## Phase N:" header — for example
  "## Phase 1:" → id "1", "## Phase 2.1:" → id "2.1". Never prepend the plan number or
  use "/" separators.`,
    { label: 'parse-plan', phase: 'Discover', schema: PLAN_DATA_SCHEMA }
  ),
])
const read_plan = [ledger, plan_data]

const remaining = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec plan-implement-remaining.sh ${endPhase !== '' ? '--end-phase ' + endPhase : ''}' <<'HARNESS_STDIN'
{ "completedPhases": ${JSON.stringify(ledger.completedPhases, null, 2)}, "phases": ${JSON.stringify(plan_data.phases, null, 2)} }
HARNESS_STDIN

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'remaining', phase: 'Discover', schema: REMAINING_SCHEMA }
)
if (!remaining) return { plan: plan, status: 'DISCOVER_ERROR' }
if (remaining.remainingCount === 0) return { completedPhases: '[]', isFinalPhase: false, plan: plan, status: 'COMPLETE' }

log(`Running ${remaining.remainingCount} phase(s): ${remaining.ids}`)

phase('Implement')

for (const p of remaining.remaining) {
  let scout = await agent(
    `You are a Phase Scout. Read the project orientation documents and return a compact
  phase brief. Follow the spec exactly: it is \`references/scout-brief-spec.md\` inside the
  plan-lifecycle pack's phase-implement skill.

  The plan file is: plans/${discover.planFile}
  Substitute PLAN=${plan}, PHASE=${p.id}, Plan[PLAN].md=plans/${discover.planFile}
  throughout the spec.

  Return ONLY the structured brief text — no preamble, no commentary.`,
    { label: `scout:${p.id}`, phase: 'Implement' }
  )
  if (!scout) scout = `(scout returned no output — read plans/${discover.planFile} directly for Phase ${p.id} steps and checklist)`

  const impl = await agent(
    `Read and follow the plan-lifecycle pack's phase-implement SKILL.md exactly, with these
  exceptions:
  - Skip Step 4 (Phase Scout): the brief is already provided below — use it directly.
    THE BRIEF IS YOUR INPUT, NOT YOUR OUTPUT. Do not return the brief text. After reading
    it, proceed immediately to the RESUME CHECK and then to implementation. Returning the
    brief as your final response is always wrong — the workflow verifies a commit, not a
    brief.
  - Skip Step 6 (Surface ambiguities): this is an unattended run. Proceed with the most
    conservative reasonable interpretation of anything unspecified or ambiguous, and note
    any such assumption in the commit message body.
  - Skip Step 14 (Land the branch): do not push, create a PR, or merge — the
    orchestrating workflow handles that.

  PHASE SCOUT BRIEF (Step 4 already dispatched — do NOT dispatch another scout):
  --- BEGIN BRIEF ---
  ${scout}
  --- END BRIEF ---

  RESUME CHECK — before you start, look for partial work a prior failed attempt at THIS
  phase left stashed. Run \`git stash list\` and look for a line containing
  'plan-implement WIP: Phase ${p.id} (${plan})'. If a matching stash exists, do NOT
  blindly start over: inspect it with 'git stash show -p <ref>' (the <ref> is the
  'stash@{N}' at the start of the matching line) and compare it against Phase ${p.id}'s
  Steps in the plan. Then decide:
  - If the stashed work is a sound, on-scope start: apply it with 'git stash apply <ref>'
    and continue building from there.
  - If it is wrong, incomplete in a misleading way, or diverges from the plan: discard it
    and start fresh.
  Either way, state in the commit body which stash you found, whether you applied or
  discarded it, and why. If no matching stash exists, proceed normally.

  IMPORTANT: You MUST complete through Step 13 (Commit) before returning. The workflow
  verifies your commit and ledger entry immediately after you return. Do not return early
  — if a build or review step fails, fix it and continue.

  CRITICAL FAILURE MODE — do not return a gate result as final output: if your last
  action was running /swift:code-review, /meta:workflow-review, /core:script-review,
  /knowledge:markdown-review, SwiftProjectRules, swiftlint, shfmt, markdownlint, or ANY
  lint/format/review check and it returned PASS, Ready, or clean, you have NOT finished
  the phase. Gate pass is not phase complete. /meta:workflow-review returning "Ready" is
  especially dangerous — it is a pre-flight gate inside the git-commit skill, not the
  commit itself. You must continue to Steps 11 (mark every checklist item [x]), 12
  (update CHANGELOG.md), and 13 (git commit via the git-commit skill). Returning a
  "passed", "clean", "Ready", or "no violations" gate report as your final text without
  having committed is always an error.

  Plan: ${plan}  Phase: ${p.id}`,
    { label: `impl:${p.id}`, phase: 'Implement' }
  )
  if (impl === null || impl === '') {
    phase('Review')

    const triage_impl = await agent(
      `Run exactly this command, feeding it the here-document that follows on standard input:

    /opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan ${plan} --phase ${p.id} --class completeness --code impl --handoff-stdin' <<'HARNESS_STDIN'
    (no handoff — the implementing agent returned nothing)
    HARNESS_STDIN

    Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
      { label: 'triage_impl', phase: 'Review' }
    )
    if (true) {
      return {
        handoff: '(no handoff — the implementing agent returned nothing)',
        phase: p.id,
        plan: plan,
        status: 'STOPPED',
        triage: triage_impl,
      }
    }
  }

  const file_type_review = await agent(
    `Determine whether the latest commit (HEAD) touched any files matching:
    a) any *.sh under a pack's scripts/ or a skill's scripts/
    b) any .claude/workflows/*.js

  Run: git show --name-only HEAD --format=''

  For each category present:
    a) Invoke /core:script-review --no-index-check on the .sh files
    b) Invoke /meta:workflow-review --no-parity-check on the .js files

  The --no-index-check and --no-parity-check flags suppress global ecosystem checks —
  those are pre-commit responsibilities, not per-phase ones. Per-file checks still run.

  If no files match either category, return verdict=PASS, reason="no script or workflow
  files in commit". Return verdict=PASS if all reviews pass. Return verdict=FAIL with a
  reason listing each blocking finding if any review has Must-fix findings.`,
    { label: `file-type-review:${p.id}`, phase: 'Review', schema: FILE_TYPE_REVIEW_SCHEMA }
  )
  if (file_type_review.verdict === 'FAIL') {
    const triage_file_type = await agent(
      `Run exactly this command, feeding it the here-document that follows on standard input:

    /opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan ${plan} --phase ${p.id} --class completeness --code verify --handoff-stdin' <<'HARNESS_STDIN'
    ${impl}
    HARNESS_STDIN

    Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
      { label: 'triage_file_type', phase: 'Review' }
    )
    if (true) {
      return {
        handoff: impl,
        phase: p.id,
        plan: plan,
        reason: `script-review or workflow-review failed for Phase ${p.id}: ${file_type_review.reason}`,
        status: 'STOPPED',
        triage: triage_file_type,
      }
    }
  }

  const gates = await agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec plan-implement-gates.sh --plan ${plan} --phase ${p.id} --plan-file plans/${discover.planFile}'

  It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
    { label: 'gates', phase: 'Review', schema: GATES_SCHEMA }
  )
  if (!gates) {
    return {
      handoff: impl,
      phase: p.id,
      plan: plan,
      reason: `the completeness gates produced no result for Phase ${p.id}`,
      status: 'STOPPED',
    }
  }
  if (!gates.passed) {
    const triage_gates = await agent(
      `Run exactly this command, feeding it the here-document that follows on standard input:

    /opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan ${plan} --phase ${p.id} --class completeness --code accept --handoff-stdin' <<'HARNESS_STDIN'
    ${impl}
    HARNESS_STDIN

    Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
      { label: 'triage_gates', phase: 'Review' }
    )
    if (true) {
      return {
        handoff: impl,
        phase: p.id,
        plan: plan,
        reason: `the ${gates.failedGate} gate failed for Phase ${p.id}: ${gates.output}`,
        status: 'STOPPED',
        triage: triage_gates,
      }
    }
  }

  const review = await agent(
    `Read and follow the plan-lifecycle pack's phase-review SKILL.md exactly.

  Plan: ${plan}  Phase: ${p.id}

  Return the verdict, the findings, and stopClass — the category of the finding that
  would stop this phase (one of scope, completeness, test-validity, test-failure). On a
  PASS, set stopClass to "completeness"; it is not read.`,
    { label: `review:${p.id}`, phase: 'Review', schema: REVIEW_SCHEMA }
  )
  if (!review) {
    return {
      handoff: impl,
      phase: p.id,
      plan: plan,
      reason: `the phase-review agent returned nothing for Phase ${p.id}`,
      status: 'STOPPED',
    }
  }
  if (review.verdict !== 'PASS') {
    const triage_review = await agent(
      `Run exactly this command, feeding it the here-document that follows on standard input:

    /opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan ${plan} --phase ${p.id} --class ${review.stopClass} --code verify --handoff-stdin' <<'HARNESS_STDIN'
    ${impl}
    HARNESS_STDIN

    Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
      { label: 'triage_review', phase: 'Review' }
    )
    if (true) {
      return {
        findings: review.findings,
        handoff: impl,
        phase: p.id,
        plan: plan,
        reason: `phase-review returned ${review.verdict} for Phase ${p.id}`,
        status: 'STOPPED',
        triage: triage_review,
      }
    }
  }

  log(`Phase ${p.id} delivered — ${p.title}`)
}

return {
  completedPhases: remaining.ids,
  isFinalPhase: remaining.lastIsFinal,
  plan: plan,
  status: 'COMPLETE',
}
