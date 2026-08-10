# Session Audit — Interrupt Detection

> **Release:** patch
> **Landed:** 0.4.18
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Adds interrupt-aware permission gap detection to `session-audit`. The existing
`session-permission-gaps.sh` requires an explicit `--transcript` path and is silently skipped
in most runs. This plan introduces a new `session-interrupt-audit.sh` that pairs each
`tool_use` with its `tool_result` by `tool_use_id`, computes the timestamp delta, and
classifies calls as `ALLOWLISTED` / `BYPASS` / `INTERRUPTED_APPROVED` / `UNLISTED_FAST` /
`INTERRUPTED_DENIED`. Auto-detect flags (`--most-recent`, `--session-id`) replace the
mandatory `--transcript` requirement. A companion `session-allowlist-update.sh` provides an
idempotent, jq-based append path so the audit handoff becomes a single command rather than
manual JSON editing.

The net effect: `/session-audit` surfaces not just what was called, but what actually
interrupted long-running automated flows — enabling faster iteration toward a session that
requires no human approval interruptions.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Permission gap detection | `session-permission-gaps.sh` — static allowlist diff; requires explicit `--transcript` | Same script upgraded with `--most-recent`/`--session-id` auto-detect; no explicit path needed |
| Interrupt signal | None — no distinction between allowlisted, bypass, and human-interrupted calls | New `session-interrupt-audit.sh`: per-call `permissionMode` + timestamp delta → six-class classification |
| Allowlist update | Manual copy-paste from audit output into `settings.json` | New `session-allowlist-update.sh`: idempotent `jq` append; prints additions |
| `session-audit.js` | 6 gather agents; permission-gaps conditional on `transcript` arg | 7 gather agents; permission-gaps unconditional; `interruptedCalls` field in findings schema |
| `SKILL.md` handoff table | `SCRIPT_CANDIDATE` / `ALLOWLIST_CANDIDATE` rows | Adds `INTERRUPTED_APPROVED` / `INTERRUPTED_DENIED` / `UNLISTED_FAST` rows with `session-allowlist-update.sh` as the action |
| Shared session-lib.sh extraction | `session-context-growth.sh` inlines resolution helpers | Deferred — resolution helpers inlined in new scripts only; stable `session-context-growth.sh` untouched |

### Unchanged behaviors

- `session-permission-gaps.sh --transcript <path>` continues to work unchanged; callers
  passing explicit paths are unaffected.
- `session-context-growth.sh` is not modified; the transcript resolution helpers it contains
  are inlined into new scripts rather than refactored out.
- All existing `session-audit.js` gather agents (context-growth, subagent-audit, inventory,
  language-compliance, llm-detection) and their output contracts are unchanged.
- `FINDINGS_SCHEMA` existing fields (`skillGaps`, `scriptGaps`, `slowScripts`,
  `permissionGaps`, `languageViolations`, `topRecommendations`, `closedThisSession`) are
  unchanged; `interruptedCalls` is additive only.
- The `session-audit` SKILL.md `--transcript` / `--since` / `--session-id` / `--most-recent`
  flags are unchanged; new scripts accept the same flags.

## Non-Goals

- No `session-lib.sh` shared library extraction from `session-context-growth.sh`. That is a
  refactor of a stable, working script and is deferred.
- No silent auto-mutation of `settings.json` without agent confirmation.
  `session-allowlist-update.sh` is invoked explicitly after human review.
- `INTERRUPTED_DENIED` is best-effort only. The JSONL may not record denied calls; this
  classification is derived from unmatched `tool_use_id` and explicitly labeled `(best-effort)`.
- No changes to `Package.swift` dependencies, Swift library sources, or Swift tests.
- No cross-session aggregation or persistent interrupt-frequency store.

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Timestamp delta threshold (4000ms) misclassifies fast human approvals | Medium | `--threshold-ms` flag makes threshold configurable; worst case = fast human approval classified as `UNLISTED_FAST`, same action path |
| Xcode extension transcripts lack timestamps on some entries | Medium | Graceful fallback to permissionMode-only classification when timestamps absent; `UNKNOWN_TIMING` classification emitted with note |
| `INTERRUPTED_DENIED` false positives from truncated messages | Low | Output always labeled `(best-effort)`; synthesis agent treats it as weak signal only |
| `session-allowlist-update.sh` writes malformed JSON on exotic patterns | Low | Use `jq` with `--arg` for safe injection; validate with `jq .` before writing; bail on validation failure |

