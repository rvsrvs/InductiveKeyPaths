# Audit §3 — Corrected facts (C1–C6)

*REVIEW-FINDINGS §3.* Up: [Audit index](README.md) · [Map](../README.md)

## C1 — `complete` is not a primitive; the census was grep-derived

→ corrected table now lives in [Rec A](../03-recommendations/A-workflows-orchestrate.md)

AST pass over all 13 JS workflows (acorn, `ecmaVersion: latest`), counting `CallExpression` with an
`Identifier` callee and separating locally-declared functions from host primitives:

| Primitive | Plan said | Actual | Note |
|---|---|---|---|
| `phase` | all 13 | **41 calls**, 13/13 files | correct in spirit |
| `agent` | 70 | **69** | |
| `parallel` | 8 | **8**, 6 files | ✅ correct |
| `pipeline` | 4 | **4**, 3 files | ✅ correct |
| `log` | 114 | **114**, 12 files | ✅ correct |
| `complete` | all 13 | **0** | **does not exist**; terminal form is one top-level `return` per file (13/13) |
| `branch` | 101 | 104 `if` + 96 ternary = **200** | the 101 appears to be `if` only |
| `foreach` | 3 of 17 `for` | 2 `for` + 16 `for…of` = **18** | |
| `fragment` | 1 (`stopWithTriage`, 5 sites) | **9 local helpers, 18 call sites** across 4 files | much stronger case than stated |

Local helpers found: `stopWithTriage`×5, `keyOf`×3, `sqEscape`×3, `parseBugTsv`×2, `normalizeId`,
`cmpId`, `extractPriority`, `hasPriorityLabel`, `buildGroupTable`.

Deterministic work is also larger than reported. The plan's "**50** uses" is a *line* count produced
by its own `grep -c`; the true figures are **154** deterministic member-call sites
(`filter` 30, `join` 24, `map` 22, `slice` 19, `trim` 13, `replace` 13, `split` 9, `some` 6,
`startsWith` 5, `test` 4, `sort` 4, `find` 2, `reduce` 1, `includes` 1, `match` 1) and **20 regex
literals** across 5 files (`issue-triage` 8, `issue-fix` 7, `issue-compliance-check` 3,
`plan-implement` 1, `session-audit` 1) — against 0 of either in Rhai.

Census script: `.claude/scripts/workflow-census.mjs` (acorn + acorn-walk).

## C2 — §3.3's example was half wrong

→ [F3](../02-findings/03-portability-classifier.md)

`check-portability.sh` reports `project-create` as `SCOPE=portable FINDINGS=none`, not `project`.
`xcode-build-expert` → project ✓ and `inductive-keypath` → portable ✓. The argument stands; the
example did not.

## C3 — §3.5's fan-in table under-counts

→ corrected table now lives in [F5](../02-findings/05-shared-script-layer.md)

Counting distinct skill directories mentioning each script:

| Script | Plan said | Actual |
|---|---|---|
| `session-subagent-audit.sh` | 17 | 17 ✅ |
| `enforce-worktree-branch.sh` | 9 | 10 |
| `plan-bug-enumerate.sh` | 7 | 11 |
| `detect-agent-harness.sh` | 6 | 7 |
| `plan-tag-on-merge.sh` | 5 | 9 |

"37 skills reach into `.claude/scripts/*.sh`" → **49** SKILL.md files match a `scripts/<name>.sh`
reference; **44** use the `git rev-parse --show-toplevel` form. Command:

```bash
cd .claude/skills && grep -rlE '(\.claude/)?scripts/[a-z0-9-]+\.sh' */SKILL.md | wc -l
```

## C4 — The pack table was short two skills

→ full assignment now in [Rec B](../03-recommendations/B-pack-repos.md)

8+10+7+15+13+11+5 = 69, not 71. Full assignment derived and applied to §4.2.

## C5 — "No workflow straddles a pack" is false

→ [Rec B, cross-pack workflow callers](../03-recommendations/B-pack-repos.md#cross-pack-workflow-callers)

Each workflow has one owning pack, but callers cross boundaries: `plan-implement` is referenced by
`gh-pr-create` (vcs), `script-review` (core) and four `meta` skills; `skill-review` by `git-commit`
(vcs), `plan-review` (plan-lifecycle), `script-extract`/`script-review` (core); `issue-fix` by
`session-audit` and `skill-creator` (meta). Same resolution problem as
[H1](02-design-holes.md#h1--cross-pack-resource-resolution-has-no-mechanism-blocker), one layer up.

## C6 — One dead reference, and one false alarm I raised

→ [F9](../02-findings/09-not-a-dag.md) · [F11](../02-findings/11-executable-index.md)

- `skill-creator/SKILL.md` references `.claude/skills/skill-name`, which does not exist. Genuinely
  dangling.
- **`stop-review-sweep` is not dead — I was wrong to imply it.** There is no Stop hook (settings.json
  declares only PreToolUse ×3, SessionStart, PostToolUse), but the workflow is registered in the
  generated `.claude/scripts/INDEX.md` and injected into every session as `additionalContext` by the
  `surface-executable-index.sh` SessionStart hook. It carries `meta.whenToUse` precisely to be found
  that way. Chasing this down produced a finding larger than the question: see
  [H4](02-design-holes.md#h4--the-executable-index-does-not-survive-extraction-found-while-checking-c6).
