# Scriptability

The exact mirror of graphy-ness: where graphy-ness flags *multi-agent orchestration*
that belongs in a **workflow**, scriptability flags a *deterministic single-threaded
mechanism run* that belongs in a **script**.

The `SCRIPTABILITY_RUN` signal counts the longest contiguous run of numbered
step-sections that are raw pure mechanism (a `step1→step2→step3` flow of fixed
CLI/git that the agent re-executes one command at a time), after subtracting the
three disqualifiers:

| # | Disqualifier | Why the section stays prose |
|---|---|---|
| 1 | **MCP-tool step** — `BuildProject`, `RunAllTests`, `XcodeRefresh…` | Bash cannot invoke MCP tools |
| 2 | **Interleaved judgment** — weigh / interpret / decide / assess | Judgment is the agent's job, not the script's |
| 3 | **User-consent gate** — pause / confirm / ask the user | Consent must stay an agent decision |

A step already collapsed to a lone `scripts/*.sh` invocation, or a state-mutating
VCS/remote action (`git commit|push|tag|merge`, `gh pr merge|create`), is not a raw
mechanism run — the signal excludes both, so an already-extracted skill reports
`SCRIPTABILITY_RUN=0`.

Severity: `SCRIPTABILITY_RUN ≥ 2` → **Should fix** — "Steps N–M are a repeatable
process; extract to `scripts/` (run `/script-extract`)." A run of 1 is
**Informational** with the same recommendation. Extraction is a judgment call,
never a **Must fix** — confirm the run against the skill text before flagging.

**Mechanical numbered lists.** When `NUMBERED_LIST_MAXRUN ≥ 3` and the items are
deterministic CLI/git steps, **Should fix**: recommend `/script-extract`. Protocol
lists and static-design lists belong to the **decomposition** family, not here.
When `body-content` also fires a map-not-a-manual finding for the same mechanical
list, report under **scriptability** and omit the body-content duplicate.