## Global Constraints

- Bash 5 only — all scripts use `#!/opt/homebrew/bin/bash`; invoked with
  `/opt/homebrew/bin/bash script.sh`. Never zsh, stock `/bin/bash` 3.2, or bare `bash`.
- No Python, no Perl; no `declare -A` / `declare -a`; no `mapfile`/`readarray` in raw
  Bash-tool calls.
- `shellcheck` must report zero violations on all modified scripts.
- `shfmt` diff must be clean before each phase commit.
- `/script-review` skill must pass before each implementation phase is marked complete.
- All new scripts in `.claude/scripts/` and `.claude/skills/session-audit/scripts/` must have
  an `approved: yes` header field.
- No changes to `Package.swift` dependencies.

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | permissionMode + timestamp delta as classification signal | JSONL records `permissionMode` on `user` turns; no explicit "interrupted" marker | permissionMode-only (misses unlisted-but-fast calls); timing-only (misses bypass detection); both combined | `permissionMode` for bypass/allowlist detection; timestamp delta >4000ms as interrupt signal for `null` mode entries |
| D2 | Inline resolution helpers (no shared lib) | `session-context-growth.sh` already inlines them; extracting a shared lib touches a stable working script | Shared `session-lib.sh` (refactor risk); inline (duplication but no risk); workflow-pipe (JS-only, no script benefit) | Inline the `_find_project_dir` / `_resolve_session_id` / `_resolve_most_recent` helpers into new scripts only |
| D3 | jq-only for session-allowlist-update.sh | `settings.json` is valid JSON; jq is already required by other scripts | Python json module (banned); node (not always present); manual sed (fragile); jq (already present, safe `--arg` injection) | `jq` with `--arg` for pattern injection; validate output with `jq .` before writing; idempotent via `unique` filter |

## Architectural Notes

Claude Code records `permissionMode` on `user` turns (tool_result entries). Observed values:

- `dontAsk` — the call matched an allowlist entry and ran without prompting the user
- `bypassPermissions` — the session was in bypass mode (shift+tab or `--dangerously-skip-permissions`)
- `null` — either the call required a human approval prompt, or no mode was recorded

For `null` entries, the timestamp delta between the `assistant` turn (tool_use) and the
corresponding `user` turn (tool_result) is used as a proxy for human intervention. A delta
> 4000ms indicates a human was likely involved. This threshold is empirical and configurable
via `--threshold-ms`.

```bash
if   [[ -z "$tool_result_found"                    ]]; then echo "INTERRUPTED_DENIED (best-effort)"
elif [[ "$permission_mode" == "dontAsk"            ]]; then echo "ALLOWLISTED"
elif [[ "$permission_mode" == "bypassPermissions"  ]]; then echo "BYPASS"
elif [[ "$delta_ms" -gt "$THRESHOLD_MS"            ]]; then echo "INTERRUPTED_APPROVED"
elif [[ "$delta_ms" -gt 0                          ]]; then echo "UNLISTED_FAST"
else                                                        echo "UNKNOWN_TIMING"
fi
```

The `_find_project_dir`, `_resolve_session_id`, and `_resolve_most_recent` helper functions
in `session-context-growth.sh` work correctly and are battle-tested. Extracting them into a
`session-lib.sh` would require modifying that stable script to `source` the library instead,
introducing regression risk with no functional gain for this plan. New scripts inline these
helpers verbatim. A future plan can extract the shared library when the duplication becomes
larger.

`settings.json` is a well-formed JSON file. The safest append operation uses `jq` with
`--arg` to inject the new pattern as a string (preventing injection), adds it to the array,
and deduplicates with `| unique`. The output is written to a temp file and validated with
`jq .` before replacing the original. If `jq` exits non-zero, the original is untouched.

