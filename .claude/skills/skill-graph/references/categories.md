# Skill Categories

Canonical groupings for the skill-graph diagram. Each skill belongs to exactly one category.
When a new skill is added, assign it to the closest existing category — do not add new categories.

## Local skill graphs

`skill-review` saves a focused graph for each reviewed skill at
`.claude/skills/SKILL/graph.{mmd,md,png}`. Staleness is checked by
`scripts/graph-stale.sh SKILL`; regenerate with
`scripts/generate-focus-graph.sh SKILL` (BFS + Mermaid + mmdc — no agent hand-roll).

## plan — Plan Lifecycle

Skills that operate on an entire PlanN.md document.

| Skill | Notes |
|---|---|
| plan-brainstorm | Ideation before plan creation |
| plan-create | Draft a new plan document |
| plan-review | Evaluate a plan before implementation |
| plan-implement | Run all remaining phases of a plan unattended |
| plan-lifecycle | Detect plan state and route to the matching sub-skill |
| plan-archive | Archive a completed plan |

## phase — Phase Lifecycle

Skills that operate on a single phase of a plan.

| Skill | Notes |
|---|---|
| phase-implement | Implement one phase end-to-end |
| phase-review | Verify a committed phase against the plan |
| phase-ledger | Read and write the phase completion ledger |

## gitpr — Git / PR

Skills that interact with git or GitHub.

| Skill | Notes |
|---|---|
| git-commit | Stage, pre-flight, and commit |
| git-push | Push branch to origin with divergence check |
| git-worktree | Create and manage git worktrees |
| gh-pr-create | Open a pull request |
| gh-pr-review | Check CI status and code quality before merge |
| gh-pr-merge | Squash-merge a PR and tag if plan-final |
| land-branch | Push, create PR, review, and merge in a single pipeline |

## review — Verification

Skills that analyse code, documentation, or design for correctness.

| Skill | Notes |
|---|---|
| code-review | Dispatch multi-dimension code review to a fresh agent |
| verify | Fan-out verification diamond: code-review, vision-consistency-review, phase-review |
| law-verify | Verify optic laws (lens, prism, algebra) |
| route-verify | Verify route/state-transition contracts against fixtures |
| vision-consistency-review | Check implementation against Vision.md |
| package-standards-review | Audit Package.swift for project standards |
| script-review | Review shell scripts for correctness |
| markdown-review | Review markdown docs for structure and prose |
| coding-standards | Surface Swift coding style rules and exceptions |

## orch — Orchestration

Skills that coordinate multi-agent or multi-step workflows.

| Skill | Notes |
|---|---|
| scout | Scout pattern — distil context before parallel agents |
| parallel-agents | Fan out independent agents for breadth coverage |
| for-each | Loop a subagent over a list of items with checkpointing |
| skill-creator | Create/improve skills; owns the four quality dimensions (trade-offs) |
| skill-review | Gate enforceable skill rules (not the four trade-off dimensions) |
| skill-graph | Generate and render the skill invocation graph |
| workflow-create | Author a new .claude/workflows/*.js script |
| workflow-review | Audit a workflow script for conformance |
| workflow-promote | Promote a graphy skill into a workflow (wrap model) |
| script-extract | Extract a deterministic step-flow out of a skill into a script (dual of workflow-promote) |

## util — Utilities

Stand-alone helper skills not tied to the plan/phase lifecycle.

| Skill | Notes |
|---|---|
| mermaid-diagram | Generate and render Mermaid diagrams |
| inductive-keypath | Project-specific optics reference |
| context-review | Audit CLAUDE.md, skills, and hooks for staleness |
| log-bug | File a git-bug issue |
| obsidian-cli | Query the Obsidian vault via CLI |
| obsidian-defuddle | Extract clean content from Obsidian markdown |
| obsidian-markdown | Convert content to Obsidian-flavoured markdown |
| wiki-standards | Wiki page schema and format substrate |
| wiki-ingest | Ingest a URL/file/note into the wiki; batch import |
| wiki-query | Answer a question from wiki knowledge via hub-index routing |
| wiki-lint | Lint, prune, or health-check the wiki |
| wiki-maintenance | Publish/push the wiki to GitHub; sync root slugs |
| swift-testing-pro | Swift Testing framework patterns and best practices |
| swift-ownership-expert | Swift ownership, lifetimes, and region-scoped APIs |
| learning-capture | Record a correction or lesson for later sessions |
| x-reader | Fetch and return the content of an X post or article |
