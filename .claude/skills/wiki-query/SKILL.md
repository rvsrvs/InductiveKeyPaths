---
name: wiki-query
description: This skill should be used when asked what the wiki says about a topic, to search or look something up in the wiki or across the wiki forest (registry-spanning query), or to answer a question from wiki knowledge.
---

# Wiki Query

The content-out operation of the `wiki-*` suite: answer a question from wiki
knowledge by routing through hub indexes to the few relevant pages, reading only
those, and synthesizing a cited answer. All routing, access-log, and format rules
live in [`wiki-standards`](../wiki-standards/SKILL.md) — this skill navigates there
rather than restating them. Obsidian vault (authoring) + GitHub wiki (publishing)
only; no Logseq.

The two-stage read is the point: it reads the cheap hub `### Index` lines first and
loads full pages only for the handful that match, instead of grepping every page.
The full contract is in
[`hub-index-routing.md`](../wiki-standards/references/hub-index-routing.md).

## L1 first

Before touching the wiki (L2), check whether the answer is already in the existing
`MEMORY.md` file-memory (L1) — the quick rules and identity facts that load every
session. `wiki-ingest` routes dangerous-if-wrong knowledge there (decision D4). If
`MEMORY.md` already answers the question completely, cite it and stop; only fall
through to the wiki for deep, inconvenient-if-wrong knowledge (L2).

## Forest span (when a wiki-forest registry is present)

If `.claude/wiki-forest/wiki-forest.json` exists, treat the query as **forest-capable**:

1. Read the local registry cache (keys = registered wikis).
2. Prefer local vault hubs first; if routing is empty, consult forest stubs under
   `wiki/<Prefix>/` (from `wiki-forest-sync.sh`) and page indexes of linked wikis.
3. Cite cross-wiki sources with reserved-prefix wikilinks (`[[TypeTheory/…]]`, etc.).

## Query flow

Four stages, at map altitude. Format details are in the `wiki-standards` references
named at each step.

### Phase 0 — Route (cheap)

- Parse the question; identify the candidate namespaces (per the 8 namespaces in
  [schema.md](../wiki-standards/references/schema.md)) and, if forest-aware, candidate
  destination wikis.
- Read **only** the hub pages for those namespaces — specifically their `### Index`
  routing lines, not the full child pages.
- Match the question against each routing line's description and `#tags` and pick
  the ≤ 5 (target 3) most relevant child pages. This is Stage 1 of the two-stage
  contract in
  [`hub-index-routing.md`](../wiki-standards/references/hub-index-routing.md).

### Phase 1 — Read (targeted)

- Read **only** the chosen pages, at most 3 loaded at once (JIT). This is the sole
  full-page read the query performs — never read a page that routing did not pick.
- Follow `[[cross-references]]` from a chosen page only when the question is not yet
  answerable, and count each followed page against the same ≤ 3-at-once budget.

### Phase 1b — Log the access

For every page **read in full** in Phase 1, append one line to
`Reference/Access-Log` in the exact format from
[`access-log.md`](../wiki-standards/references/access-log.md)
(`- <ISO-date> -- [[NS/Page]] -- query -- matched: "<reason>"`). Log only
full-page reads, never the Stage-1 hub-index reads. Do not restate the format here
or invent a variant — the append is append-only, newest at bottom, and rides along
with the next prune/lint/ingest commit rather than its own commit.

### Phase 2 — Synthesize (cited)

- Answer the question from the pages read, citing each source page by its
  `[[NS/Page]]` name so the answer is traceable.
- If the pages disagree, surface the contradiction rather than silently picking one;
  a query is also a contradiction detector.
- Optional write-back: if the query surfaced a new fact, a resolved contradiction,
  or a missing cross-reference, that is an ingest, not a query — hand it to
  [`wiki-ingest`](../wiki-ingest/SKILL.md) (append-only, never overwrite). Do not
  edit page content from this skill beyond the access-log append and any routing-line
  re-promotion below.

## L3 grep fallback and re-promote

When routing yields nothing useful — namespace unclear, hub index missing or empty,
or no routing line matches — fall back to a plain grep across all pages and take the
top 3–5, then resume at Phase 1. This is the slow backing-store scan: the exception,
not the default. It is also how demoted pages stay reachable — the preservation
invariant is stated once in [`wiki-standards`](../wiki-standards/SKILL.md).

**Re-promote on hit:** if the fallback hits a page whose routing line sits in a hub's
`### Archive` (`archived::` set), move that line back into the hub's `### Index` and
drop the `archived::` property — a re-hit re-promotes the page. This is the only
routing edit this skill makes, per
[`hub-index-routing.md`](../wiki-standards/references/hub-index-routing.md).