```bash
jq --arg p "$pattern" \
  '.permissions.allow |= (. + [$p] | unique)' \
  "$SETTINGS" > "$TMP" && jq . "$TMP" >/dev/null && mv "$TMP" "$SETTINGS"
```

---

The interrupt detection design treats the JSONL transcript as an append-only event log of
tool proposals (assistant turns) and tool outcomes (user turns). By pairing proposals with
outcomes via `tool_use_id`, the script builds a per-call record that is otherwise invisible
to the static allowlist-diff approach. The `permissionMode` field is the canonical signal for
bypass and allowlist hits; timestamp delta is the secondary proxy for human involvement.

Neither signal is authoritative in isolation. The six-class output is deliberately labeled
with confidence: `INTERRUPTED_DENIED` carries `(best-effort)`, and sessions lacking
timestamps emit `UNKNOWN_TIMING`. The synthesis agent is instructed to treat weak signals
accordingly.

The allowlist update path is intentionally manual-triggered: the gather + synthesis workflow
surfaces ALLOWLIST_CANDIDATEs; the agent reviews them; the agent invokes
`session-allowlist-update.sh` explicitly. Fully automated allowlist mutation would bypass the
"minimum code for the task" principle and could add overly broad patterns.

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Classify calls as INTERRUPTED_APPROVED vs ALLOWLISTED | 1 | `session-interrupt-audit.sh` pairing + classification | Phase 1 smoke test against fixture transcript |
| Auto-detect transcript without `--transcript` flag | 1, 2 | Inline `_find_project_dir` / `--most-recent` helpers | Phase 2 smoke without `--transcript` |
| Idempotent allowlist update | 3 | `session-allowlist-update.sh` jq unique filter | Phase 3 double-run test |
| `session-audit.js` runs interrupt audit unconditionally | 4 | 7th gather agent; remove conditional gate | Phase 4 workflow smoke |
| `interruptedCalls` appears in findings output | 4 | Schema field + synthesis prompt | Phase 4 workflow smoke |
| SKILL.md handoff table covers new classifications | 5 | Handoff table rows for INTERRUPTED_APPROVED/DENIED/UNLISTED_FAST | Phase 5 review |
| All scripts pass shellcheck + shfmt | 1–3 | Per-phase gate | Each phase checklist |
| INDEX.md updated for new scripts | 5 | `build-executable-index.sh` + manual verification | Phase 5 checklist |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

No leftover work; tree was already clean.

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Create a new script that pairs `tool_use` with `tool_result` by `tool_use_id`, computes
timestamp delta, and classifies each call into one of six categories, with auto-detect
transcript resolution.

- **Consumes:** JSONL transcript (auto-detected or explicit); `settings.json` allowlist
- **Produces:** `.claude/skills/session-audit/scripts/session-interrupt-audit.sh`; structured stdout with `=== INTERRUPT AUDIT ===` section

Phase 0 checklist all `[x]`.

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh" \
  --most-recent 2>/dev/null | grep -q "=== INTERRUPT AUDIT ===" && echo "PASS" || { echo "FAIL"; exit 1; }
```

1. Create `.claude/skills/session-audit/scripts/session-interrupt-audit.sh`.

   Header block:

   ```bash
   #!/opt/homebrew/bin/bash
   # when: session-audit Gather — pair tool_use/tool_result by tool_use_id, compute
   #   timestamp delta, classify each call as ALLOWLISTED/BYPASS/INTERRUPTED_APPROVED/
   #   UNLISTED_FAST/INTERRUPTED_DENIED. Auto-detects session transcript via --most-recent
   #   or --session-id when --transcript is not supplied.
   # usage: session-interrupt-audit.sh [--transcript <path>] [--most-recent]
   #   [--session-id <uuid>] [--threshold-ms <n>]
   # approved: yes
   ```

2. Inline `_find_project_dir`, `_resolve_session_id`, `_resolve_most_recent`, and
   `_newest_jsonl` from `session-context-growth.sh` (copy verbatim; these are stable helpers).
   Set `CLI_BASE="$HOME/.claude/projects"` and `XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"`.

