export const meta = {
  name: 'session-audit',
  description: 'Parallel session-signal gather, then synthesis into prioritized gap findings.',
  whenToUse: 'When a session is winding down and you want to surface missed skill invocations, script gaps, permission prompts signaling candidate scripts, or language-policy violations in files generated this session.',
  phases: [
    { title: 'Gather', detail: 'parallel: context growth, permission gaps, subagent audit, inventory, language compliance, LLM-as-script detection, interrupt audit' },
    { title: 'Analyze', detail: 'synthesis agent produces structured gap findings from all gathered signals' },
  ],
}

// ── Schemas ──────────────────────────────────────────────────────────────────

const GATHER_SCHEMA = {
  type: 'object',
  properties: { output: { type: 'string' } },
  required: ['output'],
}

const FINDINGS_SCHEMA = {
  type: 'object',
  properties: {
    skillGaps: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          skill:           { type: 'string' },
          evidence:        { type: 'string' },
          verdict:         { type: 'string', enum: ['missed-invocation', 'discoverability-issue', 'possible'] },
          recommendation:  { type: 'string' },
        },
        required: ['skill', 'evidence', 'verdict', 'recommendation'],
      },
    },
    scriptGaps: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          script:         { type: 'string' },
          pattern:        { type: 'string' },
          recommendation: { type: 'string' },
        },
        required: ['script', 'pattern', 'recommendation'],
      },
    },
    slowScripts: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          script:    { type: 'string' },
          elapsed:   { type: 'string' },
          threshold: { type: 'string' },
          cause:     { type: 'string' },
        },
        required: ['script', 'elapsed', 'threshold', 'cause'],
      },
    },
    permissionGaps: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          command:        { type: 'string' },
          count:          { type: 'number' },
          classification: { type: 'string', enum: ['SCRIPT_CANDIDATE', 'ALLOWLIST_CANDIDATE', 'ALLOWED'] },
          recommendedFix: { type: 'string' },
        },
        required: ['command', 'count', 'classification', 'recommendedFix'],
      },
    },
    languageViolations: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          file:          { type: 'string' },
          violationType: { type: 'string' },
          requiredForm:  { type: 'string' },
          gate:          { type: 'string' },
        },
        required: ['file', 'violationType', 'requiredForm', 'gate'],
      },
    },
    interruptedCalls: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          toolName:        { type: 'string' },
          command:         { type: 'string' },
          classification:  { type: 'string', enum: [
            'INTERRUPTED_APPROVED', 'INTERRUPTED_DENIED',
            'UNLISTED_FAST', 'ALLOWLISTED', 'BYPASS', 'UNKNOWN_TIMING'
          ]},
          count:           { type: 'number' },
          deltaMsAvg:      { type: 'number' },
          recommendedFix:  { type: 'string' },
        },
        required: ['toolName', 'command', 'classification', 'count', 'recommendedFix'],
      },
    },
    topRecommendations: {
      type: 'array',
      items: { type: 'string' },
      maxItems: 2,
    },
    closedThisSession: {
      type: 'array',
      items: { type: 'string' },
    },
  },
  required: [
    'skillGaps', 'scriptGaps', 'slowScripts',
    'permissionGaps', 'languageViolations', 'interruptedCalls',
    'topRecommendations', 'closedThisSession',
  ],
}

// ── Args ─────────────────────────────────────────────────────────────────────

// args: { since?: string, transcript?: string, sessionId?: string, mostRecent?: boolean }
const since      = (args && args.since)      ? String(args.since)      : ''
const transcript = (args && args.transcript) ? String(args.transcript) : ''
const sessionId  = (args && args.sessionId)  ? String(args.sessionId)  : ''
const mostRecent = (args && args.mostRecent) ? Boolean(args.mostRecent) : false

