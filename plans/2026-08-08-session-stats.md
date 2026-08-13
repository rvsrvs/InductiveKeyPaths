# Session Stats

> **Release:** patch
> **Landed:** 0.4.6
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Refactors `session-context-growth.sh` from a monolithic `_analyse_transcript` function into a
function-per-signal dispatcher (Approach C), replaces its bash-associative-array histogram with
a `jq | mlr` pipeline, adds four new signal sections (`_session_duration`, `_tool_name_counts`,
`_blast_radius`, `_repeated_calls`), adds a top-level `_subagent_summary` for cross-agent token
visibility, and introduces three session-selection flags (`--session-id`, `--most-recent`,
`--list`). `session-refine` Step 1 is extended to run the updated script and pass its output as
a labelled section to the synthesis agent. Both session-audit and session-refine now start from
objective counts rather than cold qualitative transcript reads.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| session-context-growth.sh | Monolithic `_analyse_transcript`; bash-array histogram; no session-selection flags | Function-per-signal dispatcher; `jq→mlr` pipeline; `--session-id`, `--most-recent`, `--list`; 5 new signal sections |
| session-refine Step 1 | Calls only `session-refine-context.sh` | Also calls `session-context-growth.sh`; stats passed as labelled section to synthesis agent |
| session-audit.js | Calls `session-context-growth.sh` as gather agent #1 | Unchanged — new sections surface automatically via updated script |
| Cross-agent token visibility | No summary; per-file manual inspection required | `_subagent_summary` produces ratio verdict for inline sidechains + workflow agent files |

### Unchanged behaviors

- All existing output sections produced by `session-context-growth.sh` (context growth table,
  scriptability scoring, permission escalation header) remain identical in format, column
  headers, and sort order.
- `session-audit.js` is modified: `sessionId` and `mostRecent` args added; `sinceMinutes` removed; `contextGrowthFlag` selection logic introduced to forward the most specific flag to `session-context-growth.sh`.
- `session-permission-gaps.sh`, `session-subagent-audit.sh`, and `session-skill-audit.sh` are
  not modified.
- `session-refine` Steps 2–4 are unchanged.

---

## Non-Goals

- Changes to `session-audit.js` — the workflow already calls `session-context-growth.sh` as
  gather agent #1; new sections surface automatically.
- Changes to `session-permission-gaps.sh` — already covers Bash + MCP frequency counting.
- Any external API calls, caching, or cross-session aggregation.
- Session parent-child linkage recovery — not recoverable from JSONL data alone.
- Modifications to `session-refine` Steps 2–4 or the persistent memory record logic.
- Updating `session-subagent-audit.sh` to expose new flags (file a follow-up bug if needed).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `mlr reshape -s` pivot API differs between mlr 5 and mlr 6 | Low | Add `mlr --version` check to Phase 0 preflight; document minimum version; smoke-test pivot in Phase 2 before committing. |
| `--most-recent` tie-breaking fails when two sessions start within the same filesystem mtime granularity | Low | Lexicographic tie-break on filename is deterministic; verify the tie condition in Phase 0 smoke. |
| `_subagent_summary` Phase 6 has no fixture for the full path | Med | Use current session transcript (discovered via `--list`); both the populated path and the graceful-skip path are tested separately. |

---

## Global Constraints

- Bash-5 only — all scripts use `#!/opt/homebrew/bin/bash`; never zsh, stock `/bin/bash` 3.2,
  or bare `bash`.
- jq→mlr→datamash pipeline discipline: jq extracts and normalizes only; mlr aggregates, counts,
  and sorts; datamash computes statistical summaries. No cross-role mixing.
- `shellcheck` must report zero warnings/errors on all modified scripts.
- `shfmt` diff must be clean (or reformatted files staged) before each phase commit.
- `script-review` skill must pass before each phase is marked complete.
- No Python, no Perl; no `declare -A` / `declare -a` in the histogram path after Phase 2.
- All scripts in `.claude/scripts/` must have an `approved: yes` header field.
- No changes to `Package.swift` dependencies.

---

## Architectural Notes