3. Implement transcript resolution: accept `--transcript`, `--most-recent`, `--session-id`,
   `--threshold-ms` flags. When `--transcript` not supplied, call `_find_project_dir` and
   then auto-detect the most recent session file. Exit 1 with a clear message if no transcript
   is found.

4. Implement the pairing logic in `jq` using variable capture to access entry-level fields
   while iterating over message content items (use `jq -s` to read the full file at once):
   - Extract all `tool_use` entries from `assistant` turns:

     ```jq
     . as $entry | .message.content[]? | select(.type == "tool_use") |
     {id: .id, name: .name, cmd: (.input.command // "" | split("\n")[0]), ts: $entry.timestamp}
     ```

   - Extract all `tool_result` entries from `user` turns:

     ```jq
     . as $entry | .message.content[]? | select(.type == "tool_result") |
     {id: .tool_use_id, permissionMode: $entry.permissionMode, ts: $entry.timestamp}
     ```

   - Build a lookup map from `tool_use_id` to `{permissionMode, ts}` for O(1) pairing.
     Any `tool_use_id` absent from the lookup map is an unmatched call (`INTERRUPTED_DENIED`).

5. Classify each paired call:

   ```bash
   # Classification (after pairing):
   # permissionMode == "dontAsk"           → ALLOWLISTED
   # permissionMode == "bypassPermissions" → BYPASS
   # delta_ms > THRESHOLD_MS              → INTERRUPTED_APPROVED
   # delta_ms > 0                         → UNLISTED_FAST
   # no matching tool_result              → INTERRUPTED_DENIED (best-effort)
   # no timestamps available              → UNKNOWN_TIMING
   ```

6. Emit structured output:

   ```text
   === INTERRUPT AUDIT ===
   threshold_ms: 4000
   transcript: <path>
   --- Interrupted (approved, delta > threshold) ---
   <count>  <tool_name>  <command_first_line>  delta_avg=<ms>ms
   --- Unlisted fast (null permissionMode, delta <= threshold) ---
   ...
   --- Interrupted (denied, best-effort) ---
   ...
   --- Allowlisted ---
   ...
   --- Bypass mode ---
   ...
   === END INTERRUPT AUDIT ===
   ```

7. Smoke test against any available session transcript:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh" --most-recent
   ```

   Confirm output structure; confirm no errors on a transcript with no timestamps (graceful
   fallback).

- [x] Script created with `approved: yes` header
- [x] Transcript resolution: `--transcript`, `--most-recent`, `--session-id` all work
- [x] `--threshold-ms` flag configures classification threshold (default 4000)
- [x] All six classification categories emitted correctly
- [x] `INTERRUPTED_DENIED` output labeled `(best-effort)`
- [x] Graceful fallback when timestamps absent (`UNKNOWN_TIMING`)
- [x] Smoke test passes on a real transcript (`--most-recent`)
- [x] Verified by `test-session-interrupt-audit.bats` (all 6 classification assertions pass)
- [x] `shellcheck "$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh"` reports zero violations
- [x] `shfmt -d "$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh"` is clean
- [x] `/script-review` passes

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Add `--most-recent` and `--session-id` flags to `session-permission-gaps.sh` so it can
resolve the transcript automatically, matching the behaviour of `session-interrupt-audit.sh`.

- **Consumes:** `session-permission-gaps.sh` (existing)
- **Produces:** upgraded `session-permission-gaps.sh` with auto-detect flags

Phase 1 checklist all `[x]`.

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-permission-gaps.sh" \
  --most-recent 2>/dev/null | grep -q "=== PERMISSION GAPS ===" && echo "PASS" || { echo "FAIL"; exit 1; }
```

1. Read the existing `session-permission-gaps.sh` in full.

2. Inline the same four resolution helpers from Phase 1 (`_find_project_dir`,
   `_resolve_session_id`, `_resolve_most_recent`, `_newest_jsonl`), setting the same
   `CLI_BASE` / `XCODE_BASE` constants.

3. Add `--most-recent`, `--session-id <uuid>` to the argument parser alongside the existing
   `--transcript`. Make the flags mutually exclusive; auto-detect when none is supplied
   (call `_find_project_dir` then `_newest_jsonl`).

