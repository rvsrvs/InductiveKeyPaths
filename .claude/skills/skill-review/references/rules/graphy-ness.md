# Workflow shape (graphy-ness)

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
| Sequential gate chain | A numbered step sequence of ≥ 3 steps where the agent acts as sole orchestrator between steps, re-loading full context at each. **First, check abort semantics.** A **sequential-halt chain** (each step either passes or the entire sequence aborts — e.g. a pre-flight gate sequence) does NOT qualify as a promotion candidate: steps are not independently executable and promotion adds no value over a script. For a halt chain: if all steps are pure mechanism, disposition is **script-extract**; if any step requires LLM judgment, disposition is **keep as a skill** (halt logic and judgment must co-locate). A **non-halt chain** (each step produces an independent result; failure of one does not abort others) does qualify. For a non-halt chain: if all steps are pure mechanism, disposition is **script-extract** — already covered by `SCRIPTABILITY_RUN`; if any step requires LLM judgment, disposition is **workflow-promote** — mechanism steps become script-calling subagents, judgment steps become reasoning subagents. |

This is distinct from the body-content repeatable-process check: repeatable-process is
deterministic *single-threaded* mechanics (grep/git/jq) that belong in a **script**;
graphy-ness is *multi-agent orchestration* that belongs in a **workflow**.

Severity: 2+ signals → **Must fix** — "Promote to a workflow; invoke `workflow-promote`."
Work that can be parallelized must be parallelized: sequential fan-out over independent agents
wastes wall-clock time and forces the user to wait for serial context reloads that a workflow
would run concurrently. A **non-halt** sequential gate chain alone (≥ 3 steps) counts as 2
signals — the per-step context reload cost is high enough to trigger Must fix without a second
corroborating signal. A **sequential-halt/abort chain** does not count as a signal toward this
rule regardless of length. 1 signal → **Should fix** with the same recommendation.

Exception: when the skill targets a host that lacks a concurrency primitive (e.g. Grok — see
`.grok/workflows/README.md` Host N/A map), sequential execution is a port constraint, not a
design failure. Apply this rule only to the Claude JS source (`.claude/workflows/*.js`); a
Rhai port that runs the same agents sequentially is conformant for its host.

## Agent-task determinism (LLM-as-script anti-pattern)

A fourth signal type distinct from fan-out, loop-language, and fan-out helpers. For each
Agent/Workflow dispatch in the skill body, classify the task description:

| Label | Condition |
|---|---|
| DETERMINISTIC → flag | Task has deterministic-task patterns AND no judgment keywords |
| JUDGMENT → keep | Task contains weigh / assess / decide / interpret / evaluate / determine which |

**Unit-test discriminator:** "If you can write a passing unit test for the return value given
fixed inputs, the task is deterministic — write a script instead."

The signal `AGENT_DETERMINISM_HINTS` counts body lines that match deterministic patterns
without offsetting judgment language. Confirm each hit against the actual dispatch text.

Severity: 1 deterministic dispatch → **Informational**; 2+ → **Should fix**.

## Anti-pattern: sequential gate chain

A sequential gate chain is a numbered step sequence of ≥ 3 steps where each step is a
gate: it either passes (allowing the sequence to continue) or the entire sequence aborts.
This pattern does NOT trigger the graphy-ness rule — it is a sequential-halt chain.

**Why it does not qualify:** Steps in a halt chain are not independently executable (step N
requires step N−1 to pass) and promotion to a workflow adds no value over a script. The
agent's role is to execute each gate in order and abort on the first failure — this is pure
sequential mechanism, not multi-agent orchestration.

**Correct disposition for a sequential gate chain:**

- If all steps are pure mechanism (shell checks, file existence, pattern matching): **script-extract**.
- If any step requires LLM judgment (interpreting output, making a design call): **keep as a skill** (halt logic and judgment must co-locate).

**What does qualify as a workflow-shape signal:** A non-halt chain where each step produces
an independent result and failure of one step does not abort the others. If any such step
requires LLM judgment, disposition is **workflow-promote**. This distinction — halt vs.
non-halt — is the key discriminator; apply it before counting any sequential chain as a
graphy-ness signal.