This plan's design is captured in the Decision Log (D1–D3) below. D1 establishes the
jq→mlr→datamash tool division that governs every signal function. D2 justifies Approach C
(function-per-signal) over monolithic or class-based alternatives. D3 explains why
`--most-recent` is a distinct flag rather than auto-detection. No architectural decisions fall
outside these three entries.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | jq→mlr→datamash tool division | Three tools with overlapping JSON/aggregation capabilities; mixing roles creates maintenance burden | jq-only (complex; `group_by` is quadratic); awk/sort/uniq (no relational schema); mlr-only (no deep-nested JSON navigation) | jq extracts + normalizes; mlr aggregates; datamash for statistical scalars |
| D2 | Function-per-signal (Approach C) | `_analyse_transcript` was 300+ lines with embedded bash arrays — hard to test or extend | Approach A: keep monolithic; Approach B: class-per-signal with common interface; Approach C: named functions with shared 3-arg signature | Approach C: thin dispatcher + 9 named functions; matches bash idiom without class overhead |
| D3 | `--most-recent` as distinct flag | Auto-detection points to the new (empty) session when opening a fresh context to audit the prior one | `--session-id <uuid>` only (requires knowing UUID); `--skip-current` (negative framing); `--most-recent` (positive, self-documenting) | `--most-recent` selects newest `.jsonl` excluding current session; mutually exclusive with `--session-id` and `--transcript` |

### D1 — jq→mlr→datamash tool division

jq navigates deeply nested JSONL and emits flat records (one per event); mlr operates on those
flat records as a relational pipeline (group-by, sort, reshape, filter); datamash computes
statistical scalars (sum, p95, mean) on numeric columns mlr already produced. Mixing roles
degrades readability: `jq | sort | uniq -c | sort -rn` does aggregation work mlr handles with
two flags, and produces no named columns. The division also makes each stage individually
testable.

```bash
# jq: extraction only — one flat record per tool_use
jq -rc 'select(.type == "assistant") |
  .message.content[]? |
  select(.type == "tool_use") |
  {tool: .name}' "$TRANSCRIPT" \
  | mlr --jsonl stats1 -a count -f tool -g tool then sort -rn -f count
```

### D2 — Function-per-signal (Approach C)

The monolithic `_analyse_transcript` was difficult to isolate for testing and impossible to
extend without touching the same large function body. Approach C extracts each signal into a
named function with signature `(file sc_filter)` — the same two parameters the current function
already uses internally. The dispatcher remains a thin wrapper. Each named function is
independently testable via `/opt/homebrew/bin/bash -c "_session_duration <file> ''"`.

```bash
_analyse_transcript() {
  local file="$1" sc_filter="$2" label="$3"
  echo "=== $label ==="
  _session_duration       "$file" "$sc_filter"
  _session_header         "$file" "$sc_filter"
  _context_growth_table   "$file" "$sc_filter"
  _context_growth_summary "$file" "$sc_filter"
  _tool_name_counts       "$file" "$sc_filter"
  _tool_histogram         "$file" "$sc_filter"
  _scriptability_scoring  "$file" "$sc_filter"
  _blast_radius           "$file" "$sc_filter"
  _repeated_calls         "$file" "$sc_filter"
  echo ""
}
```

### D3 — `--most-recent` as distinct flag

The auto-detection default (most-recently-modified `.jsonl`) is correct when running
`/session-audit` at the end of an active session. But when a user opens a fresh context
specifically to audit the prior session, auto-detection points to the new (nearly empty) current
session. `--most-recent` explicitly skips the current session and selects the next-newest,
expressing the intent directly. The lexicographic tie-break on filename handles the edge case
where two files share an mtime.

