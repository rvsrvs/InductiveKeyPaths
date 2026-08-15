# Review record — HARNESS-REFACTOR-PLAN.md

**Reviewed:** 2026-08-15
**Method:** every quantitative claim re-derived against the live tree; JS workflow census redone
with an acorn AST pass rather than grep; plugin/marketplace schema claims checked against
`~/.claude/plugins/marketplaces/`.
**Outcome:** analysis largely sound; four design holes found, two of which invalidate the migration
sequence as written.

This file is the audit trail. Corrections have been applied to the plan itself.

---

## 1. Claims verified correct

Re-derived and confirmed unchanged:

| Claim | §  | Verified |
|---|---|---|
| 71 skills / 13 JS / 13 Rhai / 61 scripts / 44 libs / 240 `.sh` / 805 tracked | 2 | ✅ exact |
| 5 skills declare `portable:`; 19 document a `/name` signature | 2 | ✅ exact |
| 5 `.grok/rules/*.md` | 3.1 | ✅ exact |
| Parity gate compares only `meta.name`, `meta.description`, ordered phase titles | 3.2 | ✅ `check-workflow-parity.sh:86–108` |
| 0 deterministic ops across all 13 Rhai files | 3.2 | ✅ exact |
| JS/Rhai line counts for the 5 tabled workflows | 3.2 | ✅ all 10 figures exact |
| Every `SCOPE=project` verdict comes from `OWN_RESOURCE_TOPLEVEL_REF` | 3.3 | ✅ 42 project (all one finding) / 29 portable |
| 240 of 240 `.sh` hardcode `/opt/homebrew`; 829 total refs | 3.6 | ✅ 240 files; 240+438+151=829 |
| pfw: 20 skills, 4,767 prose lines, 0 executables, consumed as 20 symlinks | 3.8 | ✅ exact |
| `plugin.json` has no dependency field | 7.2 | ✅ across 40 installed manifests: only name/description/author/version/keywords/homepage |
| Three marketplace `source` forms; optional `renames` | 7.1 | ✅ all three plus `renames` found in `claude-plugins-official` |
| `git-filter-repo` is the right tool and is installed | 4.6 | ✅ `/opt/homebrew/bin/git-filter-repo` |
| bash 5 available | 3.6 | ✅ 5.3.15 |
| `session-subagent-audit.sh` fan-in = 17 | 3.5 | ✅ |

Reproduction: `ls -d skills/*/ | wc -l`, `check-workflow-parity.sh`, the §2 loop over
`check-portability.sh`, and `python3 -c "import json…"` over each installed `marketplace.json`.

---

## 2. Design holes

### H1 — Cross-pack resource resolution has no mechanism *(blocker)*

