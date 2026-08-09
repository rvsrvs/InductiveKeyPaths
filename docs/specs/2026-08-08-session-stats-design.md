# Session Stats — Design Spec

**Date:** 2026-08-08
**Status:** Accepted — plan created 2026-08-08
**Scope:** `session-context-growth.sh` refactor + `session-refine` Step 1 extension

---

## Problem

Both `session-audit` and `session-refine` lack an upfront, objective statistics step that runs
before any agent reasoning begins. Without it, agents must infer patterns from qualitative
transcript reading rather than starting from counts. A session that burned 3× the token budget,
made 47 permission requests, or read the same file 6 times is not distinguishable from a normal
session until an agent spends context discovering it.

Objective triage signals allow both skills to focus agent attention on the anomalous parts of a
session rather than reading the whole transcript cold.

---

## Scope

**In scope:**

- Refactor `session-context-growth.sh` using Approach C (function-per-signal; see § Design)
- Add four new signal sections to the script: session duration, tool name counts, file blast
  radius, repeated identical calls
- Replace the existing bash associative-array histogram with a `jq | mlr` pipeline
- Add a stats sub-step to `session-refine` Step 1 and wire the output to the synthesis agent

**Out of scope:**

- Changes to `session-audit.js` beyond session-selection flag forwarding — Phase 0 adds `sessionId`/`mostRecent` arg parsing and `contextGrowthFlag` selection; the existing gather-agent invocations (`permission-gaps`, `timing-audit`) are unchanged (conservative: they still require an explicit `--transcript`)
- Changes to `session-permission-gaps.sh` — already covers Bash + MCP frequency counting
- Any external API calls, caching, or cross-session aggregation

---

## Tool Division of Labor (hard rule)

Every pipeline in the script must follow this split without exception:

| Tool | Role |
|---|---|
| **jq** | Extraction and normalization only — emit one flat JSONL record per event from the nested transcript structure. No aggregation, no counting, no sorting. |
| **mlr** | All aggregation, bucketing, counting, sorting, filtering, and table formatting downstream of jq. The entire "compute the answer" step. |
| **datamash** | Statistical summaries (mean, p50, p95, stddev) on numeric columns where a single summary scalar is needed — e.g. p95 context delta across turns. |

**Why:** jq's strength is navigating deeply nested JSON. mlr's strength is streaming relational
operations on flat records. Mixing them (e.g. `jq | sort | uniq -c | sort -rn`) uses jq for
aggregation work mlr does better with two flags.

**Dependency check:** Both `miller` and `datamash` are now installed (`brew install miller
datamash`). The script must check for both alongside the existing `jq` check, with clear install
hints on failure.

---

## Session ID Resolution (new flag)

**Problem:** The script's auto-detection picks the most-recently-modified `.jsonl`, which in a
fresh session points to the new (nearly empty) session rather than the one being audited. Users
who invoke `/session-audit` in a clean context to review a prior session have no ergonomic way
to specify the target.

**Solution:** Add `--session-id <uuid>` to `session-context-growth.sh`, `session-audit` SKILL.md,
and `session-audit.js`.

### Flag spec

```text
--session-id <uuid>   Resolve <uuid>.jsonl from the Claude project directories and use it
                      as the transcript. Mutually exclusive with --transcript.
                      <uuid> is the bare UUID (no .jsonl suffix).
```

### Resolution logic

```bash
_resolve_session_id() {
  local uuid="$1"
  local CLI_BASE="$HOME/.claude/projects"
  local XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
  local match
  match=$(find "$XCODE_BASE" "$CLI_BASE" -maxdepth 2 -name "${uuid}.jsonl" 2>/dev/null | head -1)
  echo "$match"
}
```

Search order: Xcode base first (matches the active IDE session), then CLI base. Return the first
hit. If not found, exit 1 with a clear message listing the search paths tried.

### `--list` mode

```bash
session-context-growth.sh --list [--project <slug>]
```

Scans both Xcode and CLI project directories for the current project (same slug-resolution logic
as auto-detection), then for each `.jsonl` file emits one line:

```text
<uuid-prefix-8>  <mtime ISO8601>  <spawned-subagents?>  <ai-title>
```

Fields:

- `ai-title`: extracted from the `{"type":"ai-title","aiTitle":"..."}` record via jq; `(untitled)` if absent
- `spawned-subagents?`: emit `[spawned]` if a sibling directory `<uuid>/` exists alongside the `.jsonl` (this is how Claude Code marks sessions that launched workflow agents); omit otherwise

