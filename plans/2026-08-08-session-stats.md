# Session Stats

> **Release:** patch
> **Landed:** _assigned at land_
> **Spec:** docs/specs/2026-08-08-session-stats-design.md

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
- `session-audit.js` is not modified; it already passes `--transcript` to the script.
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

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Preflight & Session Flags | Dependency check (miller ≥ 6, datamash, jq); `--session-id`, `--most-recent`, `--list` flags |
| 1 | Extract Named Functions | `_analyse_transcript` → 9-function dispatcher; close bug `88f45aa1` |
| 2 | jq→mlr Histogram Refactor | Replace `declare -A` with `jq\|mlr` bucket pipeline; verify identical output |
| 3 | `_session_duration` | Wall-clock span as first output line |
| 4 | `_tool_name_counts` | Tool call count+percentage table |
| 5 | `_blast_radius` & `_repeated_calls` | File access heatmap + repeated call detector |
| 6 | `_subagent_summary` | Cross-agent token/turn/tool ratio with verdict thresholds |
| 7 | INDEX.md Update | Update `when:` header; regenerate via `build-executable-index.sh` |
| 8 | session-refine Step 1 Extension | Update SKILL.md + synthesis agent brief |
| 9 | Exports, Docs, CHANGELOG | Both test suites pass; smoke test on real transcript; CHANGELOG |
| 10 | Commit & Tag | Plan commit; release kind recorded; **version tag at land** |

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

## Phase 0 — Preflight & Session Flags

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

- [ ] `_check_deps` added; script exits 1 with install hints if `mlr` or `datamash` absent
- [ ] `--session-id <uuid>` flag implemented; `_resolve_session_id` searches Xcode + CLI project dirs
- [ ] `--most-recent` flag implemented; `_resolve_most_recent` correctly skips current session
- [ ] `--list` flag implemented; output sorted newest-first with UUID-prefix + mtime + spawned marker + ai-title
- [ ] Mutual exclusivity enforced for `--session-id`, `--most-recent`, `--transcript`
- [ ] `session-audit` SKILL.md documents new flags
- [ ] `session-audit.js` parses `args.sessionId` and `args.mostRecent`
- [ ] `session-refine` SKILL.md documents `--session-id` and `--most-recent`
- [ ] `shellcheck` reports zero warnings/errors on all modified scripts
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 1 — Extract Named Functions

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

- [ ] `_analyse_transcript` is a thin dispatcher (≤ 15 lines of function calls)
- [ ] All 9 named functions defined; new-signal stubs emit a section-header line only
- [ ] Output diff against prior version is empty on a test transcript
- [ ] Bug `88f45aa1` referenced and closed in commit message
- [ ] `shellcheck` reports zero warnings/errors
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — jq→mlr Histogram Refactor

### Goal

Replace the `_tool_histogram` bash-associative-array implementation (~60 lines) with the
`jq | mlr` pipeline from the design spec, producing identical output. Remove the last
`declare -A` from the script.

### Interfaces

- **Consumes:** `_tool_histogram` extracted with logic intact from Phase 1 (Phase 2 rewrites
  the implementation)
- **Produces:** `_tool_histogram` implemented via `jq | mlr put bucket | mlr stats1 | mlr
  reshape`; no `declare -A` anywhere in the script

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Implement `_tool_histogram` using the pipeline from the spec
   § `_tool_histogram` (refactor). The jq normalization emits one `{tool, size}` record per
   tool call; mlr buckets by size range, `stats1 -a count -g tool,bucket`, then `reshape -s
   bucket,count` pivots bucket values into columns.

2. Capture a reference output from the Phase 1 version, then run the Phase 2 version on the
   same transcript and diff. Output must be identical.

3. Confirm no `declare -A` or `declare -a` appears anywhere in `session-context-growth.sh`
   (`grep -n 'declare -[Aa]'` must return empty).

### Checklist

