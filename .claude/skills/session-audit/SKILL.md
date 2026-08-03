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
/session-audit [--since <tag-or-sha>]
```

- `--since <ref>` — scope the git log to this ref (default: branch divergence from `origin/master`).

## Step 1 — Gather the inventory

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

## Step 2 — Dispatch the analysis agent

Dispatch a fresh-context agent with the inventory output and work surface from Step 1.
Use the prompt template in `references/analysis-agent-brief.md`, substituting the two
bracketed placeholders with the actual output from Step 1.

## Step 3 — Report findings

Present the agent's output as two tables followed by its top recommendations.

If both tables are empty: "No gaps found — session skill and script usage appears appropriate."

## Step 4 — Act on top recommendations (optional)

For each confirmed gap the agent flags as high-value:

| Finding type | Handoff |
|---|---|
| New script warranted | Invoke `/script-extract` with the recurring pattern as input |
| New skill warranted | Invoke `/skill-creator` with the use-case description |
| Existing skill description too narrow | Edit the `description:` field in the skill's `SKILL.md` — triggering conditions only (SDO rule) |
| Existing script `when:` header too narrow | Edit the `# when:` comment in the script |

Apply only the top 1–2 items per session to keep the audit lightweight.

Before closing the audit, run a deferred-work sweep: check whether any regression, out-of-scope issue, or non-obvious lesson surfaced during the session without a corresponding `/log-bug` or `/learning-capture` invocation. If yes, file them now — a regression recorded only in a test comment or TODO is not discoverable in future sessions.

## Step 5 — COULD_BE_SCRIPTED detection + test verification (optional)

Scan for the LLM-as-script anti-pattern: agent dispatches in the session whose task is fully
deterministic. Run the detection script and its test suite:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/session-audit/scripts/detect-deterministic-llm.sh"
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