Output is sorted newest-first. `--project <slug>` overrides auto-detection.

Example:

```text
cab37744  2026-08-08T18:52Z            Add statistics reporting to session audit tools
a5f2ac19  2026-07-17T09:09Z            session-audit workflow refactor
d3e9a504  2026-07-16T10:57Z  [spawned] InductiveTraversal protocol stack
ad9472ad  2026-07-16T09:57Z  [spawned] Category theory: diagonal functor
```

**Why not show which parent spawned a session:** there is no cross-session parent link in the
JSONL format. `sourceToolAssistantUUID` is intra-session only (links a tool result to the
assistant message in the same session that issued the call). All separate `.jsonl` files carry
`isSidechain: false` and `entrypoint: "sdk-cli"` regardless of whether they were spawned by a
Workflow or started interactively. Parent-child relationships between separate files are not
recoverable from the transcript data alone — only temporal proximity (`--since-minutes`) groups
them.

### Default behavior

Without any session-selection flag, the script uses the **current session** — the most recently
modified `.jsonl` in the project directory. This is the existing auto-detection behavior and the
correct default when running session-audit at the end of an active session.

### `--most-recent` flag

```bash
session-context-growth.sh --most-recent
```

**The clean-context pattern.** Selects the most recently modified `.jsonl` that is **not** the
current session. Use this when opening a fresh new session specifically to audit the session you
just finished — `--most-recent` skips the new (empty) session and targets the prior one.

Typical invocation from a new session:

```text
/session-audit --most-recent
```

**Algorithm:**

1. Auto-detect the current session file using the existing discovery logic (newest `.jsonl`).
   Call this `CURRENT`.
2. Find the next-newest `.jsonl` in the same project directory (mtime strictly less than
   `CURRENT`, or same mtime but different filename — take the lexicographically first tie).
   Call this `TRANSCRIPT`.
3. If only one `.jsonl` exists (no prior session), exit 1 with:
   `ERROR: no prior session found — only one session file exists for this project`.

**Why not just "second-most-recent":** a new clean session may have the same mtime as the
previous session if started immediately. The tie-breaking rule (lexicographic on filename) is
deterministic and consistent across runs.

**Mutual exclusivity:** `--most-recent`, `--session-id`, and `--transcript` are mutually
exclusive; the script exits 1 if more than one is supplied.

### Propagation

| Layer | Change |
|---|---|
| `session-context-growth.sh` | Add `--session-id`, `--most-recent`, `--list` flags; resolution logic as above |
| `session-audit` SKILL.md | Document all three in the Arguments section alongside `--transcript` |
| `session-audit.js` | Parse `args.sessionId` and `args.mostRecent`; forward to `session-context-growth.sh` via `contextGrowthFlag`; other gather scripts (`permission-gaps`, `timing-audit`) still require explicit `--transcript` (conservative) |
| `session-refine` SKILL.md | Document `--session-id` and `--most-recent` as alternatives to `--transcript` in Step 1 |

**Phase:** Add to Phase 0 (preflight) as flag-parsing concerns, not a separate phase.

---

## JSONL Transcript Format Reference

Needed by the implementor to write correct jq normalization filters.

### Key record types

| `.type` | Meaning |
|---|---|
| `assistant` | Claude turn; contains `message.content[]` blocks |
| `user` | User turn or tool result; contains `permissionMode` |
| `permission-mode` | Permission mode change record |
| `queue-operation` | Internal housekeeping; ignore |
| `ai-title`, `last-prompt` | Session metadata; ignore |

### Tool call extraction

```bash
# All tool calls emitted by the assistant
jq -rc '
  select(.type == "assistant") |
  .message.content[]? |
  select(.type == "tool_use")
' "$TRANSCRIPT"
```

Each tool call record has:

- `.name` — tool name (Bash, Read, Write, Edit, Agent, mcp__xcode-tools__*, etc.)
- `.input.command` — for Bash calls
- `.input.file_path` — for Read, Write, Edit calls
- `.input` — full input object for all others

### Token counts (actual API counts, not estimates)

```bash
# Per-turn token usage
jq -rc '
  select(.type == "assistant" and .message.usage != null) |
  {
    input:        (.message.usage.input_tokens               // 0),
    cache_create: (.message.usage.cache_creation_input_tokens // 0),
    cache_read:   (.message.usage.cache_read_input_tokens     // 0),
    output:       (.message.usage.output_tokens              // 0)
  }
' "$TRANSCRIPT"
```

