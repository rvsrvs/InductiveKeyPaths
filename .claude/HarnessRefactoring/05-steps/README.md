# Steps — the two tracks

*Plan §6, one page per step. Replaces the single `05-migration-sequence.md`.*
Up: [Map](../README.md)

Every page carries the same five lines: **precondition · action · done when · back out by · size**.
"Done when" is always a command that exits 0, so a step is never finished by feeling finished.

**Conventions used in every "done when" block:** `$REPO` is the InductiveKeyPath worktree you are
working in (`export REPO=$(git rev-parse --show-toplevel)` once per shell), and `$HR_WORK` is the
working directory *outside* that repo where the two pack repos, the census scratch dir, the sample
project and the driver's state live (`export HR_WORK=~/Development/harness-work`, or wherever you
choose — [autonomous-run](autonomous-run.md) fixes it once in an env file). The AST census is run as

```bash
# the census (once per machine: mkdir -p $HR_WORK/census && cd $HR_WORK/census && npm i acorn acorn-walk)
cd $HR_WORK/census && cp "$REPO/.claude/scripts/workflow-census.mjs" . \
  && node workflow-census.mjs "$REPO/.claude/workflows" > census.txt
```

— it is not vendored, ESM resolves imports relative to the script's own location, and it takes the
workflow directory as its only argument (defaulting to `../workflows` next to itself). Its
`per-file eviction status` block prints one `name regex=N det=M` row per workflow, which is what the
track-A steps grep.

**Running it unattended:** [autonomous-run.md](autonomous-run.md) fixes one linear order across both
tracks, decides every "your call", and [driver/](driver/README.md) runs one headless session per step,
stopping to ask you (via `AskUserQuestion` in the session you launch it from) only where a page needs
your decision or your eyes.

## Why two tracks

**A / H / I / J are the workflow-spec track** and need no repo surgery; **B / C / D / E / F / G are
the packaging track**. They share exactly one join, marked below.

Track A is where the behaviour change lives ([F2](../02-findings/02-divergent-hand-ports.md)).
Track B is structure, and delivers nothing observable until it is finished. If you only have a week,
spend it on track A.

```mermaid
graph TD
  subgraph TA["Track A — workflow spec (no repo surgery)"]
    A0["A0 · Freeze the grammar"]
    A1["A1 · Pilot: evict issue-compliance-check"]
    A2["A2 · JSON Schema + spec-gate.sh"]
    A3["A3 · Write the emitters"]
    A4["A4 · Migrate the other 12 workflows"]
    A5["A5 · Evict the remaining deterministic logic"]
    A0 --> A1 --> A2 --> A3 --> A4 --> A5
  end
  subgraph TB["Track B — packaging"]
    B0["B0 · Build + install cc-harness exec"]
    B1["B1 · Break the 9 cross-pack edges"]
    B2["B2 · Fix relocatability"]
    B3["B3 · Declare axes + rename sweep"]
    B4["B4 · Repos + marketplace"]
    B5["B5 · Prove the loop"]
    B6["B6 · cc-harness doctor + pack split + sync"]
    B7["B7 · Extract core"]
    B8["B8 · Migrate hooks"]
    B9["B9 · Extract knowledge"]
    B10["B10 · Extract standards, vcs, swift, meta, plan-lifecycle"]
    B11["B11 · Fork + harden the vendor tier"]
    B12["B12 · Split commands"]
    B13["B13 · Collapse families"]
    B14["B14 · Archetypes"]
    B0 --> B1 --> B2 --> B3 --> B4 --> B5 --> B6 --> B7 --> B8 --> B9 --> B10 --> B11 --> B12 --> B13 --> B14
  end
  A3 -.->|"the only join:<br/>wiki-audit must emit<br/>before knowledge extracts"| B9
```

## Track A — the workflow spec

