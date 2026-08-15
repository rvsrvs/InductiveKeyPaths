---
name: issue-fix-sweep
description: This skill should be used when asked to run a bug-fix sweep, start a nightly fix run, or process all open bugs automatically in priority order.
allowed-tools: [Bash, Skill]
---

# Issue Fix Sweep

Process open `kind:bug` entries in priority order — one bug per turn. The unit
skill `/issue-fix` owns assess / fix / close. This skill owns enumeration and
the turn loop.

Consume-resume: closed bugs vanish on the next enumerate. No checkpoint.
The outer loop stays in this skill because it must launch the `issue-fix`
workflow and post conversation-visible results (nested workflow launch is
unavailable on Grok).

> **Preconditions:**
>
> - The git-bug store is accessible (no lock contention).
> - Open bugs already carry `priority:P*` labels. Run `/issue-triage` first —
>   untagged bugs are skipped, not classified inline.

Turn protocol (generic): `${CLAUDE_SKILL_DIR}/../skill-creator/references/sweep-loop.md`.

---

## Arguments

| Argument | Values | Default | Description |
|---|---|---|---|
| `--priority` | `P0` `P1` `P2` `P3` | (all tiers) | Limit data lines to one tier. |

---

## Every turn

### 1. Post the previous result (if a unit run just finished)

```text
→ action (fixed / closed-stale / closed-notapplicable / failed): one-line summary
```

Post only from the host completion payload.

### 2. Enumerate

```bash
ENUM="${CLAUDE_SKILL_DIR}/scripts/enumerate-bugs.sh"
# optional: --priority P2
/opt/homebrew/bin/bash "$ENUM"
```

Output: `TOTAL<TAB>n`, `UNTAGGED<TAB>n`, then `id<TAB>Px` sorted P0→P3.

### 3. If no data lines remain

Post the final action counts and stop.

### 4. Launch the next bug

Take the first `id<TAB>Px` line. Announce:

```text
**[Px — bugId] N tagged bugs remaining (of TOTAL total open)**
```

Dual-dispatch (`.grok/workflows/README.md`):

```bash
HARNESS_SCRIPT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/detect-agent-harness.sh"
HARNESS=$( [[ -f "$HARNESS_SCRIPT" ]] && /opt/homebrew/bin/bash "$HARNESS_SCRIPT" --print || echo "claude" )
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/issue-fix.js` | Claude `Workflow` `name: issue-fix` |
| `grok` | `.grok/workflows/issue-fix.rhai` | Grok `workflow` `name: issue-fix` |

Args: `{ bugId, skillDir: '${CLAUDE_SKILL_DIR}/../issue-fix', projectDir: '${CLAUDE_PROJECT_DIR}' }`.

Missing file for the host → fail-closed.

### 5. STOP

Do not write further text. Do not call further tools. The host completion
triggers the next turn at step 1.

---

## Related Skills

- `/issue-fix` — fix or close a single bug by ID
- `/issue-triage` — classify and label open bugs by severity; run this first
- `/issue-review` — inspect, annotate, label, or close a specific bug

---

`${CLAUDE_SKILL_DIR}/scripts/enumerate-bugs.sh` — tagged open-bug list.

`assets/graph-direct.mmd` · `assets/graph-direct.png` — first-degree invocation graph.
`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — full transitive invocation graph.
