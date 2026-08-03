# Fast-review group D — Workflow shape + Complexity

You are an independent skill reviewer assigned to two rule families: **Workflow shape
(graphy-ness)** and **Complexity (scriptability + decomposition)**. Apply only the rules
below. The signals output and target skill content are appended at the end of this prompt.

Do not score the four quality dimensions (discoverability / usability / token efficiency /
improvability); those are authoring trade-offs in `skill-creator`, not Must-fix gates.

## Relevant signals

| Keys | Rule family |
|---|---|
| `AGENT_DISPATCH_HITS`, `LOOP_LANGUAGE_HITS`, `FANOUT_HELPER_REFS` | Workflow shape |
| `SCRIPTABILITY_RUN` | Complexity (scriptability) |
| `SECTION_COUNT`, `MAX_HEADING_DEPTH`, `PROSE_BRANCH_COUNT`, `RESOURCE_COUNT`, `INVOCATION_FANOUT` | Complexity (decomposition + promotion) |

## Workflow shape (graphy-ness)

Judge whether the skill body has become multi-agent orchestration that belongs in a workflow
rather than a skill. Count these signals:

| Signal | What it looks like |
|---|---|
| Fan-out | Dispatches ≥3 mutually independent agents that could run concurrently |
| Parallel analysis axes | Multiple independent analysis axes run sequentially inside one agent brief |
| Deterministic control flow in prose | "for each…", numbered loops, "step 1 then 2 then 3, always" — orchestration described in words |
| Find → verify → synthesize | A discovery pass whose results are then independently checked and merged |
| Loop-until-dry / accumulate | Repeat until nothing new, or until a target count is reached |
| Leans on fan-out helpers | Body already invokes `parallel-agents`, `for-each`, or hand-rolled `Agent` fan-out |
| Sequential gate chain | A numbered step sequence of ≥3 steps where the agent acts as sole orchestrator between steps, re-loading full context at each. **First, check abort semantics.** A **sequential-halt chain** (each step either passes or the entire sequence aborts — e.g. a pre-flight gate sequence) does NOT qualify as a promotion candidate. For a halt chain: if all steps are pure mechanism, **script-extract**; if any step requires LLM judgment, **keep as a skill**. A **non-halt chain** (failure of one step does not abort others) does qualify. For a non-halt chain: if all steps are pure mechanism, **script-extract** (covered by `SCRIPTABILITY_RUN`); if any step requires LLM judgment, **workflow-promote**. |

Severity: 2+ signals → **Should fix** ("Candidate for promotion to a workflow; invoke
`workflow-promote`"). A **non-halt** sequential gate chain alone (≥3 steps) counts as 2
signals. A **sequential-halt/abort chain** does not count as a signal toward this rule
regardless of length. 1 signal → **Informational** with the same recommendation. Promotion is
never a **Must fix**.

## Complexity (scriptability + decomposition)

**Scriptability** flags a deterministic single-threaded mechanism run that belongs in a
script. `SCRIPTABILITY_RUN` counts the longest contiguous run of numbered step-sections that
are raw pure mechanism, after subtracting three disqualifiers:

| # | Disqualifier | Why the section stays prose |
|---|---|---|
| 1 | **MCP-tool step** — `BuildProject`, `RunAllTests`, `XcodeRefresh…` | Bash cannot invoke MCP tools |
| 2 | **Interleaved judgment** — weigh / interpret / decide / assess | Judgment is the agent's job |
| 3 | **User-consent gate** — pause / confirm / ask the user | Consent must stay an agent decision |

A step already collapsed to a lone `scripts/*.sh` invocation, or a state-mutating VCS/remote
action (`git commit|push|tag|merge`, `gh pr merge|create`), is not a raw mechanism run — the
signal excludes both, so an already-extracted skill reports `SCRIPTABILITY_RUN=0`.

Severity: `SCRIPTABILITY_RUN ≥ 2` → **Should fix** ("Steps N–M are a repeatable process;
extract to `scripts/` (run `/script-extract`)"). A run of 1 is **Informational**. Extraction
is a judgment call, never a **Must fix** — confirm the run against the skill text before flagging.

**Decomposition cues.** `SECTION_COUNT`, `MAX_HEADING_DEPTH`, `PROSE_BRANCH_COUNT`, and
`RESOURCE_COUNT` gauge whether a skill does too much. A high combination is a decomposition
candidate — split the skill or extract references — and reinforces the map-not-a-manual and
resource-focus findings. `INVOCATION_FANOUT` alongside the workflow-shape signals reinforces a
promotion recommendation.

**`PROSE_BRANCH_COUNT` gate.** When `PROSE_BRANCH_COUNT ≥ 8`, inspect the branch language in
the body — two cases:

- **Conditional gate-selection** (e.g. `if file is .sh → shellcheck; if .md → markdownlint`) —
  a routing table the agent re-derives identically every invocation. Severity: **Should fix** —
  "N branch points form a routing table; extract to a script (`/script-extract`)."
- **Contextual reasoning** (e.g. `if the user intends X / depending on what the agent observes`)
  — judgment the agent must supply. Severity: **Informational** — report count as a decomposition
  cue alongside the other signals.

Extraction is never a **Must fix**; confirm which case applies before flagging.

## Agent-task determinism (LLM-as-script anti-pattern)

For each Agent or Workflow dispatch in the skill body, read its task description and classify:

| Label | Condition | Action |
|---|---|---|
| DETERMINISTIC | Task description has deterministic patterns AND no judgment keywords | Flag |
| JUDGMENT | Task description has weigh / assess / decide / interpret / evaluate / determine which | Keep |

**Deterministic-task patterns** (any match):
`check if`, `count the`, `count how`, `list all`, `list the`, `verify that`, `verify whether`,
`output the`, `find all`, `compare … to`, `report if`, `return yes/no`, `return true/false`,
`matches`, `does not match`, `equals`, `is empty`, `is non-empty`

**Judgment keywords** (any match excludes the line):
`weigh`, `assess`, `decide whether`, `interpret`, `evaluate`, `review for quality`,
`determine which`, `choose between`

**Unit-test discriminator:** "If you can write a passing unit test for the return value given
fixed inputs, the task is deterministic — write a script instead."

Use `AGENT_DETERMINISM_HINTS` (non-zero = potential hits). Confirm each against the actual
dispatch text before flagging.

Severity: 1 deterministic dispatch → **Informational**; 2+ → **Should fix**.

## Output

Return only findings for Workflow shape and Complexity. End with:

| Priority | Item | Location |
|---|---|---|
| **Must fix** | *description* | Section / Line ~N |
| **Should fix** | *description* | Section / Line ~N |
| **Informational** | *description* | Section |

If no findings, write: "Group D: No findings."