- [ ] `_tool_histogram` uses `jq | mlr` exclusively; no bash array code remains
- [ ] Output diff against Phase 1 version is empty on test transcript
- [ ] `grep -n 'declare -[Aa]'` returns empty on `session-context-growth.sh`
- [ ] `shellcheck` reports zero warnings/errors
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — `_session_duration`

### Goal

Implement `_session_duration` to emit wall-clock session span as the first output line of each
analysis block.

### Interfaces

- **Consumes:** `_session_duration` stub from Phase 1
- **Produces:** `_session_duration` function emitting `Duration      : HH:MM:SS  (startZ → endZ)`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Implement `_session_duration` per the spec § `_session_duration`: extract all timestamps
   via `jq -r 'select(.timestamp != null) | .timestamp'`, sort, take first/last. Convert
   ISO 8601 → epoch seconds via `date -j -f '%Y-%m-%dT%H:%M:%S' -u`, subtract, format as
   `HH:MM:SS`.

2. Edge case: fewer than 2 timestamps → emit `Duration: (unavailable)`.

3. Apply `sc_filter` to the jq timestamp extraction for consistency with other functions.

### Checklist

- [ ] `_session_duration` emits `Duration      : HH:MM:SS  (startZ → endZ)` format
- [ ] Fewer-than-2-timestamps path emits `Duration: (unavailable)`
- [ ] `sc_filter` applied in jq extraction
- [ ] `shellcheck` reports zero warnings/errors
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — `_tool_name_counts`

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

- [ ] `_tool_name_counts` emits correctly formatted table sorted by count descending
- [ ] Percentage column rounds to integer via `int()`
- [ ] `Total: N tool calls` line appears after table
- [ ] Empty/no-tool-call transcript path emits `(none)`
- [ ] `shellcheck` reports zero warnings/errors
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — `_blast_radius` & `_repeated_calls`

### Goal

Implement `_blast_radius` (file access heatmap for Read/Write/Edit) and `_repeated_calls`
(repeated identical calls ≥ 3× for Read/Write/Edit/Bash/Grep), sharing the same jq
normalization pattern for DRY.

### Interfaces

- **Consumes:** `_blast_radius` and `_repeated_calls` stubs from Phase 1
- **Produces:** `--- FILE BLAST RADIUS ---` and `--- REPEATED IDENTICAL CALLS (≥3 times) ---`
  sections

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Implement `_blast_radius` per the spec § `_blast_radius`: jq normalizes to `{tool, path}`
   for Read/Write/Edit; mlr counts per `(tool, path)`, sorts descending. Compute distinct file
   count via `mlr uniq -g path | wc -l` on the normalized stream.

2. Implement `_repeated_calls` per the spec § `_repeated_calls`: jq normalizes
   Read/Write/Edit/Bash/Grep to `{tool, key}` (Bash: first 80 chars of first command line;
   others: `file_path` or `pattern`); mlr filters to `count >= 3`.

3. Both functions: empty result → emit `(none — no calls repeated 3+ times)` or `(none —
   no files accessed 2+ times)` respectively.

4. Factor the shared jq normalization into a helper function or variable to avoid duplication.

### Checklist

- [ ] `_blast_radius` emits distinct file count + hot-files table (accesses ≥ 2)
- [ ] `_repeated_calls` emits table filtered to ≥ 3 occurrences
- [ ] Both emit graceful `(none)` lines on sessions with no qualifying calls
- [ ] jq normalization pattern is shared/factored (no duplication)
- [ ] `shellcheck` reports zero warnings/errors
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — `_subagent_summary`

### Goal

Implement `_subagent_summary` as a top-level function covering inline sidechains and workflow
session files, with token ratio verdicts (DANGER/WARN/OK).

### Interfaces

- **Consumes:** `_subagent_summary` stub from Phase 1; existing sidechain grouping logic;
  `--sidechains` and `--since-minutes` flags