```bash
_resolve_most_recent() {
  local dir="$1" current="$2"
  # Return the newest .jsonl in dir that is not current
  find "$dir" -maxdepth 1 -name "*.jsonl" -print \
    | sort -r \
    | grep -Fv "$current" \
    | head -1
}
```

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Script runs cleanly on existing transcript (all 9 sections) | 1–6 | All named functions implemented | Phase 9 smoke test |
| Histogram output identical to prior format | 2 | `jq→mlr` bucket pipeline rewrite | Phase 2 diff against captured prior output |
| `_tool_name_counts` / `_blast_radius` / `_repeated_calls` produce correct tables | 4–5 | New signal functions | Phase 9 smoke test (Step 3) |
| `_session_duration` produces valid `HH:MM:SS` span | 3 | Timestamp extraction + epoch math | Phase 9 smoke test (Step 3) |
| No `declare -A` in histogram path | 2 | Delete bash-array histogram code | Phase 2 grep check |
| `_subagent_summary` ratio verdict | 6 | `datamash` column sums + threshold logic | Phase 6 smoke with `--sidechains` |
| session-refine Step 1 calls `session-context-growth.sh` | 8 | SKILL.md edit | Phase 8 manual verify |
| INDEX.md reflects updated `when:` header | 7 | `build-executable-index.sh` | Phase 7 output diff |
| Both test suites pass | 9 | Both `run-tests.sh` invocations | Phase 9 gate |
| Smoke test on real transcript passes (all 9 sections, ratio verdict) | 9 | Phase 9 Step 3 smoke-test on real multi-agent transcript | Phase 9 Step 3 |
| Bug `88f45aa1` closed (array expansion guard) | 1 | Removed by extracting away from bash arrays | Phase 1 checklist |

---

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
| phase-7 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Verify all required tools are available at needed versions, add `--session-id`, `--most-recent`,
and `--list` flags to `session-context-growth.sh`, and propagate new flags to `session-audit`
SKILL.md, `session-audit.js`, and `session-refine` SKILL.md.

### Interfaces

- **Consumes:** existing `session-context-growth.sh` (auto-detection via most-recent `.jsonl`)
- **Produces:** `session-context-growth.sh` with `--session-id`, `--most-recent`, `--list`
  flags; `_resolve_session_id`, `_resolve_most_recent`, and `_list_sessions` helpers

### Prerequisites

Working tree clean (design spec committed).

### Steps

1. Add a `_check_deps` block near the top of `session-context-growth.sh` (after any existing
   `jq` check):

   ```bash
   _check_deps() {
     local missing=()
     command -v jq       &>/dev/null || missing+=("jq (brew install jq)")
     command -v mlr      &>/dev/null || missing+=("mlr (brew install miller)")
     command -v datamash &>/dev/null || missing+=("datamash (brew install datamash)")
     if [[ ${#missing[@]} -gt 0 ]]; then
       printf 'ERROR: missing required tools:\n' >&2
       printf '  %s\n' "${missing[@]}" >&2
       exit 1
     fi
     local mlr_major
     mlr_major=$(mlr --version 2>&1 | grep -oE '[0-9]+' | head -1)
     if [[ "$mlr_major" -lt 6 ]]; then
       echo "WARN: mlr version $mlr_major detected; mlr 6+ recommended" >&2
     fi
   }
   ```

2. Add `--session-id <uuid>`, `--most-recent`, and `--list [--project <slug>]` to the
   flag-parsing block. Implement `_resolve_session_id` per the spec § Session ID Resolution;
   `_resolve_most_recent` per § `--most-recent` flag description; `_list_sessions` per
   § `--list` flag description (see `docs/specs/2026-08-08-session-stats-design.md`).

3. Enforce mutual exclusivity: if more than one of `--session-id`, `--most-recent`,
   `--transcript` is provided, exit 1 with a clear error naming which flags conflict.

4. Update `session-audit` SKILL.md Arguments section to document all three new flags alongside
   `--transcript`.

5. Update `session-audit.js` to parse `args.sessionId` and `args.mostRecent`; resolve to a
   transcript path and pass via `--transcript` to scripts that accept it.

6. Update `session-refine` SKILL.md Step 1 invocation notes to document `--session-id` and
   `--most-recent` as alternatives to `--transcript`.

### Checklist

