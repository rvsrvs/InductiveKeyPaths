// GENERATED FROM session-audit.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: meta   spec sha: 610447f
export const meta = {
  name: 'session-audit',
  description: 'Parallel session-signal gather, then synthesis into prioritized gap findings.',
  whenToUse: 'When a session is winding down and you want to surface missed skill invocations, script gaps, permission prompts signaling candidate scripts, or language-policy violations in files generated this session.',
  phases: [
    { title: 'Gather', detail: 'parallel: context growth, permission gaps, subagent audit, inventory, language compliance, LLM-as-script detection, interrupt audit' },
    { title: 'Analyze', detail: 'synthesis agent produces structured gap findings from all gathered signals' },
  ],
}

const since = (args && args.since) ?? ''

const transcript = (args && args.transcript) ?? ''

const sessionId = (args && args.sessionId) ?? ''

const mostRecent = (args && args.mostRecent) ?? false

const ANALYZE_SCHEMA = {
  properties: {
    closedThisSession: { items: { type: 'string' }, type: 'array' },
    interruptedCalls: {
      items: {
        properties: {
          classification: {
            enum: [
              'INTERRUPTED_APPROVED',
              'INTERRUPTED_DENIED',
              'UNLISTED_FAST',
              'ALLOWLISTED',
              'BYPASS',
              'UNKNOWN_TIMING',
            ],
            type: 'string',
          },
          command: { type: 'string' },
          count: { type: 'number' },
          deltaMsAvg: { type: 'number' },
          recommendedFix: { type: 'string' },
          toolName: { type: 'string' },
        },
        required: ['toolName', 'command', 'classification', 'count', 'recommendedFix'],
        type: 'object',
      },
      type: 'array',
    },
    languageViolations: {
      items: {
        properties: {
          file: { type: 'string' },
          gate: { type: 'string' },
          requiredForm: { type: 'string' },
          violationType: { type: 'string' },
        },
        required: ['file', 'violationType', 'requiredForm', 'gate'],
        type: 'object',
      },
      type: 'array',
    },
    permissionGaps: {
      items: {
        properties: {
          classification: { enum: ['SCRIPT_CANDIDATE', 'ALLOWLIST_CANDIDATE', 'ALLOWED'], type: 'string' },
          command: { type: 'string' },
          count: { type: 'number' },
          recommendedFix: { type: 'string' },
        },
        required: ['command', 'count', 'classification', 'recommendedFix'],
        type: 'object',
      },
      type: 'array',
    },
    scriptGaps: {
      items: {
        properties: { pattern: { type: 'string' }, recommendation: { type: 'string' }, script: { type: 'string' } },
        required: ['script', 'pattern', 'recommendation'],
        type: 'object',
      },
      type: 'array',
    },
    skillGaps: {
      items: {
        properties: {
          evidence: { type: 'string' },
          recommendation: { type: 'string' },
          skill: { type: 'string' },
          verdict: { enum: ['missed-invocation', 'discoverability-issue', 'possible'], type: 'string' },
        },
        required: ['skill', 'evidence', 'verdict', 'recommendation'],
        type: 'object',
      },
      type: 'array',
    },
    slowScripts: {
      items: {
        properties: {
          cause: { type: 'string' },
          elapsed: { type: 'string' },
          script: { type: 'string' },
          threshold: { type: 'string' },
        },
        required: ['script', 'elapsed', 'threshold', 'cause'],
        type: 'object',
      },
      type: 'array',
    },
    topRecommendations: { items: { type: 'string' }, maxItems: 2, type: 'array' },
  },
  required: [
    'skillGaps',
    'scriptGaps',
    'slowScripts',
    'permissionGaps',
    'languageViolations',
    'interruptedCalls',
    'topRecommendations',
    'closedThisSession',
  ],
  type: 'object',
}

phase('Gather')