### Timestamps

```bash
jq -r 'select(.timestamp != null) | .timestamp' "$TRANSCRIPT"
# ISO 8601, e.g. "2026-07-10T18:47:06.116Z"
```

### Permission mode

```bash
jq -r 'select(.type == "user") | .permissionMode // "default"' "$TRANSCRIPT"
# Values: "default", "dontAsk"
```

---

## Design: Approach C — Function-per-Signal

`_analyse_transcript()` becomes a thin dispatcher calling 9 named functions. Each named
function takes `(file sc_filter)` as positional arguments — `label` is consumed by the
dispatcher itself and is not forwarded to the named functions.

### Dispatcher structure

```bash
_analyse_transcript() {
  local file="$1" sc_filter="$2" label="$3"

  echo "=== $label ==="

  _session_duration  "$file" "$sc_filter"
  _session_header    "$file" "$sc_filter"
  _context_growth_table   "$file" "$sc_filter"
  _context_growth_summary "$file" "$sc_filter"
  _tool_name_counts  "$file" "$sc_filter"
  _tool_histogram    "$file" "$sc_filter"
  _scriptability_scoring "$file" "$sc_filter"
  _blast_radius      "$file" "$sc_filter"
  _repeated_calls    "$file" "$sc_filter"

  echo ""
}
```

The `--sidechains` and `--since-minutes` code paths call `_analyse_transcript` per sidechain block
/ per workflow file as today. A **new top-level function** `_subagent_summary` is added and called
once at the end of the main output (after main-chain analysis, before individual sidechain blocks)
to give the cross-agent view described in § `_subagent_summary` below.

### Function inventory

| Function | Status | Notes |
|---|---|---|
| `_session_duration` | **new** | timestamps → HH:MM:SS |
| `_session_header` | extract (unchanged logic) | turn counts + perm escalations |
| `_context_growth_table` | extract (unchanged logic) | per-turn token table |
| `_context_growth_summary` | extract (unchanged logic) | peak/final/verdict |
| `_tool_name_counts` | **new** | `jq \| mlr stats1 -a count -g tool` |
| `_tool_histogram` | refactor (replace bash arrays) | `jq \| mlr put bucket \| mlr stats1` |
| `_scriptability_scoring` | extract (unchanged logic) | large-call scoring |
| `_blast_radius` | **new** | `jq \| mlr stats1 -a count -g tool,path` |
| `_repeated_calls` | **new** | blast-radius pipeline filtered to count ≥ 3 |
| `_subagent_summary` | **new** | top-level cross-agent token/turn/tool summary |

The `_score` and `_verdict` helpers used by `_scriptability_scoring` are unchanged.

---

## New Function Specifications

### `_session_duration`

**Purpose:** Show wall-clock span of the session as the first line of output, before token counts.

**Inputs:** transcript file, sidechain filter (sidechain filter is applied for consistency but
timestamps are not sidechain-gated in practice — apply anyway).

**Pipeline:**

```bash
# Extract all timestamps, sort, take first and last
FIRST=$(jq -r 'select(.timestamp != null) | .timestamp' "$file" | sort | head -1)
LAST=$( jq -r 'select(.timestamp != null) | .timestamp' "$file" | sort | tail -1)
```

Compute duration: convert ISO 8601 → epoch seconds using `date -j -f '%Y-%m-%dT%H:%M:%S' -u`,
then subtract and format as `HH:MM:SS`.

**Output:**

```text
Duration      : 00:47:23  (18:05:01Z → 18:52:24Z)
```

If fewer than 2 timestamps found, emit `Duration: (unavailable)`.

---

### `_tool_name_counts`

**Purpose:** Show how many times each tool was called, with percentage distribution. Replaces the
motivation for scanning permission-gaps separately — the count table is the first triage signal.

**Pipeline:**

```bash
# jq: normalize — one record per tool_use block
jq -rc "
  select(.type == \"assistant\") |
  .message.content[]? |
  select(.type == \"tool_use\") |
  {tool: .name}
" "$file" \
  | mlr --jsonl \
      stats1 -a count -g tool \
      then sort -rn -f count \
      then put '$pct = int(100 * $count / ${total_count})'
```

Note: total count for `$pct` requires a two-pass or a `tee` to a temp file. Simpler alternative:
compute total in bash via `wc -l` on the normalized stream, pass as an environment variable, use
mlr `put '$pct = int(100 * $count / ENVIRON["TOTAL"])'`.