| Step | Title | Size | Delivers |
|---|---|---|---|
| [A0](a0-freeze-grammar.md) | Freeze the primitive set and the expression grammar | half a day | the closed production list [Rec H](../03-recommendations/H-spec-format-and-grammar.md) promises |
| [A1](a1-pilot-eviction.md) | Pilot: evict `issue-compliance-check`, in place | ~1 day | closes a live defect |
| [A2](a2-schema-and-gate.md) | JSON Schema, `WorkflowSpec` skeleton, `spec-gate.sh` | 2–3 days | four feedback channels |
| [A3](a3-emitters.md) | Write `emitters/claude.sh` and `emitters/grok.sh` | 3–5 days | **the plan's thesis** |
| [A4](a4-migrate-workflows.md) | Migrate the other 12 workflows; retire the parity gate | 1–2 weeks | one source, N dialects |
| [A5](a5-evict-remaining.md) | Evict the remaining deterministic logic (154 member-call sites, 20 regex literals corpus-wide) | 2–3 weeks | interleaves with B9/B10 |

## Track B — packaging

| Step | Title | Size | Blocking? |
|---|---|---|---|
| [B0](b0-harness-exec.md) | Build **and install** `cc-harness exec` | 2–3 days | **everything** |
| [B1](b1-break-edges.md) | Break the nine cross-pack edges | 1–2 days | makes the DAG true |
| [B2](b2-relocatability.md) | Fix relocatability | 2–3 days | |
| [B3](b3-frontmatter-axes.md) | Declare `tier`/`pack`/`invocation`; rename sweep | 1–2 days | |
| [B4](b4-repos-and-marketplace.md) | Create both repos and the marketplace | half a day | |
| [B5](b5-prove-the-loop.md) | Prove the loop with two throwaway packs | half a day | **de-risks B7–B10** |
| [B6](b6-doctor-and-split.md) | `cc-harness doctor` + `cc-harness pack split` + `cc-harness sync` | 3–5 days | B8/B9 call `sync` |
| [B7](b7-extract-core.md) | Extract `core`, pinned by `ref` + `sha` | 1–2 days | |
| [B8](b8-migrate-hooks.md) | Migrate the 8 hook handlers, the 2 git hooks, and the executable index | 2–3 days | |
| [B9](b9-extract-knowledge.md) | Extract `knowledge` | 1 day | joins track A |
| [B10](b10-extract-remaining-packs.md) | Extract `standards`, `vcs`, `swift`, `meta`, `plan-lifecycle` | 1 week | |
| [B11](b11-vendor-tier.md) | Fork and harden the 20 `pfw-*` skills | 1 week | |
| [B12](b12-split-commands.md) | Split commands out of skills, per pack | 2–3 days | |
| [B13](b13-collapse-families.md) | Collapse families | 2–3 days | |
| [B14](b14-archetypes.md) | Retarget `portable-pack`; write archetypes | 3–5 days | |

## Provenance — the old fifteen

| Old step | Now |
|---|---|
| 0 pilot | [A1](a1-pilot-eviction.md) |
| 1 break edges **+ build `cc-harness exec`** | split into [B0](b0-harness-exec.md) and [B1](b1-break-edges.md) |
| 2 relocatability | [B2](b2-relocatability.md) |
| 3 declare axes | [B3](b3-frontmatter-axes.md) |
| 4 repos + marketplace | [B4](b4-repos-and-marketplace.md) |
| 5 prove the loop | [B5](b5-prove-the-loop.md) |
| 6 doctor, split | [B6](b6-doctor-and-split.md) |
| 7 extract core | [B7](b7-extract-core.md) |
| 8 hooks | [B8](b8-migrate-hooks.md) |
| 9 extract knowledge | [B9](b9-extract-knowledge.md) |
| 10 extract the rest | [B10](b10-extract-remaining-packs.md) |
| 11 evict deterministic logic | [A5](a5-evict-remaining.md) — track A |
| 12 split commands | [B12](b12-split-commands.md) |
| 13 collapse families | [B13](b13-collapse-families.md) |
| 14 archetypes | [B14](b14-archetypes.md) |
| — | **new:** [A0](a0-freeze-grammar.md), [A2](a2-schema-and-gate.md), [A3](a3-emitters.md), [A4](a4-migrate-workflows.md), [B0](b0-harness-exec.md), [B11](b11-vendor-tier.md) |