4. Update the validation gate: replace the hard-error-on-empty `--transcript` check with a
   check that at least one transcript resolution path was successful.

5. Smoke test:
   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-permission-gaps.sh" --most-recent
   ```
   Confirm output structure is identical to before (only transcript resolution changed).
   Also confirm existing `--transcript <path>` call still works.

- [x] `--most-recent` and `--session-id` flags added
- [x] Auto-detect when no transcript flag supplied
- [x] `--transcript <path>` callers unaffected (regression test)
- [x] Smoke test passes with `--most-recent`
- [x] `shellcheck` zero violations
- [x] `shfmt -d` clean
- [x] `/script-review` passes

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Create a new script that idempotently appends one or more patterns to
`settings.json` `.permissions.allow[]`, with safe `jq` injection and validation.

- **Consumes:** pattern strings (args or stdin); `.claude/settings.json`
- **Produces:** `.claude/scripts/session-allowlist-update.sh`; updated `settings.json` (when invoked)

Phase 2 checklist all `[x]`.

1. Create `.claude/scripts/session-allowlist-update.sh`.

   Header block:

   ```bash
   #!/opt/homebrew/bin/bash
   # when: session-audit handoff — append one or more allowlist patterns to
   #   settings.json .permissions.allow[]. Skips patterns already present.
   #   Accepts patterns as positional arguments or one-per-line on stdin.
   # usage: session-allowlist-update.sh [<pattern> ...] [--settings <path>]
   # approved: yes
   ```

2. Argument handling: accept `--settings <path>` to override the default
   `$(git rev-parse --show-toplevel)/.claude/settings.json`. Remaining args are patterns.
   If no args and stdin is a pipe, read patterns one-per-line.

3. For each pattern, run:

   ```bash
   jq --arg p "$pattern" \
     '.permissions.allow |= (. + [$p] | unique)' \
     "$SETTINGS" > "$TMP"
   jq . "$TMP" >/dev/null || { echo "ERROR: jq produced invalid JSON for pattern: $pattern" >&2; rm -f "$TMP"; exit 1; }
   mv "$TMP" "$SETTINGS"
   ```

4. Print a summary:

   ```text
   Added:   Bash(git status)
   Skipped: Bash(git log *)  (already present)
   ```

5. Double-run idempotency test:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   SETTINGS="$REPO/.claude/settings.json"
   cp "$SETTINGS" "$SETTINGS.bak"
   /opt/homebrew/bin/bash "$REPO/.claude/scripts/session-allowlist-update.sh" "Bash(test-pattern-xyz *)"
   /opt/homebrew/bin/bash "$REPO/.claude/scripts/session-allowlist-update.sh" "Bash(test-pattern-xyz *)"
   # Second run must print "Skipped" and settings.json diff must be clean
   jq '.permissions.allow | map(select(. == "Bash(test-pattern-xyz *)")) | length' "$SETTINGS"
   # → 1 (not 2)
   # Restore
   mv "$SETTINGS.bak" "$SETTINGS"
   ```

- [x] Script created with `approved: yes` header
- [x] `--settings <path>` override works
- [x] Accepts patterns as positional args and via stdin
- [x] Already-present patterns are skipped (idempotent)
- [x] JSON validated before overwrite; failure leaves original intact
- [x] Double-run idempotency test passes
- [x] Verified by `test-session-allowlist-update.bats` (idempotency and JSON-validity assertions pass)
- [x] `shellcheck` zero violations
- [x] `shfmt -d` clean
- [x] `/script-review` passes

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Add the 7th gather agent (`session-interrupt-audit.sh`), add `interruptedCalls` to
`FINDINGS_SCHEMA`, remove the permission-gaps conditional gate, and update the synthesis
prompt to reason about the new classification output.

- **Consumes:** `session-audit.js` (existing); `session-interrupt-audit.sh` (Phase 1); upgraded `session-permission-gaps.sh` (Phase 2)
- **Produces:** updated `session-audit.js`

Phase 3 checklist all `[x]`.

1. Read `session-audit.js` in full.

2. Add `interruptedCalls` to `FINDINGS_SCHEMA` after `permissionGaps`:
   ```js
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
   ```
   Add `'interruptedCalls'` to the `required` array.