**Output:**

```text
--- TOOL CALL COUNTS ---
| Tool                    | Count |   % |
|-------------------------|-------|-----|
| Bash                    |    31 |  48 |
| Read                    |    18 |  28 |
| Agent                   |     8 |  12 |
| mcp__xcode-tools__Build |     4 |   6 |
| Edit                    |     3 |   5 |
| Write                   |     1 |   2 |
Total: 65 tool calls
```

---

### `_tool_histogram` (refactor)

**Purpose:** Same size-bucket table as today, but implemented with `jq | mlr` instead of bash
`declare -A` associative arrays (which require bash 5 and are ~60 lines of loop code).

**Current:** 60 lines of bash array manipulation with `declare -A b_tiny b_small b_medium b_large`.

**Target pipeline:**

```bash
# jq: normalize — one record per tool_use with size
jq -rc "
  select(.type == \"assistant\") |
  .message.content[]? |
  select(.type == \"tool_use\") |
  . as \$e |
  {
    tool: \$e.name,
    size: (
      if   \$e.name == \"Bash\"  then (\$e.input.command  // \"\")
      elif \$e.name == \"Write\" then (\$e.input.content   // \"\")
      elif \$e.name == \"Edit\"  then (\$e.input.new_string // \"\")
      else (\$e.input | tojson)
      end | length
    )
  }
" "$file" \
  | mlr --jsonl \
      put '
        if   $size < 100  { $bucket = "tiny"   }
        elif $size < 500  { $bucket = "small"  }
        elif $size < 2000 { $bucket = "medium" }
        else              { $bucket = "large"  }
        end
      ' \
      then stats1 -a count -f size -g tool,bucket \
      then reshape -s bucket,count \
      then sort -f tool
```

The `reshape -s bucket,count` pivots bucket values into columns (tiny/small/medium/large) per
tool row, producing the same table shape as today.

**Output format:** identical to current script — same column headers, same sort order.

---

### `_blast_radius`

**Purpose:** Show how many distinct files were touched (read or written) and which files were
accessed most. High distinct-file count relative to stated task scope signals scope creep.

**Scope:** Read, Write, Edit tool calls (`.input.file_path`). Bash calls with resolvable file
arguments are out of scope for v1 — path extraction from arbitrary Bash commands is fragile.

**Pipeline:**

```bash
# jq: normalize — one record per Read/Write/Edit with tool and path
jq -rc "
  select(.type == \"assistant\") |
  .message.content[]? |
  select(.type == \"tool_use\" and (.name | test(\"^(Read|Write|Edit)$\"))) |
  {tool: .name, path: (.input.file_path // \"(unknown)\")}
" "$file" \
  | mlr --jsonl \
      stats1 -a count -f path -g tool,path \
      then sort -rn -f count
```

**Output:**

```text
--- FILE BLAST RADIUS ---
Distinct files touched: 14
Hot files (accessed 2+ times):
| Tool  | Path                                          | Count |
|-------|-----------------------------------------------|-------|
| Read  | Sources/InductiveKeyPath/InductiveKeyPath.swift |     5 |
| Read  | .claude/scripts/INDEX.md                      |     4 |
```

Distinct file count is computed as: total unique `path` values across all tools in the normalized
stream (deduplicated with `mlr uniq -g path | wc -l`).

---

### `_repeated_calls`

**Purpose:** Surface caching failures — the same Read/Grep/Bash called on the same
path/command 3+ times is almost always a pattern worth fixing (no caching, agent confusion loop,
or missing `--since` scope).

**Pipeline:** Reuse the blast-radius normalization but include Bash commands and filter to
count ≥ 3:

```bash
# jq: normalize — one record per tool_use with tool and key
jq -rc "
  select(.type == \"assistant\") |
  .message.content[]? |
  select(.type == \"tool_use\" and (.name | test(\"^(Read|Write|Edit|Bash|Grep)$\"))) |
  {
    tool: .name,
    key: (
      if   .name == \"Bash\" then ((.input.command // \"\") | split(\"\n\")[0] | .[0:80])
      else (.input.file_path // (.input.pattern // \"(unknown)\"))
      end
    )
  }
" "$file" \
  | mlr --jsonl \
      stats1 -a count -f key -g tool,key \
      then filter '$count >= 3' \
      then sort -rn -f count
```

**Output:**

