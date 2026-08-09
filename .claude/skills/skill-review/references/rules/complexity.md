# Complexity (scriptability + decomposition)

The Complexity **rule** covers decomposition cues (section/branch/resource counts above) and
**scriptability** — the exact mirror of graphy-ness: where graphy-ness flags *multi-agent
orchestration* that belongs in a **workflow**, scriptability flags a *deterministic
single-threaded mechanism run* that belongs in a **script**. The `SCRIPTABILITY_RUN` signal
counts the longest contiguous run of numbered step-sections that are raw pure mechanism (a
`step1→step2→step3` flow of fixed CLI/git that the agent re-executes one command at a time),
after subtracting the three disqualifiers:

| # | Disqualifier | Why the section stays prose |
|---|---|---|
| 1 | **MCP-tool step** — `BuildProject`, `RunAllTests`, `XcodeRefresh…` | Bash cannot invoke MCP tools |
| 2 | **Interleaved judgment** — weigh / interpret / decide / assess | Judgment is the agent's job, not the script's |
| 3 | **User-consent gate** — pause / confirm / ask the user | Consent must stay an agent decision |

A step already collapsed to a lone `scripts/*.sh` invocation, or a state-mutating VCS/remote
action (`git commit|push|tag|merge`, `gh pr merge|create`), is not a raw mechanism run — the
signal excludes both, so an already-extracted skill reports `SCRIPTABILITY_RUN=0`.

Severity: `SCRIPTABILITY_RUN ≥ 2` → **Should fix** — "Steps N–M are a repeatable process;
extract to `scripts/` (run `/script-extract`)." A run of 1 is **Informational** with the same
recommendation. Like promotion, extraction is a judgment call, never a **Must fix** — confirm
the run against the skill text (the signal is heuristic) before flagging.

**Numbered-list smell.** `NUMBERED_LIST_MAXRUN` counts the longest run of ordered-list
items (`1. … 2. … 3. …`) found in any single section of the skill body, outside code
fences. A numbered list of three or more items is a first-class complexity smell —
ordering implies a protocol the agent re-derives identically every invocation, which
belongs in a workflow, script, or helper skill rather than the skill body. Inspect to
determine the exit path:

- **"Steps to complete in order" / execution protocol** — a sequential task list where
  each item is a distinct LLM or tool action — is a **for-loop shape**
  (`for step in steps { execute(step) }`). **Should fix**: recommend `/for-each` when
  items are homogeneous; `/workflow-promote` when items are heterogeneous, involve
  sub-skill invocations, branching, or user-consent gates. This is the primary exit path
  for skill checklists and process steps; do not route these to `references/`.
- **Items are deterministic mechanical CLI/git steps** →
  **Should fix**: recommend `/script-extract`.
- **Items describe static design or reference content** (what the skill IS or how it was
  designed, not what it DOES each invocation) → **Should fix**: extract to a
  `references/` document and replace with a one-sentence pointer.

A run of 1–2 items is **Informational**. Never a **Must fix** — confirm the intent of the
list against the skill body before routing. This rule is the primary owner of numbered-step
routing; when `body-content` also fires a map-not-a-manual finding for the same list,
report under **Complexity** and omit the body-content duplicate.

**`PROSE_BRANCH_COUNT` gate.** When `PROSE_BRANCH_COUNT ≥ 8`, inspect the branch language in
the body — two cases:

- **Conditional gate-selection** (e.g. `if file is .sh → shellcheck; if .md → markdownlint`) —
  a routing table the agent re-derives identically every invocation. Severity: **Should fix** —
  "N branch points form a routing table; extract to a script (`/script-extract`)."
- **Contextual reasoning** (e.g. `if the user intends X / depending on what the agent observes`)
  — judgment the agent must supply. Severity: **Informational** — report count as a decomposition
  cue alongside the other signals.

Threshold rationale: `git-commit/SKILL.md` (`PROSE_BRANCH_COUNT=14`) is the prototypical
false-negative that motivated this rule. A threshold of 8 catches clear routing-table cases
without firing on well-reasoned skills with 4–6 conditional clauses. Like all complexity
findings, never a **Must fix**.

## Brew-tool preference (advisory)

When a bundled `scripts/` file re-implements logic that a brew-available CLI already
provides — for example, a custom markdown parser where `markdownlint-cli2` would serve,
a custom prose checker where `vale` would serve, or a custom YAML transformer where `yq`
would serve — report as **Should fix**:

> "`<script-name>` re-implements functionality available in `<brew-cli>`; prefer wrapping
> the brew CLI per the brew-first audit in `skill-create`."

This is **never a Must fix** and is advisory only. The reviewing agent must read the
script source to confirm that the duplication is substantive before flagging. Thin wrappers
that add project-specific argument marshalling around a brew CLI are correct and must not
be flagged. When both a resource-focus finding and a brew-preference finding apply to the
same script, report under **Brew-tool preference** and omit the resource-focus duplicate.
