---
name: session-audit
description: This skill should be used when the session is ending, when the user asks to review how skills and scripts were used, or when asked to identify missed skill invocations or raw git/bash patterns that have a script equivalent.
allowed-tools: [Bash, Read, Agent, Skill]
---

# session-audit

> **Discoverability note:** If `/session-audit` is not recognized as a slash command, start a
> new session. The Xcode extension snapshots the skill catalog at session start; skills added
> during the session (e.g. via a merged PR) are not visible until the next session.

Audits a session's skill and script usage to surface two categories of improvement:

1. **Skill gaps** — work that matched an existing skill's trigger but bypassed it, pointing to either a missed invocation or a description that needs sharpening so the skill surfaces more reliably in future sessions.
2. **Script gaps** — recurring raw git/bash patterns that have a script equivalent in `.claude/scripts/` but were called directly, or patterns that recur enough to warrant a new script.

Produces two prioritised finding tables and optional handoffs to `/script-extract` or `/skill-creator` for top candidates.

## Arguments

```text
/session-audit [--since <tag-or-sha>] [--transcript <path>]
```

- `--since <ref>` — scope the git log to this ref (default: branch divergence from `origin/master`).
- `--transcript <path>` — path to the current session's JSONL transcript file. Used by Step 6 to extract per-invocation elapsed times for `.claude/` script calls. The path is visible in the system context (shown as the session's `.jsonl` file under the project's config directory). When omitted, Step 6 is skipped.

## Step 0 — Measure context growth

Run the context-growth script to capture per-turn context size for this session:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-context-growth.sh"
```

The script reports four things:

1. **Header** — `Human turns` (user messages typed), `Perm escalations` (mode transitions away from `default`, e.g. to `acceptEdits` / `bypassPermissions`), and context threshold.
2. **Per-turn table** — `Context`, `Delta`, `Input`, `Cached`, `Output`, `Flag` for every assistant turn.
3. **Summary** — peak/final context, VERDICT (`OK` / `WARN` / `DANGER`).
4. **Tool-call size histogram** — per-tool counts in four size buckets (`<100`, `100-499`, `500-1999`, `2000+` chars).
5. **Scriptability scoring** — for every call ≥ 2000 chars: a 0–10 score (size + line count + control-flow keywords + shebang + `.sh`-file signals) and a three-way verdict:
   - `SCRIPT` (8+) — strong `/script-extract` candidate; act on it
   - `REVIEW` (5–7) — worth a manual look; extract if it recurs
   - `SKIP` (<5) — ad-hoc, not worth extracting

Capture the full output. If the verdict is `DANGER` (peak > 180k) or `WARN` (peak > 100k), note this in the Step 4 findings and recommend workflow decomposition for the heaviest phases. For any `SCRIPT` verdict from the scriptability table, invoke `/script-extract` with that call as input before closing the audit.

## Step 1 — Subagent audit (optional, post-workflow)

After any workflow-driven skill (`plan-implement`, `skill-review`, `wiki-audit`, `verify`, etc.)
has completed, run the subagent audit to measure context growth and scriptability across every
agent the workflow spawned:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" \
  --since-minutes 90 --sidechains
```

This step covers two populations:

- **Population 1 — Sidechains:** Agent-tool spawns that ran inside the same JSONL transcript
  as the orchestrating session. These appear as nested sub-conversations branching off the main
  thread and are grouped by chain in the rollup table.
- **Population 2 — Workflow sessions:** Separate JSONL transcript files created in the project
  directory within the last N minutes (controlled by `--since-minutes`). Each file represents
  an independent session spawned by the workflow orchestrator.

Acting on the rollup output:

- Any subagent row with a `SCRIPT` verdict (scriptability score ≥ 8) is a `/script-extract`
  candidate. Invoke `/script-extract` with the call text as input before closing the audit —
  the same threshold as Step 0 applies here.
- A subagent whose peak context exceeds 100 k tokens is a decomposition signal: either the
  subagent's dispatch prompt should be narrowed, or its inputs should be pre-filtered before
  dispatch (e.g. strip irrelevant file sections, cap history passed in).

Skip this step for interactive single-skill sessions where no workflow orchestrator was involved.

## Step 2 — Gather the inventory