let [context_growth, permission_gaps, subagent_audit, skill_audit, work_surface, timing, language_compliance, llm_detection, interrupt_audit] = await parallel([
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-context-growth.sh ${transcript !== '' ? '--transcript "' + transcript + '"' : sessionId !== '' ? '--session-id "' + sessionId + '"' : mostRecent ? '--most-recent' : ''}'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'context-growth', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-permission-gaps.sh ${transcript !== '' ? '--transcript "' + transcript + '"' : sessionId !== '' ? '--session-id "' + sessionId + '"' : mostRecent ? '--most-recent' : ''}'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'permission-gaps', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-subagent-audit.sh --since-minutes 90 --sidechains'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'subagent-audit', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-skill-audit.sh ${since !== '' ? '--since "' + since + '"' : ''}'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'inventory:skills', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-work-surface.sh'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'inventory:work-surface', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-timing-audit.sh ${transcript !== '' ? '--transcript "' + transcript + '"' : ''}'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'inventory:timing', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-language-compliance.sh'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'language-compliance', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec detect-deterministic-llm.sh'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'llm-detection', phase: 'Gather' }
  ),
  () => agent(
    `Run exactly this command:

  /opt/homebrew/bin/bash -c 'harness exec session-interrupt-audit.sh ${transcript !== '' ? '--transcript "' + transcript + '"' : sessionId !== '' ? '--session-id "' + sessionId + '"' : mostRecent ? '--most-recent' : ''}'

  Return its output unchanged. Do not decide anything yourself and do not reinterpret it.`,
    { label: 'interrupt-audit', phase: 'Gather' }
  ),
])
const gather = [context_growth, permission_gaps, subagent_audit, skill_audit, work_surface, timing, language_compliance, llm_detection, interrupt_audit]
if (!context_growth) context_growth = '(context growth unavailable)'
if (!permission_gaps) permission_gaps = '(permission gaps unavailable)'
if (!subagent_audit) subagent_audit = '(subagent audit unavailable)'
if (!skill_audit) skill_audit = '(skill inventory unavailable)'
if (!work_surface) work_surface = '(work surface unavailable)'
if (!timing) timing = '(timing audit unavailable)'
if (!language_compliance) language_compliance = '(language compliance scan unavailable)'
if (!llm_detection) llm_detection = '(LLM-as-script detection unavailable)'
if (!interrupt_audit) interrupt_audit = '(interrupt audit unavailable)'

phase('Analyze')

const analyze = await agent(
  `You are auditing a work session to find gaps in skill and script usage. Be concrete and
evidence-based — do not report a gap unless the evidence supports it. Mark ambiguous cases
as "possible".

**Category 1 — Skill bypass gaps.** For each available skill (from INVENTORY), ask: does its
trigger description match work in the commit log that was likely done without invoking the
skill? Evidence: commit subjects describe an action the skill handles; that skill's
/skill-name does not appear in SKILL INVOCATIONS. Verdict must be one of:
missed-invocation, discoverability-issue, possible.

**Category 2 — Script bypass gaps.** For each script in the INDEX (from INVENTORY), ask:
does its "when:" header match a pattern in the commit log that was done with raw commands
instead? Also scan for recurring raw git/gh/bash patterns lacking a matching script.

**Category 3 — Slow scripts.** Scan the SLOW_SCRIPTS section of TIMING. Report each flagged
script with its elapsed time, threshold, and likely cause.

**Category 4 — Interrupt exposure gaps.** From INTERRUPT AUDIT, identify calls classified
as INTERRUPTED_APPROVED or UNLISTED_FAST with count >= 2. Classify each as
SCRIPT_CANDIDATE (multi-line or deterministic/reusable) or ALLOWLIST_CANDIDATE
(short, simple, safe to pre-approve). INTERRUPTED_DENIED entries are noted but classified
as INVESTIGATE. Use PERMISSION GAPS as a complementary signal for calls that were unlisted
regardless of interrupt status.

**Category 5 — Language compliance violations.** From LANGUAGE COMPLIANCE, report every
violation with the gate that should have caught it (block-zsh-hazards.sh for zsh/env-bash;
the scripting-language-policy guard for Python/Perl; neither for workflow extension
violations).

**Top recommendations:** exactly the top 1–2 highest-value improvements, ranked:
language violations > permission SCRIPT_CANDIDATEs > skill gaps > script gaps > slow scripts.

**Closed this session:** list any new scripts or skills that appear in the work surface as
already-closed gaps. Do not report these as open gaps.

---

CONTEXT GROWTH:
${context_growth}

INVENTORY — SKILLS AND SCRIPTS:
${skill_audit}

INVENTORY — WORK SURFACE:
${work_surface}

TIMING:
${timing}

PERMISSION GAPS:
${permission_gaps}

INTERRUPT AUDIT:
${interrupt_audit}

LANGUAGE COMPLIANCE:
${language_compliance}

COULD_BE_SCRIPTED DETECTION:
${llm_detection}

SUBAGENT AUDIT:
${subagent_audit}`,
  { label: 'analysis', phase: 'Analyze', schema: ANALYZE_SCHEMA }
)
if (!analyze) return { failedAgent: 'analysis', status: 'AGENT_ERROR' }

return {
  contextGrowth: context_growth,
  couldBeScripted: llm_detection,
  findings: analyze,
  interruptAudit: interrupt_audit,
  languageCompliance: language_compliance,
  permissionGaps: permission_gaps,
  skillAudit: skill_audit,
  status: 'COMPLETE',
  subagentAudit: subagent_audit,
  timing: timing,
  workSurface: work_surface,
}
