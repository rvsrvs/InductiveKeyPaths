# B — Runtime-neutral pack repos

*Plan §4.2.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F4 — six clusters](../02-findings/04-six-clusters.md) ·
[F5 — shared-script layer](../02-findings/05-shared-script-layer.md) ·
[F8 — third-party skills](../02-findings/08-third-party-skills.md)

| Pack | Tier | Skills | Workflows | Depends on |
|---|---|---|---|---|
| `core` | core | 8 | 0 | — |
| `standards` | pack | 1 | 0 | core |
| `meta` | meta | 12 | **5** | core, standards |
| `vcs` | pack | 7 | 0 | core, standards |
| `plan-lifecycle` | pack | 15 | **7** | core, standards, vcs |
| `swift` | pack | 12 | 0 | core, standards |
| `knowledge` | pack | 12 | 1 | core, standards, vcs |
| `vendor` | vendor | 20 (pfw) | 0 | — |
| *project-local* | project | 3 | 0 | all |
| *deferred* | — | 1 (`xcode-build-expert`) | 0 | — |

**Reading the table:** the rows sum to **91**, and the skill total is still **71**. `vendor`'s 20
`pfw-*` live in `~/.claude/skills/pfw-*` as symlinks and are outside the 71 —
8 + 1 + 12 + 7 + 15 + 12 + 12 + 3 + 1 = 71 ✓. Workflows 5 + 7 + 1 = 13 ✓ (the per-owner list is
in [§9.4](../09-target-state.md#94-harness--the-monorepo); an earlier draft said 8 and 4, which
the tree does not support). The `Depends on` column is the target graph below, row by row — every
pack except `core` and `vendor` depends on `standards`, because 27 skills spanning every pack read
`coding-standards`. Full assignment:

| Pack | Skills |
|---|---|
| `core` | bash-length · for-each · parallel-agents · route-verify · scout · script-extract · script-review · verify |
| `meta` | context-review · learning-capture · portable-pack · session-audit · session-refine · skill-creator · skill-graph · skill-optimize · skill-review · workflow-create · workflow-promote · workflow-review |
| `vcs` | gh-pr-create · gh-pr-merge · gh-pr-review · git-commit · git-push · git-worktree · land-branch |
| `plan-lifecycle` | issue-create · issue-fix · issue-fix-sweep · issue-review · issue-triage · phase-implement · phase-ledger · phase-review · pipeline-map · plan-archive · plan-brainstorm · plan-create · plan-implement · plan-lifecycle · plan-review |
| `standards` | coding-standards — see [below](#standards--the-cross-cutting-pack) |
| `swift` | code-review · package-standards-review · project-add · project-create · project-distribute · project-review · swift-compiler-expert · swift-macro-expert · swift-ownership-expert · swift-project-rules · swift-syntax-expert · swift-testing-pro |
| `knowledge` | markdown-review · mermaid-diagram · obsidian-cli · obsidian-defuddle · obsidian-markdown · wiki-audit · wiki-ingest · wiki-lint · wiki-maintenance · wiki-query · wiki-standards · x-reader |
| *project-local* | inductive-keypath · law-verify · vision-consistency-review — stay in `.claude/`, never extracted |
| *deferred* | xcode-build-expert — not ported; expected to be subsumed by Xcode's built-in MCP services |

Only three skills are genuinely project-bound — they name InductiveKeyPath or optics.
`package-standards-review` and `x-reader` reference neither and are not among them.

## `standards` — the cross-cutting pack

`coding-standards` looks like a `swift` skill and is not one.

**It is not Swift-specific.** `references/` already holds five subtrees, only one of which is Swift:
`swift` (42 files / 5,238 lines), `bash` (2 / 635), `context` (3 / 304), `workflow` (2 / 234),
`governance` (5 / 70). The intent is to add js/ts, rhai and md.

**Its fan-in is 27 skills, spanning every pack** — `core` (`verify`, `route-verify`, `for-each`,
`script-extract`, `script-review`), `vcs` (`git-commit`), `meta` (5), `plan-lifecycle` (4), `swift`
(7), and project-local (`law-verify`). Putting it in `swift` would make **`core → swift`** an
inversion with a fan-in larger than anything [F9](../02-findings/09-not-a-dag.md) found.

So `standards` owns the **whole** `references/` hierarchy — Swift included — plus the skill,
`resolve-coding-standard.sh`, `check-coding-standards-index.sh`, and the
`block-scripting-language-policy.sh` hook that enforces
[§10](../10-language-policy.md). Everything depends on `standards`; `standards` depends only on
`core`. Adding a language is then a subtree, with **zero** new cross-pack edges — which was the
whole point.

`check-coding-standards-index.sh` belongs here rather than in `knowledge` for the same reason: a pack
that owns a hierarchy should own the check on it, and that is what keeps the edge count at zero.

`core` — the pack everything depends on — carries no workflow obligation.

**Declare this graph natively.** The `Depends on` column goes into each pack's `plugin.json` as
`"dependencies": ["core@cc-harness", …]` — a real, validated field, not the `requires:` convention
the first draft invented ([§8](../08-native-mechanisms.md)).

## Cross-pack workflow callers

**Every workflow has one owning pack, but callers cross packs:**

| Workflow | Owner | Cross-pack callers |
|---|---|---|
| `plan-implement` | plan-lifecycle | `gh-pr-create` (vcs), `script-review` (core), `skill-graph`/`workflow-create`/`workflow-promote`/`workflow-review` (meta) |
| `skill-review` | meta | `git-commit` (vcs), `plan-review` (plan-lifecycle), `script-extract`/`script-review` (core) |
| `issue-fix` | plan-lifecycle | `session-audit`, `skill-creator` (meta) |

Same resolution problem as [§3.10](../02-findings/10-plugin-root-insufficient.md), one layer up —
cross-pack workflow dispatch also goes through `cc-harness exec`, which fails loudly when the owning
pack is not installed rather than silently falling back to ad-hoc subagents.

## The target graph

```mermaid
graph TD
  core["core<br/>bash · md · fan-out<br/>own repo, semver"]
  meta["meta<br/>skill/workflow/session"]
  vcs["vcs<br/>git · gh-pr"]
  plan["plan-lifecycle<br/>plan · phase · issue"]
  std["standards<br/>coding-standards<br/>bash · swift · md · rhai · js"]
  swift["swift<br/>experts · project-*"]
  know["knowledge<br/>wiki · obsidian"]
  vend["vendor<br/>pfw, forked + hardened"]
  proj["your-project<br/>local skills only"]

  core --> std
  std --> meta
  std --> vcs
  std --> plan
  std --> swift
  std --> know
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

**Plugins deliver almost everything, to both hosts.** Skills, commands, agents and hooks are pack
components that Claude Code and Grok Build each install natively from the same pack and the same
marketplace index ([§9.1](../09-target-state.md#91-one-pack-both-hosts)). Scripts ride along inside
the pack and are reached by `cc-harness exec`. **On the Claude side, so do workflows:** the pack ships
its generated `.js` in `workflows/` and Claude Code loads them as `/<pack>:<name>`
([§8](../08-native-mechanisms.md)) — no sync, no project-tree write.

**`cc-harness sync` covers what plugins cannot: Grok workflows, rules, the executable index, and git
hooks.** `portable-pack`'s deploy machinery (manifest walk, write-scope fence, provenance stamp,
2 bats suites) is **retargeted, not retired** — it becomes that sync, and it is built in
[B6](../05-steps/b6-doctor-and-split.md) because [B8](../05-steps/b8-migrate-hooks.md) and
[B9](../05-steps/b9-extract-knowledge.md) already need it.

Grok workflows go to `~/.grok/workflows/` for a user-scope pack, `<repo>/.grok/workflows/` for a
project-scope pack ("Grok follows Claude", [§5.1](../04-decisions.md#51-settled)). The user scope
runs once per machine rather than writing pack-owned content into every consuming repo — which is
what keeps it clear of the re-vendoring [§4.6](F-git-mechanics.md) forbids. Two rules keep it honest:

1. **Provenance stamp.** Every generated `.rhai` carries a header naming its source pack and version.
2. **Drift detection.** `cc-harness doctor --sync-drift` fails when the installed pack version differs
   from the stamp — otherwise a pack upgrade silently leaves every project's Grok half stale, and the
   parity gate keeps reporting green against last month's workflows.
Synced files under project-scope `.grok/workflows/` are gitignored by pattern (the sync writes a
`.gitignore` listing exactly the files it owns); anything else in that directory is a genuine
per-project override and stays tracked. If Grok Build must work on a clone with no harness installed,
commit the generated workflows there instead and accept per-project vendored copies — but then rule 2
is the only thing standing between you and silent divergence, so it is not optional.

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
