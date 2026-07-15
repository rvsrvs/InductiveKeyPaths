---
type: knowledge
domain: tech
created: 2026-07-16
updated: 2026-07-16
confidence: high
source: ingest
article-date: 2026-06-08
url: https://arxiv.org/pdf/2606.10209
arxiv-id: "2606.10209"
---

# Less Context, Better Agents (arXiv 2606.10209)

**Full title:** *Less Context, Better Agents: Efficient Context Engineering for Long-Horizon
Tool-Using LLM Agents*
**Authors:** [[People/Abhilasha-Lodha]], Mahsa Pahlavikhah Varnosfaderani, Abir Chakraborty,
Abhinav Mithal (Microsoft)
**Posted:** 2026-06-08 · [arXiv:2606.10209 (PDF)](https://arxiv.org/pdf/2606.10209)

Primary-source ingest of the paper cited (as an *unverified, future-dated* claim) by
[[Tooling/Claude-Code-Harness-Loop]] and [[Reference/Claude-Code-Tooling-Repos]]. The headline
numbers there — 91.6% (prune+summarize) vs 71.0% (full history) — are **confirmed** by this reading.

Central thesis: **for long-horizon, tool-heavy agent workflows, retaining full conversation history
actively hurts** — not merely wastes tokens. Old tool responses describe *superseded* form state, and
an agent that re-reads them makes stale-state decisions. Selectively keeping only the recent tool
interactions improves both task success *and* cost. #context-engineering #agents #tool-use #context-rot

## Setup

- **Task:** autonomous hotel-expense *itemization* in Microsoft Dynamics 365 Finance & Operations
  (D365 F&O), driven via a **Model Context Protocol (MCP)** proxy exposing 21 F&O tools.
- **Hard success criterion:** decompose a receipt total into 4–22 line items so the remaining
  unallocated amount reaches **exactly $0.00** — any nonzero residual is a *failure* (mirrors real ERP
  compliance). "Completely Itemized" is the primary metric.
- **Benchmark:** 50 hotel tasks, 5 independent runs each; primary model GPT-5, cross-check on
  Claude Sonnet 4.5. Verbose MCP responses are 500–3000 tokens each; a run accumulates 50k–150k+
  tokens over 15–30 tool calls.

## The four configurations

| Cfg | Policy | Comp. Itemized | Total tokens | Time (hrs) |
|---|---|---|---|---|
| C1 | GPT-5, **no user model** (motivating ablation) | 8.0% | 532.6K | 3.08 |
| C2 | + user model, **full context** (baseline) | 71.0% | 1,480,996 | 14.56 |
| C3 | + user model, **prune to last 5 tool pairs** | 79.0% | 535.3K | 5.39 |
| C4 | + user model, **last 5 + summarize (window 3)** | **91.6%** | 553.4K | 5.79 |

The **user model** (a second LLM, GPT-4.1, playing "the user") is held constant across C2–C4 so the
context-engineering claim rests only on the C2→C3→C4 gradient. C1 exists solely to explain *why* the
user model is needed: in a non-interactive harness GPT-5 stalls mid-task waiting for confirmation,
so C1 collapses to 8%. This stalling is **model-specific** — Sonnet 4.5 already hits 88.0% with no
user model.

## Headline findings

1. **Pruning beats full history on both axes.** C2→C3: +8pp completion **and** −63.9% tokens,
   −63% wall-clock. Counterintuitive but interpretable — retaining stale form snapshots introduces
   noise that drives wrong field assignments.
2. **Summarization recovers the tail.** C3→C4: +12.6pp completion for only +3.4% tokens (one extra
   LLM call per eviction). The one-line progress summary restores task-level awareness (how many
   items done, running balance) that pure pruning discards, killing *premature termination*.
3. **C2 is impractical at scale:** 2.68× the tokens of C4, 14.56 h vs 5.79 h, input:output ratio
   594.7:1 — input dominates, so input reduction yields the efficiency win.
4. **Generalizes** across Travel and Meals & Gifts categories and to Sonnet 4.5 (92.0%→94.5% with
   summarization), though the C1→C2 gap shrinks with simpler receipts.

## Algorithm 1 — ConstructContext (the policy)

Inputs: history `H`, keep-window `N` (=5), summary-window `W` (=3).
- Evict the oldest `max(0, #tool_msgs − N)` tool messages **together with their preceding
  assistant tool-call message** (evict whole call/response *pairs*, the semantic unit).
- If `W ≠ 0` and anything was evicted, summarize the `W` most-recently-evicted messages
  (or *all* evicted if `W = −1`, the full-history-compaction ablation) and re-insert a single
  summary at the earliest evicted position.
- Operates at the **semantic level** (whole tool pairs), unlike token-level compressors (LLMLingua,
  Selective Context) that can corrupt structured form state, and unlike external memory stores
  (MemoryBank, LongMem) aimed at multi-session *dialogue* recall.

Sensitivity: results plateau beyond `N=5`; `W>3` adds cost without accuracy gains.

## Failure taxonomy (Table 5, why pruning works)

| Failure mode | C2 | C3 | C4 |
|---|---|---|---|
| **Stale-state reference** | 34 | 6 | 4 |
| Premature termination | 9 | 18 | **3** |
| Duplicate / skipped repeat item | 12 | 11 | 5 |
| Wrong subcategory mapping | 8 | 9 | 6 |
| Tool / form navigation error | 6 | 5 | 2 |
| Residual amount mismatch | 4 | 4 | 1 |
| **Total non-completions** | 73 | 53 | **21** |

Pruning cuts stale-state errors 47%→11% but *triples* premature termination (running balance no
longer visible) — exactly the gap summarization closes. Residual modes (wrong subcategory mapping in a
23-entry catalog with near-synonyms like *Room tax* vs *Non-room tax*) are policy-invariant and bound
the headroom.

## Why it matters here

Direct evidence for the "context rot" intuition in [[Tooling/Agent-Loop-Pattern]]: **more standing
context is not free and often net-negative** for long tool-using loops. The prune-plus-summarize
policy is the concrete mechanism behind the harness-loop advice to *prune memory* and keep verifier
subagents in a fresh context. The paper is careful about scope — it frames results as strong evidence
for *one class* of enterprise tool-use workflow, not universal generalization.