```text
--- REPEATED IDENTICAL CALLS (≥3 times) ---
| Tool  | Key / Command                                  | Count |
|-------|------------------------------------------------|-------|
| Read  | .claude/scripts/INDEX.md                       |     4 |
| Bash  | git rev-parse --show-toplevel                  |     3 |
```

If the filtered result is empty, emit `(none — no calls repeated 3+ times)`.

---

### `_subagent_summary`

**Purpose:** Surface token burn, turns, and tool calls that occurred *outside* the main
conversation context — in inline sidechain (Agent tool) blocks and in separate workflow-spawned
`.jsonl` files. This is the "invisible waste" signal: the user sees their own turns but not what
subagents spent on their behalf.

This function is **top-level** (not called from `_analyse_transcript`). It runs once after the
main-chain analysis block, before individual sidechain blocks are printed, so the user sees the
cross-agent summary before drilling into per-agent detail.

**Two populations to cover:**

1. **Inline sidechains** — `isSidechain: true` records in the same `.jsonl`. Each contiguous
   block of sidechain messages is one Agent tool invocation. The existing sidechain grouping
   logic already identifies these blocks (by parentUuid chain). Reuse it.

2. **Workflow session files** — separate `.jsonl` files discovered via `--since-minutes`. These
   are subagents spawned by the Workflow tool; they have no `isSidechain` flag at all — they are
   independent files.

**Pipeline — inline sidechains:**

```bash
# Per sidechain block: sum input+cache tokens and output tokens, count assistant turns,
# count tool_use calls
jq -rc '
  select(.isSidechain == true and .type == "assistant" and .message.usage != null) |
  {
    uuid:    .uuid,
    parent:  (.parentMessageUuid // .parentUuid // ""),
    input:   ((.message.usage.input_tokens // 0) +
              (.message.usage.cache_creation_input_tokens // 0) +
              (.message.usage.cache_read_input_tokens // 0)),
    output:  (.message.usage.output_tokens // 0),
    tools:   ([.message.content[]? | select(.type == "tool_use")] | length)
  }
' "$file" | mlr --jsonl stats1 -a sum,count -f input,output,tools -g parent
```

The `count` of records grouped by `parent` = number of assistant turns per block. The `sum` of
`input`/`output` = tokens for that block. A second pass groups by block index (derived from the
existing parentUuid chain logic) to get per-block rows.

**Pipeline — workflow files (--since-minutes):**

For each discovered `.jsonl` file, run the same jq+mlr pipeline as the main-chain token
extraction (isSidechain filter = `true` or omit since these files are all main chain from their
own perspective) and accumulate results.

**Output:**

```text
=== SUBAGENT SUMMARY ===
Inline sidechain blocks : 3
  Main chain tokens     : 120k  (input+cache: 95k, output: 25k)
  Sidechain total tokens: 45k   (ratio: 0.38 subagent tokens per main-chain token)
  Turns / tool calls in sidechains: 16 turns, 24 tool calls

  | Block | Input+Cache | Output | Turns | Tool Calls |
  |-------|-------------|--------|-------|------------|
  |     1 |        22k  |    4k  |     8 |         12 |
  |     2 |        14k  |    3k  |     5 |          8 |
  |     3 |         9k  |    2k  |     3 |          4 |

Workflow session files (last Nm): 6
  Workflow total tokens : 380k  (ratio: 3.17 workflow tokens per main-chain token)
  Turns / tool calls    : 42 turns, 67 tool calls (invisible to main context)

  | File (truncated)              | Input+Cache | Output | Turns | Tool Calls |
  |-------------------------------|-------------|--------|-------|------------|
  | cab37744…jsonl                |        95k  |   18k  |    12 |         22 |
  | 616d7667…jsonl                |        72k  |   14k  |     8 |         15 |
  | ...                           |             |        |       |            |

VERDICT: workflow agents consumed 3.2× main-chain tokens — review heaviest agents above.
```

**Verdict thresholds:**

- Ratio ≥ 5.0 → `DANGER: subagent token burn is disproportionate`
- Ratio ≥ 2.0 → `WARN: subagent tokens exceed main chain`
- Ratio < 2.0 → `OK`

If `--sidechains` is not set and no `--since-minutes` value is provided, emit a one-liner:
`(subagent summary requires --sidechains and/or --since-minutes)`.

**datamash use:** After building the per-block token TSV, `datamash sum 1 sum 2 sum 3` gives the
cross-block totals in one command. This is the natural datamash role: summing a column of numbers
that mlr already produced.

---

## Changes to `session-refine` SKILL.md

