# Post-review dispatch (plan-review)

Drive the plan to `Ready to implement`, then register it. Called from SKILL.md after the
verdict is reported (see `post-review-report.md`).

## Drive to Ready

A plan is never committed with a known actionable gap. **`Ready to implement`** means no
`Must fix` *and* no `Should fix` remain.

| Outcome | Action |
|---|---|
| `Needs revision`, or any `Must fix` present | Stop — needs plan-level judgment. Report findings; do not commit. |
| Only `Should fix` (no `Must fix`) | Apply every `Should fix`, reaching the ready bar, then commit. |
| `Ready to implement` (clean or after applying all `Should fix`) | Commit. |

**Exception:** A `Should fix` requiring a decision the plan text alone cannot resolve — surface
it, leave the rest applied, skip the commit; do not guess.

## APPROVE routing

Single decision point — evaluate once, act on it throughout:

| `APPROVE` | Action |
|---|---|
| `true` (`--approve` flag set) | Skip the consent gate; dispatch `plan-review-complete.js` with `apply: true`; then run `post-review-sync.md`. |
| `false` | Ask the consent gate (see below); dispatch based on the answer. |

## Consent gate (APPROVE=false only)

Ask the user only when verdict has Should-fix items and **no** Must-fix:

- **Question:** "Apply all Should-fix items to the plan file automatically?"
- **Header:** `"Auto-fix"`
- **Options:**
  - `"Yes — apply Should-fix items"` — description: "Claude applies every Should-fix finding, syncs to git-bug, and commits"
  - `"No — show findings only"` — description: "Report findings only; you decide what to fix manually"

## Dispatch: Claude vs Grok

Argument shape for both hosts (`actionableItems` = Must-fix + Should-fix findings to apply,
empty when the caller already applied every fix by hand before this step):

| Answer / APPROVE | Args |
|---|---|
| Yes (or APPROVE=true) | `{planFile: PLAN_ABS, plan: PLAN, findings: actionableItems, designConcerns, apply: true}` |
| No (or no Should-fix) | `{planFile: PLAN_ABS, plan: PLAN, findings: [], designConcerns, apply: false}` |

`plan-review-complete.js` files design bugs (see `design-concern-bug-filing.md`) and —
when `apply:true` — applies findings, syncs to git-bug (see `post-review-sync.md`), and
commits.

**Never invoke `plan-review-complete` via the background `Workflow` tool on the Claude
host.** A backgrounded workflow cannot surface a permission prompt — an agent inside it that
needs approval for a tool call (an `Edit` on the plan file, a `git bug` write, a `git commit`)
then stalls silently with no way to recover short of killing the run and losing every phase
that already ran. This is not hypothetical: it has happened in practice — a denied `Edit`
killed the run one turn after the `File` phase logged a single `started` journal entry and
nothing else, leaving the working tree untouched and the caller with no findings-applied
report. Foreground dispatch keeps every prompt visible and answerable, mirroring the "Invoke
the review" dispatch rule in `SKILL.md`.

### Claude host — foreground dispatch (default, HARD)

Read `.claude/workflows/plan-review-complete.js` in full before every dispatch — it is the
single source of truth for `APPLY_SCHEMA` and the exact prompt text for both phases. Do not
paraphrase or improvise around its prompts; substitute only `plan`, `planFile`, `findings`,
`designConcerns`, `apply`. Execute its logic directly using the `Agent` tool:

1. **File** — if `designConcerns` is non-empty, dispatch one foreground `Agent` call per
   concern, all in a single message (true parallel fan-out), using the exact prompt from the
   JS's Phase 1 (the `git bug bug new --non-interactive` + `label new kind:bug` sequence,
   title `"design concern (<plan>): <item, 60 chars>"`). If `designConcerns` is empty, skip
   this phase and log that there is nothing to file.
2. **Apply** — if `apply` is `false`, stop here: design bugs are filed, nothing is applied or
   committed; return `{status: 'COMPLETE', applied: [], skipped: [], committed: false}`. If
   `apply` is `true`, dispatch ONE foreground `Agent` call mirroring the JS's Phase 2
   `apply-sync-commit` prompt verbatim — the edit step (when `findings` is non-empty) or the
   "already applied by the caller" note (when `findings` is empty), followed by the git-bug
   detect/reimport-or-import + additive INDEX.md row + `/git-commit` sequence exactly as
   written in the JS. The agent's final message must be ONLY a JSON object matching
   `APPLY_SCHEMA` (`{applied: string[], skipped: string[], committed: boolean}`).

Narrate phase transitions as you go ("filing N design concern(s)…", "applying M finding(s),
syncing to git-bug, committing…") so progress is visible throughout, not only at the end. The
result you produce must have the same shape the workflow would have returned —
`{status: 'COMPLETE'|'APPLY_ERROR', applied, skipped, committed}` — so the rest of this skill
proceeds identically regardless of dispatch mode.

### Grok host — not yet implemented

`.grok/workflows/plan-review-complete.rhai` is a stub that throws immediately (Grok Build
does not yet support the workflow fan-out this step needs — see the file's header comment).
On a Grok host, fall back to Claude Code for this step rather than emulating it with ad-hoc
subagents.

## Commit via /git-commit

Unblocks `plan-implement`, which treats the committed plan as ground truth:

| Field | Value |
|---|---|
| Files | `plans/<PLAN_FILE>` plus `plans/INDEX.md` if a new INDEX row was added (see `post-review-sync.md`) |
| Title | `Plan <PLAN> — register reviewed plan (plan-review passed)` |
| Body | One line noting the verdict and the `Should fix` items applied (or "no actionable findings" if already clean) |
