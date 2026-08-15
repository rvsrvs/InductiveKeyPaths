# B — Runtime-neutral pack repos

*Plan §4.2.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F4 — six clusters](../02-findings/04-six-clusters.md) ·
[F5 — shared-script layer](../02-findings/05-shared-script-layer.md) ·
[F8 — third-party skills](../02-findings/08-third-party-skills.md)

| Pack | Tier | Skills | Workflows | Depends on |
|---|---|---|---|---|
| `core` | core | 8 | 0 | — |
| `meta` | meta | 12 | 4 | core |
| `vcs` | pack | 7 | 0 | core |
| `plan-lifecycle` | pack | 15 | 8 | core, vcs |
| `swift` | pack | 13 | 0 | core |
| `knowledge` | pack | 12 | 1 | core, vcs |
| `vendor` | vendor | 20 (pfw) | 0 | — |
| *project-local* | project | 3 | 0 | all |
| *deferred* | — | 1 (`xcode-build-expert`) | 0 | — |

**Reading the table:** the rows above sum to **91**, and the total is still **71**. `vendor`'s 20
`pfw-*` skills live in `~/.claude/skills/pfw-*` as symlinks and were never among the 71 —
8 + 12 + 7 + 15 + 13 + 12 + 3 + 1 = 71 ✓. Workflows 13 ✓. (The first draft's table summed to 69;
[C4](../audit/03-corrected-facts.md#c4--the-pack-table-was-short-two-skills) found the two missing
skills, and rev 4 made the vendor arithmetic explicit.) Full assignment:

| Pack | Skills |
|---|---|
| `core` | bash-length · for-each · parallel-agents · route-verify · scout · script-extract · script-review · verify |
| `meta` | context-review · learning-capture · portable-pack · session-audit · session-refine · skill-creator · skill-graph · skill-optimize · skill-review · workflow-create · workflow-promote · workflow-review |
| `vcs` | gh-pr-create · gh-pr-merge · gh-pr-review · git-commit · git-push · git-worktree · land-branch |
| `plan-lifecycle` | issue-create · issue-fix · issue-fix-sweep · issue-review · issue-triage · phase-implement · phase-ledger · phase-review · pipeline-map · plan-archive · plan-brainstorm · plan-create · plan-implement · plan-lifecycle · plan-review |
| `swift` | code-review · coding-standards · package-standards-review · project-add · project-create · project-distribute · project-review · swift-compiler-expert · swift-macro-expert · swift-ownership-expert · swift-project-rules · swift-syntax-expert · swift-testing-pro |
| `knowledge` | markdown-review · mermaid-diagram · obsidian-cli · obsidian-defuddle · obsidian-markdown · wiki-audit · wiki-ingest · wiki-lint · wiki-maintenance · wiki-query · wiki-standards · x-reader |
| *project-local* | inductive-keypath · law-verify · vision-consistency-review — stay in `.claude/`, never extracted |
| *deferred* | xcode-build-expert — not ported; expected to be subsumed by Xcode's built-in MCP services |

Only three skills are genuinely project-bound (they name InductiveKeyPath or optics); the earlier
count of 5 swept in `package-standards-review` and `x-reader`, which reference neither.

`core` — the pack everything depends on — carries no workflow obligation.

**Declare this graph natively.** The `Depends on` column goes into each pack's `plugin.json` as
`"dependencies": ["core@rvs-harness", …]` — a real, validated field, not the `requires:` convention
the first draft invented ([§8](../08-native-mechanisms.md)).

## Cross-pack workflow callers

**Every workflow has one owning pack, but callers cross packs.** The earlier claim "no workflow
straddles a pack" is false:

| Workflow | Owner | Cross-pack callers |
|---|---|---|
| `plan-implement` | plan-lifecycle | `gh-pr-create` (vcs), `script-review` (core), `skill-graph`/`workflow-create`/`workflow-promote`/`workflow-review` (meta) |
| `skill-review` | meta | `git-commit` (vcs), `plan-review` (plan-lifecycle), `script-extract`/`script-review` (core) |
| `issue-fix` | plan-lifecycle | `session-audit`, `skill-creator` (meta) |

Same resolution problem as [§3.10](../02-findings/10-plugin-root-insufficient.md), one layer up —
cross-pack workflow dispatch also goes through `harness exec`, which fails loudly when the owning
pack is not installed rather than silently falling back to ad-hoc subagents.

## The target graph

```mermaid
graph TD
  core["core<br/>bash · md · fan-out<br/>own repo, semver"]
  meta["meta<br/>skill/workflow/session"]
  vcs["vcs<br/>git · gh-pr"]
  plan["plan-lifecycle<br/>plan · phase · issue"]
  swift["swift<br/>experts · project-* · xcode"]
  know["knowledge<br/>wiki · obsidian"]
  vend["vendor<br/>pfw, forked + hardened"]
  proj["your-project<br/>local skills only"]

  core --> meta
  core --> vcs
  core --> know
  core --> swift
  core --> plan
  vcs --> plan
  vcs --> know
  meta -.-> proj
  plan -.-> proj
  swift -.-> proj
  know -.-> proj
  vend -.-> proj
```

This is the **target** graph. The tree does not have it yet:
[§3.9](../02-findings/09-not-a-dag.md) records nine cross-pack edges, including `core → meta` and
`core → plan-lifecycle`, which invert it, and three cycles. Making the graph above true is
prerequisite work, not a description — it is why the
[steps](../05-steps/README.md) gains a step before any extraction happens.

## Delivery: plugins for Claude, sync for Grok

**Delivery is split** — plugins deliver the Claude half; a sync command materialises the Grok half.
`portable-pack`'s deploy machinery (manifest walk, write-scope fence, provenance stamp, 2 bats
suites) is **retargeted, not retired** — it becomes `harness sync --grok`.

Sync writes pack-owned content into a consuming repo, which is the re-vendoring
[§4.6](F-git-mechanics.md) forbids for packs. Three rules keep it honest:

1. **Provenance stamp.** Every generated `.rhai` carries a header naming its source pack and version.
2. **Drift detection.** `harness doctor --sync-drift` fails when the installed pack version differs
   from the stamp — otherwise a pack upgrade silently leaves every project's Grok half stale, and the
   parity gate keeps reporting green against last month's workflows.
3. **`.grok/workflows/` is gitignored.** The pack stays the single source of truth; a fresh clone
   runs `harness sync --grok`. (If Grok Build must work on a clone with no harness installed, commit
   it instead and accept per-project vendored copies — but then rule 2 is the only thing standing
   between you and silent divergence, so it is not optional.)

## Vendor tier

**Vendor tier** for third-party skills:

```text
packs/vendor/pfw-spm/
  upstream.lock        # source URL + commit — what was forked, and when
  SKILL.md             # the fork — freely edited
  scripts/             # the hardening: prose rules promoted to toolcalls
  hardening/NOTES.md   # what changed vs upstream, and why
```

---

**Leads to:** [Rec F — git mechanics](F-git-mechanics.md) ·
[Rec G — repo + marketplace topology](G-repo-and-marketplace-topology.md) ·
[Steps B7, B9, B10](../05-steps/README.md)
**Audit:** [C4 — table was short two skills](../audit/03-corrected-facts.md#c4--the-pack-table-was-short-two-skills) ·
[C5 — "no workflow straddles a pack" is false](../audit/03-corrected-facts.md#c5--no-workflow-straddles-a-pack-is-false) ·
[H3 — Grok delivery re-vendors](../audit/02-design-holes.md#h3--grok-delivery-re-vendors-pack-content-per-project)