3. Add the 7th parallel gather agent after the `llm-detection` agent:
   ```js
   // 7. Interrupt audit — per-call permissionMode + timestamp delta classification
   () => agent(
     `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
     `REPO="$(git rev-parse --show-toplevel)"\n` +
     `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh" ${contextGrowthFlag} 2>&1 || true`,
     { schema: GATHER_SCHEMA, label: 'interrupt-audit', phase: 'Gather' }
   ).then(r => { log('interrupt-audit: done'); return r }),
   ```
   Update destructuring to `const [ctxResult, permResult, subResult, invResult, langResult, llmResult, intResult] = gathered`.

4. Remove the permission-gaps conditional gate: change the `transcript ? agent(...) : Promise.resolve(skipped)` pattern so permission-gaps runs unconditionally using `contextGrowthFlag` (same as context-growth):
   ```js
   // 2. Permission gaps — runs unconditionally with auto-detect
   () => agent(
     `Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\n` +
     `REPO="$(git rev-parse --show-toplevel)"\n` +
     `/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-permission-gaps.sh" ${contextGrowthFlag} 2>&1 || true`,
     { schema: GATHER_SCHEMA, label: 'permission-gaps', phase: 'Gather' }
   ).then(r => { log('permission-gaps: done'); return r }),
   ```

5. Add `interruptAudit` variable from `intResult`, pass to synthesis prompt as a new `INTERRUPT AUDIT:` section.

6. Update synthesis prompt **Category 4** to read:
   > **Category 4 — Interrupt exposure gaps.** From INTERRUPT AUDIT, identify calls classified
   > as `INTERRUPTED_APPROVED` or `UNLISTED_FAST` with count ≥ 2. Classify each as
   > `SCRIPT_CANDIDATE` (multi-line or deterministic/reusable) or `ALLOWLIST_CANDIDATE`
   > (short, simple, safe to pre-approve). `INTERRUPTED_DENIED` entries are noted but classified
   > as `INVESTIGATE`. Use PERMISSION GAPS as a complementary signal for calls that were unlisted
   > regardless of interrupt status.

7. Add `interruptedCalls` to the `COMPLETE` branch display in `SKILL.md` (this is handled
   in Phase 5, but the JS must return the field for it to display).

8. Run a workflow smoke using `--most-recent` (or verify workflow syntax with `node --check`):
   ```bash
   REPO=$(git rev-parse --show-toplevel)
   node --check "$REPO/.claude/workflows/session-audit.js"
   ```

- [x] `interruptedCalls` added to `FINDINGS_SCHEMA` with all 6 fields + `required` updated
- [x] 7th gather agent added; `gathered` destructuring updated to 7 items
- [x] Permission-gaps conditional gate removed; runs unconditionally with `contextGrowthFlag`
- [x] `interruptAudit` variable added; passed to synthesis prompt
- [x] Synthesis prompt Category 4 updated to include interrupt audit reasoning
- [x] `node --check "$REPO/.claude/workflows/session-audit.js"` exits 0
- [x] `/script-review` passes (JS workflow linting)

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Update session-audit SKILL.md handoff table, add tests for new scripts, update INDEX.md,
and record the CHANGELOG entry.

- **Consumes:** all Phase 1–4 deliverables
- **Produces:** updated SKILL.md; new/updated tests; updated INDEX.md; CHANGELOG entry

Phase 4 checklist all `[x]`.

> Judge: exempt — documentation and verification phase.

1. Update `.claude/skills/session-audit/SKILL.md`:

   a. In "On Workflow Completion" step 3 (`permissionGaps` table): add a step 3.5 for
      `interruptedCalls` table — "omit if empty".

   b. Update the handoff table to add:

      | Finding type | Handoff |
      |---|---|
      | `INTERRUPTED_APPROVED` ≥ 2 occurrences | Run `session-allowlist-update.sh "<pattern>"` for `ALLOWLIST_CANDIDATE`; `/script-extract` for `SCRIPT_CANDIDATE` |
      | `INTERRUPTED_DENIED` | Investigate what was denied; consider `/script-extract` if pattern is safe to automate |
      | `UNLISTED_FAST` ≥ 5 occurrences | `ALLOWLIST_CANDIDATE` → run `session-allowlist-update.sh "<pattern>"` |

   c. Add script reference footers for the two new scripts:

      ```text
      `scripts/session-interrupt-audit.sh` — interrupt-aware per-call classification
      `scripts/session-allowlist-update.sh` (in `.claude/scripts/`) — allowlist pattern append
      ```

2. Add tests to `.claude/skills/session-audit/tests/`:

   a. `test-session-interrupt-audit.bats` — fixture-based test using a minimal synthetic JSONL
      transcript with known `permissionMode` values and timestamps. Verifies:
      - A `dontAsk` call → `ALLOWLISTED` in output
      - A `bypassPermissions` call → `BYPASS` in output
      - A pair with delta > 4000ms → `INTERRUPTED_APPROVED` in output
      - A pair with delta ≤ 4000ms, null permissionMode → `UNLISTED_FAST` in output
      - An unmatched `tool_use_id` → `INTERRUPTED_DENIED (best-effort)` in output
      - `--threshold-ms 1000` reclassifies the 2000ms pair as `INTERRUPTED_APPROVED`

   b. `test-session-allowlist-update.bats` — idempotency and JSON validity test:
      - Add a new pattern → appears once in `.permissions.allow`
      - Add the same pattern again → still appears once (skipped)
      - JSON remains valid after each operation
      - Original file is restored after the test

   c. Register both new test files in `.claude/skills/session-audit/tests/run-tests.sh` by
      adding them to the test runner's file list.

3. Run tests:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/tests/run-tests.sh"
   ```