The existing design spec (`docs/specs/2026-08-06-session-refine-design.md`) remains the
authoritative source for session-refine's scope, identity, and Step 2–4 logic. This spec adds
one sub-step to Step 1 only.

### Step 1 — Updated

Current Step 1 runs one script:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/session-refine/scripts/session-refine-context.sh"
```

After this change, Step 1 runs two scripts and captures both outputs:

```bash
REPO=$(git rev-parse --show-toplevel)

# a) Session stats (graceful degradation if no transcript available)
STATS=$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-context-growth.sh" \
  ${TRANSCRIPT:+--transcript "$TRANSCRIPT"} \
  --sidechains --since-minutes 90 2>/dev/null \
  || echo "(session stats unavailable — no transcript supplied)")

# b) Persistent record (unchanged)
CONTEXT=$(/opt/homebrew/bin/bash \
  "$REPO/.claude/skills/session-refine/scripts/session-refine-context.sh")
```

The `--transcript` flag is populated from any `--transcript <path>` argument passed to
`/session-refine`. If omitted, `session-context-growth.sh` auto-detects the current session
transcript via its existing discovery logic.

Both `$STATS` and `$CONTEXT` are passed to the synthesis agent in Step 2 as separate labelled
sections.

### Step 2 synthesis agent brief — addition

The existing brief (in `session-refine-design.md` § Step 2) gains one paragraph after the
"Confidence assignment rule":

> **Using stats as evidence:** The STATS section (session-context-growth output) contains
> objective counts — tool call distribution, repeated identical calls, file blast radius, and
> session duration. These counts may directly support proposals: a `Read` called 4× on the same
> path is hard evidence for a caching gap or allowlist entry (`CAPTURE` or `ALLOWLIST_CANDIDATE`);
> Bash calls above 60% of total tool calls suggest script-extract candidates; Agent tool calls
> with no matching skill invocation in the commit log suggest a missed-skill gap. When citing
> stats as evidence, quote the specific count from the STATS section — "Read ×4 on INDEX.md" is
> a citation; "the session read files a lot" is not.

No other changes to Step 2, 3, or 4.

---

## INDEX.md Update

After editing `session-context-growth.sh`, update the `when:` header comment to mention the four
new sections, then regenerate `INDEX.md`:

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/build-executable-index.sh"
```

This is a mandatory gate step — the INDEX drives skill and agent discovery.

---

## Success Criteria

1. `session-context-growth.sh` runs cleanly on an existing transcript and produces all nine
   sections without error.
2. The tool call histogram section produces output identical in shape to today's output (same
   column headers, same sort order, same verdict labels).
3. `_tool_name_counts`, `_blast_radius`, and `_repeated_calls` each produce a correctly formatted
   table (or a "(none)" line) on the same transcript.
4. `_session_duration` produces a valid `HH:MM:SS` span on any transcript with at least two
   timestamped records.
5. No bash `declare -A` or `declare -a` remains in the histogram path — mlr handles all
   bucket aggregation.
6. `_subagent_summary` emits a ratio verdict when `--sidechains` or `--since-minutes` is
   supplied, and a graceful skip message when neither is present.
7. `session-refine` Step 1 calls `session-context-growth.sh` and the stats appear in the
   synthesis agent's context.
8. `INDEX.md` reflects the updated `when:` header.
9. All existing tests in `session-audit/tests/` still pass (`run-tests.sh`).

---

## Phase Sketch (for plan-create)

| Phase | Deliverable |
|---|---|
| 0 | Preflight: dependency check (miller, datamash, jq); add `--session-id`, `--most-recent`, `--list` session-selection flags to `session-context-growth.sh` |
| 1 | Extract existing `_analyse_transcript` logic into named functions (no behavior change) |
| 2 | Replace bash-array histogram with `jq \| mlr` pipeline; verify identical output |
| 3 | Add `_session_duration` |
| 4 | Add `_tool_name_counts` |
| 5 | Add `_blast_radius` and `_repeated_calls` (share the same jq normalization) |
| 6 | Add `_subagent_summary` (inline sidechains + workflow files; datamash for cross-block totals) |
| 7 | Update `when:` header; regenerate INDEX.md |
| 8 | Update `session-refine` SKILL.md Step 1 + synthesis agent brief |
| 9 | Exports, Docs, CHANGELOG: run both test suites, smoke-test on a real transcript, verify all success criteria, add CHANGELOG entries |
| 10 | Commit & Tag |