- **Produces:** `=== SUBAGENT SUMMARY ===` block with per-block tables, cross-block totals via
  `datamash`, ratio, and verdict line

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Implement inline sidechain pipeline per the spec § (Pipeline — inline sidechains): filter
   `isSidechain == true` assistant records, group by parent UUID, sum tokens and count turns and
   tool calls per block. Use `datamash sum 1 sum 2 sum 3` for cross-block totals from the
   per-block TSV.

2. Implement workflow file pipeline per the spec § (Pipeline — workflow files): iterate over
   `--since-minutes` discovered files, run the main-chain token extraction per file, accumulate
   into a totals row.

3. Compute ratio: `(sidechain_total + workflow_total) / main_chain_total`. Apply thresholds:
   ≥ 5.0 → DANGER; ≥ 2.0 → WARN; < 2.0 → OK.

4. If neither `--sidechains` nor `--since-minutes` is provided, emit:
   `(subagent summary requires --sidechains and/or --since-minutes)`.

5. Smoke test on the current session's transcript (discovered via `--list` then
   `--session-id`). Confirm the populated path emits a ratio verdict and the no-flags path
   emits the graceful-skip line.

### Checklist

- [ ] `_subagent_summary` is top-level; called once after main-chain analysis, before per-sidechain blocks
- [ ] Inline sidechain block table emits per-block rows with `datamash` cross-block totals
- [ ] Workflow file table emits per-file rows
- [ ] Ratio and VERDICT line appear after tables
- [ ] Graceful skip emits when neither `--sidechains` nor `--since-minutes` is set
- [ ] Smoke test on real multi-agent transcript confirms both paths
- [ ] `shellcheck` reports zero warnings/errors
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — INDEX.md Update

### Goal

Update the `when:` header comment in `session-context-growth.sh` to mention all new sections,
then regenerate `.claude/scripts/INDEX.md`.

### Interfaces

- **Consumes:** completed `session-context-growth.sh` from Phases 0–6
- **Produces:** updated `when:` comment; regenerated `INDEX.md`

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Edit the `when:` header comment block at the top of `session-context-growth.sh` to list all
   sections including `_session_duration`, `_tool_name_counts`, `_blast_radius`,
   `_repeated_calls`, and `_subagent_summary`, and the new `--session-id`, `--most-recent`,
   `--list` flags.

2. Regenerate INDEX.md:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/build-executable-index.sh"
   ```

3. Confirm the updated `when:` entry for `session-context-growth.sh` appears in the
   regenerated INDEX.md.

### Checklist

- [ ] `when:` header updated to list all 9 signal sections and 3 new flags
- [ ] INDEX.md regenerated via `build-executable-index.sh`
- [ ] `session-context-growth.sh` entry in INDEX.md reflects updated `when:` header
- [ ] `shellcheck` reports zero warnings/errors on `session-context-growth.sh`
- [ ] `shfmt` diff clean; reformatted files staged
- [ ] `markdownlint` clean on `INDEX.md`
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 8 — session-refine Step 1 Extension

### Goal

Update `session-refine` SKILL.md to call `session-context-growth.sh` in Step 1 and pass its
output as a labelled section to the synthesis agent in Step 2.

### Interfaces

- **Consumes:** `session-refine` SKILL.md (Step 1 calling `session-refine-context.sh` only)
- **Produces:** updated Step 1 with two-script pattern; updated Step 2 synthesis brief with
  stats-as-evidence paragraph

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Update `session-refine` SKILL.md Step 1 per the spec § Changes to session-refine SKILL.md.
   Step 1 runs two scripts:

   ```bash
   STATS=$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-context-growth.sh" \
     ${TRANSCRIPT:+--transcript "$TRANSCRIPT"} \
     --sidechains --since-minutes 90 2>/dev/null \
     || echo "(session stats unavailable — no transcript supplied)")

   CONTEXT=$(/opt/homebrew/bin/bash \
     "$REPO/.claude/skills/session-refine/scripts/session-refine-context.sh")
   ```

2. Update Step 2 synthesis agent brief to include the stats-as-evidence paragraph from the
   spec § Step 2 synthesis agent brief — addition. Both `$STATS` and `$CONTEXT` are passed as
   separate labelled sections.

3. No other changes to Steps 2–4.

### Checklist

- [ ] Step 1 calls `session-context-growth.sh` with graceful degradation on missing transcript
- [ ] `$STATS` and `$CONTEXT` both passed as labelled sections to synthesis agent
- [ ] Stats-as-evidence paragraph added to Step 2 brief
- [ ] `--transcript`, `--session-id`, and `--most-recent` documented in Step 1 invocation notes
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 9 — Exports, Docs, CHANGELOG

### Goal

Run both test suites, smoke-test the full script on a real multi-agent transcript, verify all
9 success criteria, run `/context-review`, and record the CHANGELOG entry.

### Interfaces

- **Consumes:** `session-context-growth.sh` (all phases 0–6), `session-refine` SKILL.md
  (Phase 8), both test suites, and `CHANGELOG.md`
- **Produces:** no new symbols; terminal verification phase — confirms all prior phases'
  outputs are correct and records CHANGELOG entries

### Prerequisites

Phase 8 checklist all `[x]`.

### Steps

1. Run `session-audit/tests/run-tests.sh`:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/session-audit/tests/run-tests.sh"
   ```