4. Update INDEX.md: run `build-executable-index.sh`, then verify the indexed script appears
   and confirm the skill-local script exists at its path:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/scripts/build-executable-index.sh"
   # session-allowlist-update.sh lives in .claude/scripts/ and is indexed:
   grep "session-allowlist-update" "$REPO/.claude/scripts/INDEX.md"
   # session-interrupt-audit.sh is skill-local (excluded from INDEX by D2); confirm it exists:
   [[ -f "$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh" ]] && echo "PASS" || echo "FAIL"
   ```

5. Add CHANGELOG entries for all phases of this plan under the next unreleased version block.

6. Run `/context-review`; resolve all Must-fix items.

- [x] SKILL.md `interruptedCalls` display step added
- [x] SKILL.md handoff table updated with INTERRUPTED_APPROVED / DENIED / UNLISTED_FAST rows
- [x] SKILL.md script reference footers added for both new scripts
- [x] `test-session-interrupt-audit.bats` created; all 6 assertions pass
- [x] `test-session-allowlist-update.bats` created; idempotency and JSON-validity tests pass
- [x] Both test files registered in `run-tests.sh`
- [x] `run-tests.sh` passes (all tests)
- [x] INDEX.md updated; `session-allowlist-update.sh` appears in INDEX.md
- [x] `session-interrupt-audit.sh` exists at skill-local path (excluded from INDEX by D2)
- [x] CHANGELOG entries added for all phases
- [x] CHANGELOG Evolution-series overall-progress table row added
- [x] `/context-review` run; all Must-fix items resolved
- [x] `shellcheck` zero violations on test scripts
- [x] `shfmt -d` clean on test scripts
- [x] `/script-review` passes
- N/A (tooling/meta plan — bash/JS only): public Swift doc comments, CLAUDE.md Swift overview table, stale Swift/skill symbol references in CLAUDE.md

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Create the plan-final commit on `wt/slot4`.

Phase 5 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

1. `git status` — confirm only intentional files are staged or unstaged.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2026-08-09-session-audit-interrupt-detection · Phase 6 — Commit & Tag

   Adds session-interrupt-audit.sh (permissionMode + delta classification),
   session-allowlist-update.sh (jq-based idempotent append), upgrades
   session-permission-gaps.sh with auto-detect flags, and wires a 7th gather
   agent + interruptedCalls schema field into session-audit.js.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch.

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header shows `> **Landed:** <version>` (filled in at land)