44 skills reach resources via `$(git rev-parse --show-toplevel)/.claude/…`. These split three ways,
and only the first two are fixed by `${CLAUDE_PLUGIN_ROOT}` (which resolves the *calling* pack's
root, not another pack's):

| Class | Fixed by `${CLAUDE_PLUGIN_ROOT}`? |
|---|---|
| own-resource (skill → its own `scripts/`) | yes — 9 skills already use `${CLAUDE_SKILL_DIR}` |
| cross-skill, same pack | yes |
| **cross-pack** | **no** |

`check-portability.sh` only ever detected the first class — hence the plan's assumption that step 1
is mechanical. Confirmed executable cross-pack calls:

```text
core/script-review     → meta/skill-review/scripts/check-portability.sh
core/script-extract    → meta/skill-review/scripts/decision-signals.sh
core/script-review     → plan-lifecycle/plan-archive/scripts/plan-index.sh
vcs/git-commit         → meta/skill-review/scripts/skill-signals.sh
knowledge/wiki-ingest  → vcs/git-commit/scripts/markdown-gate.sh
meta/workflow-review   → swift/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md
```

plus 8 skills calling `core`'s `enforce-worktree-branch.sh` and the dual-dispatch template's
`detect-agent-harness.sh` (adopted by 10 skills) through the same repo-relative form.

**Resolution adopted:** `core` installs a `harness` shim on PATH; every cross-pack call becomes
`harness exec <script> [args]`. Consequence: `harness` must exist before any extraction, so
`harness doctor` / `harness exec` move ahead of the `core` extraction in the sequence.

### H2 — The pack decomposition is not a DAG *(blocker)*

§4.2's diagram draws `core → {meta, vcs, swift, knowledge, plan}` and `vcs → plan`. Enumerating
every `.claude/skills/<name>` reference across all 71 SKILL.md files yields 25 cross-skill edges, of
which **9 cross pack boundaries** and three form cycles:

```text
core  → meta            (script-review, script-extract → skill-review)   ← inverts the stated DAG
core  → plan-lifecycle  (script-review → plan-archive)                   ← inverts the stated DAG
meta  → plan-lifecycle  (session-audit → issue-create)
plan  → meta            (plan-review → skill-review)                     ← cycle with the above
meta  → swift           (workflow-review → coding-standards; skill-review → code-review)
swift → plan-lifecycle  (swift-project-rules → phase-implement; code-review → issue-create)
plan  → swift           (phase-implement → swift-project-rules)          ← cycle with the above
vcs   → meta            (git-commit → skill-review)
know  → vcs             (wiki-ingest → git-commit)
```

`core → meta` and `core → plan-lifecycle` are the serious ones: `core` is defined as the substrate
everything else sits on, and it currently calls *out* to two packs above it. The single largest
cause is that `check-portability.sh` — the classifier the whole relocatability story runs on, and a
declared input to `harness doctor` — lives inside the `skill-review` skill, i.e. in `meta`.

**Resolution:** move `check-portability.sh`, `decision-signals.sh` and `skill-signals.sh` into
`core/scripts/` before extraction; break `core → plan-archive` by having `script-review` call
`harness exec plan-index` only when `plan-lifecycle` is installed, or by moving `plan-index.sh` to
core. The remaining 6 edges are legitimate upward calls and are satisfied by `harness exec`.

### H3 — Grok delivery re-vendors pack content per project

`harness sync --grok` writes pack-owned `.rhai` into each consuming repo, which is the same
re-vendoring §4.6 forbids for packs. Adopted mitigation: a provenance header stamping source pack +
version, a `harness doctor --sync-drift` check that fails when the installed pack version differs
from the stamp, and `.grok/workflows/` gitignored so the pack stays the only source of truth.

### H4 — The executable index does not survive extraction *(found while checking C6)*

`.claude/scripts/INDEX.md` is generated by `build-executable-index.sh` — a 76-entry catalog of every
shared `.claude/scripts/*.sh` and `.claude/workflows/*.js` — and loaded into every session by the
`surface-executable-index.sh` SessionStart hook. It is how an executable with no skill caller stays
reachable, and it is a **fourth invocation path** the `explicit`/`discovered`/`both` axis does not
model: discovered through a generated catalog injected at session start.

Extraction breaks all three of its moving parts: the scan roots (`.claude/scripts`,
`.claude/workflows`) cease to exist; the catalog must become relative to the *installed pack set*
rather than a tree walk, or it advertises tooling the project does not have; and the hook resolves
`${CLAUDE_PROJECT_DIR}` (with a `git rev-parse` fallback — itself an H1 violation) to locate a file
that, once the hook lives in `core/hooks/hooks.json`, will not be under `${CLAUDE_PLUGIN_ROOT}`.

**Resolution:** the index becomes a `harness sync` artifact emitted from the installed pack set;
`build-executable-index.sh` moves to `core` and takes the pack set as input instead of scanning.
Folded into §6 step 8 so the hook and its data source move together. Recorded as plan §3.11.

---

## 3. Corrected facts

### C1 — `complete` is not a primitive; the census was grep-derived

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

### C2 — §3.3's example was half wrong

`check-portability.sh` reports `project-create` as `SCOPE=portable FINDINGS=none`, not `project`.
`xcode-build-expert` → project ✓ and `inductive-keypath` → portable ✓. The argument stands; the
example did not.

### C3 — §3.5's fan-in table under-counts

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

### C4 — The pack table was short two skills

8+10+7+15+13+11+5 = 69, not 71. Full assignment derived and applied to §4.2.

### C5 — "No workflow straddles a pack" is false

Each workflow has one owning pack, but callers cross boundaries: `plan-implement` is referenced by
`gh-pr-create` (vcs), `script-review` (core) and four `meta` skills; `skill-review` by `git-commit`
(vcs), `plan-review` (plan-lifecycle), `script-extract`/`script-review` (core); `issue-fix` by
`session-audit` and `skill-creator` (meta). Same resolution problem as H1, one layer up.

### C6 — One dead reference, and one false alarm I raised

- `skill-creator/SKILL.md` references `.claude/skills/skill-name`, which does not exist. Genuinely
  dangling.
- **`stop-review-sweep` is not dead — I was wrong to imply it.** There is no Stop hook (settings.json
  declares only PreToolUse ×3, SessionStart, PostToolUse), but the workflow is registered in the
  generated `.claude/scripts/INDEX.md` and injected into every session as `additionalContext` by the
  `surface-executable-index.sh` SessionStart hook. It carries `meta.whenToUse` precisely to be found
  that way. Chasing this down produced a finding larger than the question: see §2/H4.

---

## 4. Gaps closed in the plan

| Gap | Fix applied |
|---|---|
| Hooks migration absent from §6 | New step; all 5 `settings.json` hooks (PreToolUse ×3, SessionStart, PostToolUse) move to `core/hooks/hooks.json`, `$CLAUDE_PROJECT_DIR` → `${CLAUDE_PLUGIN_ROOT}`, project declarations deleted in the same commit to avoid double-firing |
| `invocation:` axis unenforceable | Custom axes nest under the existing `metadata:` block; on command conversion they map to the real fields Claude Code reads — `disable-model-invocation`, `hide-from-slash-command-tool`, `argument-hint`, `allowed-tools` (all four observed in the shipped Anthropic marketplace) |
| Eviction stranded at step 9 | `issue-compliance-check` promoted to a step-0 pilot, in place, before any repo surgery |
| Step 4 proof too weak | Throwaway becomes **two** packs, B calling a script in A and registering a hook — exercises H1 and the hooks path |
| §7.1 `git-subdir` lacked `sha` | Added; every real-world entry pins both `ref` and `sha` |

---

## 5. Resolved in the follow-up interview

| Question | Decision |
|---|---|
| Cross-pack resolution (H1) | `harness exec` shim installed by `core` |
| Grok delivery (H3) | Sync + provenance stamp + `doctor --sync-drift`; `.grok/workflows/` gitignored |
| Hooks | All 5 into `core/hooks/hooks.json`; project declarations deleted in the same commit |
| Frontmatter axes | Nested under `metadata:`; emit native `disable-model-invocation` on conversion |
| Eviction sequencing | `issue-compliance-check` promoted to a step-0 pilot, in place |
| Spec origin | **Authored** — `*.workflow.toml` canonical; JS and Rhai both generated |
| bash lookup | Probe `/opt/homebrew` then `/usr/local`, then fail 78 — survives a stripped `PATH` |
| Rules ownership | `core` ships defaults, project appends; `harness sync` concatenates in that order |
| `stop-review-sweep` | Live via the executable index (C6/H4) |
| Spec expression grammar | Rhai-emittable, plus arithmetic and string concat; parsing stays in scripts |
| Spec authoring tooling | JSON Schema + taplo + `spec-gate.sh` + `harness workflow` subcommands |
| `invocation` derivation | Mechanical rule, ambiguous cases flagged rather than guessed |
| Xcode / ACP | **Confirmed** — Xcode supports ACP explicitly; free client, no shim |
| Spec runner location | In-fork for now; extraction to a `swift-workflow-spec` package left open |
| 16 residue skills | 13 `discovered`; `inductive-keypath`/`law-verify` out of scope; `xcode-build-expert` deferred |

### The `invocation` derivation, in full

Rule: documented `/name` signature or `argument-hint` → explicit; referenced by another skill →
discovered; both → both; neither → flag. Result: **25 discovered, 12 explicit, 8 both, 26 flagged**.
§4.4's existing family verdicts (`wiki-*`/`skill-*` explicit; `git-*`/`swift-*-expert` discovered)
resolve 10 of the flagged, leaving 16 for judgment. Of those, 13 came back `discovered` — the
residue skewed toward `core` primitives and domain experts, exactly the population nothing calls by
name and nobody types. The other 3 left scope: `inductive-keypath` and `law-verify` are too
project-specific to extract, and `xcode-build-expert` is deferred pending Xcode's built-in MCP
services.

**Final: 43 discovered · 17 explicit · 8 both · 3 out of scope = 71.**

Two consequences the decision carries, both recorded in plan §4.4:

- Deferring `xcode-build-expert` orphans two *prose* cross-references (`swift-macro-expert:33`,
  `swift-syntax-expert:30`). Nothing breaks at runtime, but `harness doctor`'s dangling-reference
  sweep will flag them permanently unless they are rewritten. Its own scripts have no external
  callers. `swift` drops 14 → 13.
- Out-of-scope ≠ untouched. `law-verify` and `vision-consistency-review` both reach
  `.claude/scripts/session-subagent-audit.sh` — a `core` script — through `git rev-parse
  --show-toplevel`. They still need the step-2 `harness exec` rewrite or they break when `core`
  leaves the repo.

## 6. Still open

Every design premise is now settled or confirmed. What remains is specification detail, not
uncertainty about whether the architecture works.

- **Primitive set read-through** — §4.1's table is AST-derived and correct, but wants one review
  before the spec language is frozen (plan §5.2 #1).
- **Index emit format** (H4). Mechanism agreed; the per-pack `whenToUse` merge order is unspecified
  (plan §5.2 #2).