- [x] `_check_deps` added; script exits 1 with install hints if `mlr` or `datamash` absent
- [x] `--session-id <uuid>` flag implemented; `_resolve_session_id` searches Xcode + CLI project dirs
- [x] `--most-recent` flag implemented; `_resolve_most_recent` correctly skips current session
- [x] `--list` flag implemented; output sorted newest-first with UUID-prefix + mtime + spawned marker + ai-title
- [x] Mutual exclusivity enforced for `--session-id`, `--most-recent`, `--transcript`
- [x] `session-audit` SKILL.md documents new flags
- [x] `session-audit.js` parses `args.sessionId` and `args.mostRecent`
- [x] `session-refine` SKILL.md documents `--session-id` and `--most-recent`
- [x] `shellcheck` reports zero warnings/errors on all modified scripts
- [x] `shfmt` diff clean; reformatted files staged
- [x] `script-review` skill run; violations fixed
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Decompose the monolithic `_analyse_transcript` body into 9 named functions with no behavior
change; close bug `88f45aa1` (inconsistent array expansion guard) as a side effect of moving
bash-array code into an isolated function that Phase 2 replaces.

### Interfaces

- **Consumes:** `session-context-growth.sh` from Phase 0
- **Produces:** `_session_header`, `_context_growth_table`, `_context_growth_summary`,
  `_tool_histogram` (logic preserved, Phase 2 rewrites), `_scriptability_scoring` as named
  functions; updated `_analyse_transcript` dispatcher; stubs for the 5 new functions

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. For each logical block in `_analyse_transcript`, extract into a named function with
   signature `(file sc_filter)`. Function names follow the inventory in the spec
   § Function inventory.

2. Replace the `_analyse_transcript` body with the 9-function dispatcher (≤ 15 lines). Place
   stubs for `_session_duration`, `_tool_name_counts`, `_blast_radius`, `_repeated_calls`,
   and `_subagent_summary` that emit only their section header line.

3. Verify output is byte-for-byte identical to the prior version on an existing transcript:

   ```bash
   diff <(git show HEAD:".claude/scripts/session-context-growth.sh" | /opt/homebrew/bin/bash /dev/stdin --transcript "$T") \
        <(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/session-context-growth.sh" --transcript "$T")
   ```

4. Close bug `88f45aa1` in the commit message — the inconsistent guard is isolated into
   `_tool_histogram` which Phase 2 eliminates entirely.

### Checklist

- [x] `_analyse_transcript` is a thin dispatcher (≤ 15 lines of function calls)
- [x] All 9 named functions defined; new-signal stubs emit a section-header line only
- [x] Output diff against prior version is empty on a test transcript
- [x] Bug `88f45aa1` referenced and closed in commit message
- [x] `shellcheck` reports zero warnings/errors
- [x] `shfmt` diff clean; reformatted files staged
- [x] `script-review` skill run; violations fixed
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-2` — [x]

> **Depends on:** _none (root)_

---

## Phase `phase-3` — [x]

> **Depends on:** _none (root)_

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Implement `_tool_name_counts` to emit a count+percentage table of tool calls, sorted by
frequency descending.

### Interfaces

- **Consumes:** `_tool_name_counts` stub from Phase 1
- **Produces:** `--- TOOL CALL COUNTS ---` section with markdown table + total line

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Implement `_tool_name_counts` per the spec § `_tool_name_counts`. Use a two-pass approach
   for percentages: first pass counts total via `wc -l` on the normalized jq stream, stored as
   `$TOTAL`; second pass pipes to mlr with `ENVIRON["TOTAL"]` for the `$pct` computation.

2. Confirm table header: `| Tool | Count | % |`.

3. Emit `Total: N tool calls` as the trailing line after the table.

4. Empty transcript (no tool calls) → emit `(none)` instead of an empty table.

### Checklist

- [x] `_tool_name_counts` emits correctly formatted table sorted by count descending
- [x] Percentage column rounds to integer via `int()`
- [x] `Total: N tool calls` line appears after table
- [x] Empty/no-tool-call transcript path emits `(none)`
- [x] `shellcheck` reports zero warnings/errors
- [x] `shfmt` diff clean; reformatted files staged
- [x] `script-review` skill run; violations fixed
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-5` — [x]

> **Depends on:** _none (root)_

---

## Phase `phase-6` — [x]

> **Depends on:** _none (root)_

---

## Phase `phase-7` — [x]

> **Depends on:** _none (root)_