// Resolve the effective transcript path:
// --session-id and --most-recent are forwarded directly to session-context-growth.sh
// which resolves them to a file; the resolved path is then used for other scripts.
// For session-id / most-recent, we pass the flag to context-growth and accept that
// other scripts (permission-gaps, timing-audit) receive the same resolved transcript
// only if transcript was explicitly provided. This is conservative: the new flags
// are forwarded to session-context-growth.sh; other gather scripts continue to
// require an explicit --transcript path.
// Escape embedded single quotes so the values are safe inside single-quoted
// shell strings (e.g. a path like "Rob's Work" → "Rob'\''s Work").
const sqEscape = v => v.replace(/'/g, "'\\''")
const sinceFlag          = since      ? `--since '${sqEscape(since)}'`           : ''
const transcriptFlag     = transcript ? `--transcript '${sqEscape(transcript)}'` : ''
const sessionIdFlag      = sessionId  ? `--session-id '${sqEscape(sessionId)}'`  : ''
const mostRecentFlag     = mostRecent ? '--most-recent'                 : ''

// The session-context-growth invocation uses the most specific flag available.
// Priority: explicit transcript > session-id > most-recent > auto-detect.
const contextGrowthFlag =
  transcript ? transcriptFlag :
  sessionId  ? sessionIdFlag  :
  mostRecent ? mostRecentFlag :
  ''

// ── Phase: Gather (all seven collectors run in parallel) ─────────────────────

phase('Gather')

const gathered = await parallel([

  // 1. Context growth — per-turn context size, scriptability scoring
  () => agent(
    `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-context-growth.sh" ${contextGrowthFlag}`,
    { schema: GATHER_SCHEMA, label: 'context-growth', phase: 'Gather' }
  ).then(r => { log('context-growth: done'); return r }),

  // 2. Permission gaps — runs unconditionally with auto-detect
  () => agent(
    `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-permission-gaps.sh" ${contextGrowthFlag} 2>&1 || true`,
    { schema: GATHER_SCHEMA, label: 'permission-gaps', phase: 'Gather' }
  ).then(r => { log('permission-gaps: done'); return r }),

  // 3. Subagent audit — context growth across workflow-spawned agents
  () => agent(
    `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" --since-minutes 90 --sidechains`,
    { schema: GATHER_SCHEMA, label: 'subagent-audit', phase: 'Gather' }
  ).then(r => { log('subagent-audit: done'); return r }),

  // 4. Inventory — available skills, scripts in INDEX, recent commits, work surface, timing
  () => agent(
    `Run all of these with /opt/homebrew/bin/bash and return the combined raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-skill-audit.sh" ${sinceFlag}\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-work-surface.sh"\n` +
    (transcript
      ? `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-timing-audit.sh" ${transcriptFlag}`
      : `echo "(timing not available — transcript not supplied)"`),
    { schema: GATHER_SCHEMA, label: 'inventory', phase: 'Gather' }
  ).then(r => { log('inventory: done'); return r }),

  // 5. Language compliance — shebang violations, banned interpreters, wrong workflow extension
  () => agent(
    `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-language-compliance.sh"`,
    { schema: GATHER_SCHEMA, label: 'language-compliance', phase: 'Gather' }
  ).then(r => { log('language-compliance: done'); return r }),

  // 6. LLM-as-script detection — fully deterministic agent dispatches
  () => agent(
    `Run these with /opt/homebrew/bin/bash and return the combined raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/detect-deterministic-llm.sh"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/tests/run-tests.sh"`,
    { schema: GATHER_SCHEMA, label: 'llm-detection', phase: 'Gather' }
  ).then(r => { log('llm-detection: done'); return r }),

  // 7. Interrupt audit — per-call permissionMode + timestamp delta classification
  () => agent(
    `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh" ${contextGrowthFlag} 2>&1 || true`,
    { schema: GATHER_SCHEMA, label: 'interrupt-audit', phase: 'Gather' }
  ).then(r => { log('interrupt-audit: done'); return r }),

])

// Per-slot null checks below instead of .filter(Boolean): parallel() preserves positional
// indices, and each of the seven results is consumed by name — filtering would shift indices.
const [ctxResult, permResult, subResult, invResult, langResult, llmResult, intResult] = gathered

// Inventory is load-bearing for the analysis agent — fail fast if it returned null
if (!invResult) {
  log('AGENT_ERROR: inventory agent returned null')
  return { status: 'AGENT_ERROR', failedAgent: 'inventory' }
}

const contextGrowth      = ctxResult  ? ctxResult.output  : '(context growth unavailable)'
const permissionGaps     = permResult ? permResult.output  : '(permission gaps unavailable)'
const subagentAudit      = subResult  ? subResult.output  : '(subagent audit unavailable)'
const inventory          = invResult.output
const languageCompliance = langResult ? langResult.output  : '(language compliance scan unavailable)'
const couldBeScripted    = llmResult  ? llmResult.output   : '(LLM-as-script detection unavailable)'
const interruptAudit     = intResult  ? intResult.output   : '(interrupt audit unavailable)'

// ── Phase: Analyze ────────────────────────────────────────────────────────────

const ANALYSIS_CRITERIA =
  `You are auditing a work session to find gaps in skill and script usage. Be concrete and ` +
  `evidence-based — do not report a gap unless the evidence supports it. Mark ambiguous cases as "possible".\n\n` +

  `**Category 1 — Skill bypass gaps.** For each available skill (from INVENTORY), ask: does its ` +
  `trigger description match work in the commit log that was likely done without invoking the skill? ` +
  `Evidence: commit subjects describe an action the skill handles; that skill's /skill-name does not ` +
  `appear in SKILL INVOCATIONS. Verdict must be one of: missed-invocation, discoverability-issue, possible.\n\n` +

  `**Category 2 — Script bypass gaps.** For each script in the INDEX (from INVENTORY), ask: does ` +
  `its "when:" header match a pattern in the commit log that was done with raw commands instead? ` +
  `Also scan for recurring raw git/gh/bash patterns lacking a matching script.\n\n` +

  `**Category 3 — Slow scripts.** Scan the SLOW_SCRIPTS section of INVENTORY. Report each flagged ` +
  `script with its elapsed time, threshold, and likely cause.\n\n` +

  `**Category 4 — Interrupt exposure gaps.** From INTERRUPT AUDIT, identify calls classified ` +
  `as INTERRUPTED_APPROVED or UNLISTED_FAST with count >= 2. Classify each as ` +
  `SCRIPT_CANDIDATE (multi-line or deterministic/reusable) or ALLOWLIST_CANDIDATE ` +
  `(short, simple, safe to pre-approve). INTERRUPTED_DENIED entries are noted but classified ` +
  `as INVESTIGATE. Use PERMISSION GAPS as a complementary signal for calls that were unlisted ` +
  `regardless of interrupt status.\n\n` +

  `**Category 5 — Language compliance violations.** From LANGUAGE COMPLIANCE, report every violation ` +
  `with the gate that should have caught it (block-zsh-hazards.sh for zsh/env-bash; ` +
  `scripting-language-policy guard for Python/Perl; neither for workflow extension violations).\n\n` +

  `**Top recommendations:** exactly the top 1–2 highest-value improvements, ranked: ` +
  `language violations > permission SCRIPT_CANDIDATEs > skill gaps > script gaps > slow scripts.\n\n` +

  `**Closed this session:** list any new .claude/ scripts or skills that appear in the INVENTORY ` +
  `work surface as already-closed gaps. Do not report these as open gaps.`

phase('Analyze')

const findings = await agent(
  ANALYSIS_CRITERIA +
  `\n\n---\n\n` +
  `CONTEXT GROWTH:\n${contextGrowth}\n\n` +
  `INVENTORY (skills, scripts, commits, work surface, timing):\n${inventory}\n\n` +
  `PERMISSION GAPS:\n${permissionGaps}\n\n` +
  `INTERRUPT AUDIT:\n${interruptAudit}\n\n` +
  `LANGUAGE COMPLIANCE:\n${languageCompliance}\n\n` +
  `COULD_BE_SCRIPTED DETECTION:\n${couldBeScripted}\n\n` +
  `SUBAGENT AUDIT:\n${subagentAudit}`,
  { schema: FINDINGS_SCHEMA, label: 'analysis', phase: 'Analyze' }
)

if (!findings) {
  log('AGENT_ERROR: analysis agent returned null')
  return { status: 'AGENT_ERROR', failedAgent: 'analysis' }
}

return {
  status: 'COMPLETE',
  contextGrowth,
  permissionGaps,
  interruptAudit,
  subagentAudit,
  inventory,
  languageCompliance,
  couldBeScripted,
  findings,
}