Run the deterministic inventory script:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-skill-audit.sh" ${SINCE:+--since "$SINCE"}
```

Capture the full output (AVAILABLE SKILLS, SCRIPTS IN INDEX, RECENT COMMITS, SKILL INVOCATIONS IN RECENT COMMITS sections).

Then capture the session's work surface — what files changed and what new tooling was created:

```bash
echo "=== CHANGED .claude/ FILES ==="
git diff --stat origin/master..HEAD
git diff --name-only origin/master..HEAD | grep -E '\.(sh|js|md)$' | grep -E '\.claude/'
```

The second command shows new scripts and skill files added this session — these are evidence of patterns that were detected as missing during the session (a gap that was closed) and help the agent understand what was being done by hand before the script existed.

## Step 3 — Dispatch the analysis agent

Dispatch a fresh-context agent with the inventory output and work surface from Step 2.
Use the prompt template in `references/analysis-agent-brief.md`, substituting the two
bracketed placeholders with the actual output from Step 2.

## Step 4 — Report findings

Present the agent's output as two tables followed by its top recommendations.

If both tables are empty: "No gaps found — session skill and script usage appears appropriate."

## Step 5 — Act on top recommendations (optional)

For each confirmed gap the agent flags as high-value:

| Finding type | Handoff |
|---|---|
| New script warranted | Invoke `/script-extract` with the recurring pattern as input |
| New skill warranted | Invoke `/skill-creator` with the use-case description |
| Existing skill description too narrow | Edit the `description:` field in the skill's `SKILL.md` — triggering conditions only (SDO rule) |
| Existing script `when:` header too narrow | Edit the `# when:` comment in the script |

Apply only the top 1–2 items per session to keep the audit lightweight.

Before closing the audit, run a deferred-work sweep: check whether any regression, out-of-scope issue, or non-obvious lesson surfaced during the session without a corresponding `/issue-create` or `/learning-capture` invocation. If yes, file them now — a regression recorded only in a test comment or TODO is not discoverable in future sessions.

## Step 6 — COULD_BE_SCRIPTED detection + test verification (optional)

Scan for the LLM-as-script anti-pattern: agent dispatches in the session whose task is fully
deterministic. Run the detection script and its test suite:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/detect-deterministic-llm.sh"
# Run the test suite to verify the detection script:
/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/tests/run-tests.sh"
```

The script (`detect-deterministic-llm.sh`) scans commit text since branch divergence for three
patterns:

1. **Deterministic-only prompt** — commit text has deterministic-task language (`check if`,
   `count the`, `list all`, `verify that`, `find all`, `compare … to`, `return yes/no`, etc.)
   with no judgment keywords (`weigh`, `assess`, `decide whether`, `evaluate`, etc.).
2. **Structurally identical responses** — a KEY= prefix repeats across multiple commit bodies,
   signalling a for-loop over identical inputs dispatched as separate agents instead.
3. **Threshold comparison** — commit text describes a number-vs-threshold verdict (no judgment
   language) — pure predicate logic that belongs in a script.

Present any findings as a `COULD_BE_SCRIPTED` table:

| Pattern | Context | Suggested replacement |
|---|---|---|

If `COULD_BE_SCRIPTED=none`, skip this section.

## Step 6 — Script performance analysis (requires `--transcript`)

If `--transcript` was not supplied, skip this step entirely and note the omission.

Run the timing audit against the session transcript:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/session-timing-audit.sh" \
    --transcript "<path-from-system-context>"
```

The script parses each Bash tool call that invoked a `.claude/` script, matches it with its
result by tool-use id, and computes the wall-clock elapsed time from the timestamp delta.

Present the full timing table and the `SLOW_SCRIPTS` verdict. For each script flagged as
slow (elapsed > its expected threshold), report it with a note on what the threshold is and
why it may be high:

- Query/check scripts (`enforce-worktree-branch.sh`, `pr-preflight.sh`, etc.): threshold 15s.
  Anything over 15s warrants investigation — these are pure git queries.
- Lint/format scripts (`markdown-gate.sh`, `run-linters.sh`, `check-doc-links.sh`): threshold 30s.
  Over 30s suggests a large staged set or a slow `vale`/`markdownlint` run.
- Build-class scripts (`cli-preflight.sh`): threshold 90s.
  Over 90s is unusual — check whether `swiftlint` or the example executables are hanging.

Do not file bugs for slow scripts in this step — surface them as observations. If a script
is consistently over threshold across multiple sessions, escalate to an `/issue-create` call.