2. Run `session-refine/tests/run-tests.sh`:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/session-refine/tests/run-tests.sh"
   ```

3. Smoke-test on a real multi-agent transcript (full run with sidechains):

   ```bash
   # Discover sessions
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/session-context-growth.sh" --list

   # Full analysis
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/session-context-growth.sh" \
     --session-id <uuid-from-list> --sidechains --since-minutes 90
   ```

   Verify all 9 sections appear and `=== SUBAGENT SUMMARY ===` emits a ratio verdict (not the
   skip line).

4. Check all 9 success criteria from `docs/specs/2026-08-08-session-stats-design.md`
   § Success Criteria.

5. Run `/context-review`; resolve all Must-fix items before proceeding.

6. Add CHANGELOG entries for all phases (0–8) in `CHANGELOG.md`.

### Checklist

- [ ] `session-audit/tests/run-tests.sh` exits 0; all tests pass
- [ ] `session-refine/tests/run-tests.sh` exits 0; all tests pass
- [ ] Smoke test: all 9 sections present in output
- [ ] Smoke test: `_subagent_summary` emits ratio verdict (not graceful-skip line)
- [ ] Success criteria 1–9 from design spec all met
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] CHANGELOG entries added for all phases
- [ ] `markdownlint` clean on `CHANGELOG.md`
- [ ] New skills created? N/A — no new skills; CLAUDE.md unchanged
- [ ] Stale skill references removed from CLAUDE.md? N/A — no skills modified
- [ ] Evolution table updated if applicable? N/A — no protocol evolution
- [ ] `script-review` skill run; violations fixed
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 10 — Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not created
here — it is computed at land from the header `Release:` kind and origin's max tag.

### Prerequisites

Phase 9 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2026-08-08-session-stats · Phase 10 — Commit & Tag

   Refactors session-context-growth.sh into a function-per-signal dispatcher with
   jq→mlr pipeline; adds _session_duration, _tool_name_counts, _blast_radius,
   _repeated_calls, and _subagent_summary; adds --session-id/--most-recent/--list
   flags; extends session-refine Step 1 with stats output for synthesis agents.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch for the release.

### Checklist

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label `2026-08-08-session-stats` and release kind `patch`
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

- Q1: Does `mlr reshape -s` in the installed mlr version produce the correct pivot output?
  Phase 2 must verify this on the actual installed version (`mlr --version`) before committing.
  If the flag syntax differs between mlr 5 and mlr 6, document the version-specific invocation.
- Q2: Should `session-subagent-audit.sh` (which wraps `session-context-growth.sh` per workflow
  file) be updated to expose the new `--session-id`/`--most-recent` flags through to callers?
  Currently out of scope — file a follow-up bug if this becomes needed.
