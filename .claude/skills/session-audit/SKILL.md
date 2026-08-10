---
name: session-audit
description: This skill should be used when the session is ending, when the user asks to review how skills and scripts were used, or when asked to identify missed skill invocations or raw git/bash patterns that have a script equivalent.
allowed-tools: [Bash, Read, Agent, Skill, Workflow]
---

# session-audit

> **Discoverability note:** If `/session-audit` is not recognized as a slash command, start a
> new session. The Xcode extension snapshots the skill catalog at session start; skills added
> during the session (e.g. via a merged PR) are not visible until the next session.

Audits a session's skill and script usage to surface improvements:

1. **Skill gaps** — work that matched an existing skill's trigger but bypassed it, pointing to either a missed invocation or a description that needs sharpening.
2. **Script gaps** — recurring raw git/bash patterns that have a script equivalent but were called directly, or patterns that recur enough to warrant a new script.
3. **Permission gaps** — un-allowlisted Bash/MCP calls that signal a needed pre-written script or allowlist entry.
4. **Language violations** — scripts or workflows generated this session that violate the shebang/interpreter policy.

Execution runs in the `session-audit` workflow: six gather agents run concurrently (context growth, permission gaps, subagent audit, inventory, language compliance, LLM-as-script detection), then a synthesis agent produces structured findings.

## Arguments

```text
/session-audit [--since <tag-or-sha>] [--transcript <path>]
               [--session-id <uuid>] [--most-recent]
```

- `--since <ref>` — scope the git log to this ref (default: branch divergence from `origin/master`).
- `--transcript <path>` — path to the current session's JSONL transcript file. Enables permission gap analysis and per-script timing data. Visible in the system context as the session's `.jsonl` file under the project's config directory.
- `--session-id <uuid>` — resolve `<uuid>.jsonl` from the Claude project directories (Xcode first, then CLI) and use it as the transcript. Mutually exclusive with `--transcript` and `--most-recent`.
- `--most-recent` — select the most recently modified session file that is **not** the current session. Use this when opening a fresh context to audit the session you just finished — auto-detection would otherwise point to the new (nearly empty) session. Mutually exclusive with `--transcript` and `--session-id`.

To list available sessions (newest-first with UUID prefix, timestamp, and title):

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-context-growth.sh" --list
```

## Pre-flight — verify the worktree branch

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

If it exits non-zero, **HALT immediately and await instructions** — do not proceed.

## Invoke the Workflow

Parse the `--since` and `--transcript` flags from the user's invocation (accept either `--since <ref>` or bare `<ref>` as the first positional arg; `--transcript <path>` is always a named flag).

**Dual-dispatch (Claude vs Grok)** — contract: `.grok/workflows/README.md`.

```bash
REPO=$(git rev-parse --show-toplevel)
HARNESS=$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/detect-agent-harness.sh" --print) \
  || { echo "Set AGENT_HARNESS=claude|grok"; exit 2; }
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/session-audit.js` | Claude `Workflow` tool with `name: 'session-audit'` and args below |
| `grok` | `.grok/workflows/session-audit.rhai` | Grok `workflow` tool with `name: 'session-audit'` and args below |

Args (both hosts):

```text
{ since: SINCE, transcript: TRANSCRIPT }
```

Omit `since` and/or `transcript` from args if not supplied — pass only what was given. Missing file for host → fail-closed.

## On Workflow Completion

The workflow returns a status object. Branch on `status`:

**`COMPLETE`** — present findings from the returned `findings` object:

1. **Skill gaps** table (from `findings.skillGaps`)
2. **Script gaps** table (from `findings.scriptGaps`)
3. **Permission gaps** table (from `findings.permissionGaps`) — omit if empty
3.5. **Interrupted calls** table (from `findings.interruptedCalls`) — omit if empty
4. **Language violations** table (from `findings.languageViolations`) — omit if empty
5. **Slow scripts** table (from `findings.slowScripts`) — omit if empty
6. **Closed this session** list (from `findings.closedThisSession`) — gaps already resolved
7. **Top recommendations** (from `findings.topRecommendations`) — the 1–2 highest-value actions

For each confirmed top-recommendation gap:

| Finding type | Handoff |
|---|---|
| New script warranted | Invoke `/script-extract` with the recurring pattern as input |
| New skill warranted | Invoke `/skill-creator` with the use-case description |
| Existing skill description too narrow | Edit the `description:` field in the skill's `SKILL.md` |
| Language violation | File an issue if no gate covers the violation type |
| `INTERRUPTED_APPROVED` ≥ 2 occurrences | Run `session-allowlist-update.sh "<pattern>"` for `ALLOWLIST_CANDIDATE`; `/script-extract` for `SCRIPT_CANDIDATE` |
| `INTERRUPTED_DENIED` | Investigate what was denied; consider `/script-extract` if pattern is safe to automate |
| `UNLISTED_FAST` ≥ 5 occurrences | `ALLOWLIST_CANDIDATE` → run `session-allowlist-update.sh "<pattern>"` |

Before closing the audit, run a deferred-work sweep: check whether any regression,
out-of-scope issue, or non-obvious lesson surfaced without a corresponding `/issue-create`
or `/learning-capture`. File them now if so, using the required actionability fields:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind bug \
  --title "<SHORT TITLE>" \
  --body "<what was noticed, where, why deferred>" \
  --owner "maintainer" \
  --resolution-path "<specific action: run /issue-fix, create plan for X, etc.>" \
  --defer-horizon next-session \
  --force-create
```

Suggested defaults: `--owner maintainer`, `--defer-horizon next-session`. Override when the
resolution path belongs to a future plan (use `next-plan`) or is explicitly
open-ended (use `open`).

**`AGENT_ERROR`** — report which agent failed (`status.failedAgent`). The inventory agent failing is fatal; offer Retry. Other agent failures degrade gracefully (that signal is marked unavailable in the analysis).

---

`scripts/session-permission-gaps.sh` — permission gap detector (Gather: permission-gaps agent)
`scripts/session-language-compliance.sh` — language policy scan (Gather: language-compliance agent)
`scripts/session-work-surface.sh` — changed `.claude/` files surface (Gather: inventory agent)
`scripts/session-timing-audit.sh` — per-script elapsed times (Gather: inventory agent)
`scripts/session-interrupt-audit.sh` — interrupt-aware per-call classification
`scripts/session-allowlist-update.sh` (in `.claude/scripts/`) — allowlist pattern append
`tests/run-tests.sh` — detection-script verification (Gather: llm-detection agent)
`assets/graph.mmd` · `assets/graph.png` — invocation graph; regenerate with `.claude/skills/skill-review/scripts/refresh-graph.sh session-audit`
