# Harness Refactor Plan — packs, workflow specs, and multi-runtime support

**Status:** design agreed, corrected after adversarial review, not started
**Last updated:** 2026-08-15 (rev 2)
**Subject:** reorganising `.claude/` + `.grok/` in InductiveKeyPath into reusable, versioned packs
**Audit trail:** `REVIEW-FINDINGS.md` — what was verified, what was wrong, and the commands used

---

## 0. How to use this document

This is a session-portable handoff. To resume in a new session, point Claude at this file and say
what you want to work on. Everything needed to reconstruct the design discussion is here:
source locations (§1), current-state facts with the commands that produced them (§2), findings
(§3), recommendations (§4), the decision matrix (§5), and the migration sequence (§6).

Reference schemas verified against live files are in §7. Terminology that caused confusion —
and the words that replaced it — is in §8.

**Ground rule carried from `~/.claude/CLAUDE.md`:** where this document conflicts with a skill's
prose, verify against the live toolchain and trust what the tool actually does.

---

## 1. Source locations

| What | Path |
|---|---|
| Claude harness (skills, scripts, workflows, hooks) | `/Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/slot3/.claude/` |
| Grok harness (Rhai workflow mirrors + rules) | `/Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/slot3/.grok/` |
| Dual-runtime contract (authoritative) | `.grok/workflows/README.md` |
| Portability classifier | `.claude/skills/skill-review/scripts/check-portability.sh` — **moves to `core/scripts/` in §6 step 1** |
| Parity gate (JS ↔ Rhai) | `.claude/scripts/check-workflow-parity.sh` |
| Runtime detector | `.claude/scripts/detect-agent-harness.sh` |
| Deploy machinery (to be retargeted) | `.claude/skills/portable-pack/scripts/deploy.sh` |
| Third-party vendored skills (symlink targets) | `~/.pfw/skills/` → symlinked from `~/.claude/skills/pfw-*` |
| QuillCode (own harness, future ACP agent) | `/Users/rvs/Development/QuillCode` |
| QuillCode ACP/provider plan | `/Users/rvs/Development/QuillCode/PLAN-local-model-repurpose.md` |
| Installed marketplaces (schema reference) | `~/.claude/plugins/marketplaces/` |
| Worked example of a workflow spec | see §7.5 — rebuild if lost, it is small |

---

## 2. Current state, with reproduction commands

| Measure | Count |
|---|---|
| Skills | 71 |
| JS workflows (`.claude/workflows/*.js`) | 13 |
| Rhai workflows (`.grok/workflows/*.rhai`) | 13 |
| Shared scripts (`.claude/scripts/*.sh`) | 61 |
| Script libs (`.claude/scripts/lib/`) | 44 |
| Total `.sh` files in tree | 240 |
| Tracked files under `.claude/` | 805 |
| Skills declaring `portable:` | 5 of 71 |
| Skills documenting a `/name <args>` signature | 19 of 71 |
| Third-party pfw skills | 20 (4,767 prose lines, 0 scripts) |
| Skills reaching resources via `$(git rev-parse --show-toplevel)` | 44 of 71 |
| Cross-skill references | 25 edges, **9 of them cross-pack** (§3.9) |
| Deterministic member-call sites in JS workflows | 154 |
| Regex literals in JS workflows / in Rhai | 20 / **0** |

All counts above re-derived 2026-08-15; see `REVIEW-FINDINGS.md` §1.

Re-derive any of these:

```bash
# skill / workflow / script inventory
cd /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/slot3/.claude
ls -d skills/*/ | wc -l; ls workflows/*.js | wc -l; ls scripts/*.sh | wc -l

# parity gate (expect: all 13 pairs agree)
/opt/homebrew/bin/bash scripts/check-workflow-parity.sh

# portability classification of every skill
for d in skills/*/; do skills/skill-review/scripts/check-portability.sh "$d"; done

# deterministic logic in JS workflows vs Rhai (the divergence, §3.2)
# NB: grep -c counts LINES, not occurrences — it undercounts. Use the AST census
# (.claude/scripts/workflow-census.mjs, acorn) for any number that feeds the spec design (§4.1).
grep -c 'test(\|\.match(\|\.split(\|\.filter(\|\.some(\|startsWith(' workflows/*.js
grep -c 'test(\|\.match(\|\.split(\|\.filter(\|starts_with(' ../.grok/workflows/*.rhai

# cross-pack coupling (§3.9) — the edge set that decides whether packs separate
cd skills
for f in */SKILL.md; do src="${f%/SKILL.md}"
  grep -ohE '\.claude/skills/[a-z0-9-]+' "$f" | sed 's|.*/||' | sort -u \
    | while read t; do [ "$t" != "$src" ] && echo "$src -> $t"; done
done | sort -u

# skills that are really commands (§3.7)
cd skills; for d in */; do n="${d%/}"; grep -qE "^\s*/$n( |$)" "$n/SKILL.md" && echo "$n"; done

# third-party determinism ratio
cd ~/.pfw/skills && wc -l */SKILL.md | tail -1 && find . -name '*.sh' -o -name '*.py' | wc -l
```

---

## 3. Findings

### 3.1 — This is a multi-runtime system

`.grok/` holds a complete Rhai mirror of the workflow set: 13 `.rhai` against 13 `.js`, matched by
`meta.name`. It has a written contract, a runtime detector, a dual-dispatch template adopted by 10
skills, a documented host-capability gap map, a bats source-contract suite, and an enforcing parity
gate that currently passes clean.

Three artifact classes, not one:

- **skills and scripts** — runtime-neutral
- **workflows** — dialect-paired (`.js` / `.rhai`)
- **rules** — runtime-specific (`CLAUDE.md` vs `.grok/rules/*.md`, 5 files)

**Constraint:** Claude Code plugins install skills, agents, commands, hooks and MCP servers. They
have no concept of `.grok/`, and Grok Build discovers workflows from `.grok/workflows/` at repo
root. A plugin-only architecture silently drops the Rhai half and breaks parity.

### 3.2 — The hand-ports have already diverged, and the gate cannot see it

`issue-compliance-check` is the clearest case. The JS evaluates compliance deterministically
(`/^Owner:/m.test(body)`, label-set membership) across 4 agent calls. The Rhai makes **1** agent
call and hands the whole rule to the model as English prose. Its header says why: `// no regex in Rhai`.

| Workflow | JS agents | Rhai agents | JS lines | Rhai lines |
|---|---|---|---|---|
| `plan-implement` | 11 | 3 | 400 | 68 |
| `issue-triage` | 11 | 2 | 520 | 170 |
| `stop-review-sweep` | 4 | 1 | 219 | 84 |
| `plan-review` | 3 | 1 | 378 | 219 |
| `issue-compliance-check` | 4 | 1 | 88 | 65 |

AST census (acorn, not grep): **154** deterministic member-call sites and **20 regex literals**
across the JS workflows; **0** of either across all 13 Rhai files. The parity gate reports all 13
green because it compares only `name`, `description` and phase titles
(`check-workflow-parity.sh:86–108`). *N implementations, zero assurance.*

Regex literals cluster exactly where the divergence hurts: `issue-triage` 8, `issue-fix` 7,
`issue-compliance-check` 3, `plan-implement` 1, `session-audit` 1.

### 3.3 — The portability classifier measures the wrong axis

`check-portability.sh` emits `SCOPE=portable|project`, but all 42 `project` verdicts across the 71
skills came from one finding: `OWN_RESOURCE_TOPLEVEL_REF` — a **path-hygiene** defect, not domain
coupling. It classifies `inductive-keypath` (the most project-bound skill in the tree) as *portable*,
and `xcode-build-expert` (maximally reusable) as *project*.

**Fix:** keep the script, rename its output to `RELOCATABLE=yes|no`, and declare domain scope
separately. Relocatability is derived; scope is declared.

**Second defect, worse:** the finding name is accurate — it detects *own-resource* refs only. It is
blind to the cross-skill and cross-pack refs that §3.9 shows are the actual extraction blocker. Any
plan that treats "classifier clean" as "safe to extract" is reading a green light off the wrong
instrument. `check-portability.sh` must also gain a `CROSS_PACK_REF` finding — and, since
`harness doctor` consumes it, the script itself must move from `skills/skill-review/scripts/` into
`core/scripts/` (see §3.9).

### 3.4 — Six clusters, not three

See §4.2 for the table. Key structural claim: **`plan-lifecycle` is a methodology, not a project** —
15 skills encoding git-bug + `PlanN.md` + phase-gate discipline, confirmed as shipping with every
new project.

### 3.5 — The shared-script layer is what makes splitting hard

**49** SKILL.md files reference a `scripts/<name>.sh`, and **44** do it through
`$(git rev-parse --show-toplevel)`. Most coupling is cohesive and splits with its cluster, but some
is genuinely cross-cutting:

| Script | Skills using it | Lands in |
|---|---|---|
| `session-subagent-audit.sh` | 17 | core |
| `plan-bug-enumerate.sh` | 11 | plan-lifecycle |
| `enforce-worktree-branch.sh` | 10 | core |
| `plan-tag-on-merge.sh` | 9 | plan-lifecycle |
| `detect-agent-harness.sh` | 7 | core |

```bash
cd .claude/skills && grep -rlE '(\.claude/)?scripts/[a-z0-9-]+\.sh' */SKILL.md | wc -l   # 49
grep -rl 'rev-parse --show-toplevel' */SKILL.md | wc -l                                  # 44
```

**A core pack is therefore mandatory** — roughly a dozen scripts plus `scripts/lib/` are the
substrate every other pack sits on. But mandatory is not sufficient: see §3.9 and §3.10 for why
`core` as currently drawn cannot be extracted at all without first breaking two inverted edges.

### 3.6 — One Homebrew prefix is hardcoded 829 times

Platform scope is settled (macOS + Homebrew assumed), so most of this finding is moot. What
survives: `/opt/homebrew` is the **Apple-silicon** prefix; Intel Macs use `/usr/local/bin/bash`.
240 of 240 `.sh` files hardcode it, plus 438 in-body and 151 in workflows/prose.

A bare `#!/usr/bin/env bash` is not enough: hooks and MCP servers can run with a reduced environment
whose `PATH` lacks `/opt/homebrew/bin`, and Apple's `/bin/bash` is 3.2. That would turn a working
guard into 240 scripts exiting 78 in exactly the context where they matter most. **Decision: probe
both Homebrew prefixes, then fail.**

```bash
#!/usr/bin/env bash
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
  for _b in /opt/homebrew/bin/bash /usr/local/bin/bash; do
    [[ -x $_b ]] && exec "$_b" "$0" "$@"
  done
  echo "requires bash 5+ (found $BASH_VERSION; no Homebrew bash on either prefix)" >&2
  exit 78
fi
```

Covers Apple silicon (`/opt/homebrew`) and Intel (`/usr/local`), works with a stripped `PATH`, and
still fails loudly when no bash 5 exists at all. Note the `exec` must forward `"$@"` or every script
silently loses its arguments on the re-exec path — the failure mode this replaces is loud, and that
one would not be. Do it before `core` is extracted, and add a `harness doctor` check that no `.sh`
carries a hardcoded interpreter path.

*Residual:* the QuillCode plan builds `quill-code` for Pi/aarch64. If a QuillCode agent ever runs
pack workflows **on** that Pi, the mechanism layer would need to be Linux-clean too.

### 3.7 — 19 skills are commands wearing a skill's clothes

They document a full slash signature (`/plan-implement <PLAN> [--end-phase N]`,
`/project-create macro MyMacro --platforms macos ios`) but only 2 use `argument-hint` or
`$ARGUMENTS`, so the other 17 parse arguments out of prose by hand.

### 3.8 — Third-party skills arrive under-engineered

All 20 `pfw-*` skills: **4,767 lines of prose, 0 executable files.** Every decision is made by the
model at inference time — the same defect as §3.2, arriving from outside. They are consumed as
**symlinks into `~/.pfw/skills/`**, so "modify for my own use" has nowhere to write.

### 3.9 — The packs are not a DAG *(found in review; changes §4.2 and §6)*

Enumerating every `.claude/skills/<name>` reference across all 71 SKILL.md files gives 25 cross-skill
edges. Nine cross pack boundaries, and three of those form cycles:

| Edge | Caller → callee | Kind |
|---|---|---|
| **core → meta** | `script-review`, `script-extract` → `skill-review/scripts/{check-portability,decision-signals}.sh` | **executable — inverts the stated DAG** |
| **core → plan-lifecycle** | `script-review` → `plan-archive/scripts/plan-index.sh` | **executable — inverts the stated DAG** |
| vcs → meta | `git-commit` → `skill-review/scripts/skill-signals.sh` | executable |
| knowledge → vcs | `wiki-ingest` → `git-commit/scripts/markdown-gate.sh` | executable |
| meta → swift | `workflow-review` → `coding-standards/references/workflow/…` | reference doc |
| meta → plan-lifecycle | `session-audit` → `issue-create` | prose |
| plan-lifecycle → meta | `plan-review` → `skill-review` | prose |
| plan-lifecycle → swift | `phase-implement` → `swift-project-rules` | prose |
| swift → plan-lifecycle | `swift-project-rules` → `phase-implement`; `code-review` → `issue-create` | prose |

`core → meta` and `core → plan-lifecycle` are the ones that matter. `core` is defined as the
substrate everything sits on, and it currently shells out to two packs *above* it. The single
biggest cause: `check-portability.sh` — the classifier the entire relocatability story runs on, and
a named input to `harness doctor` — lives inside the `skill-review` skill, i.e. in `meta`.

**Fix, before any extraction:** move `check-portability.sh`, `decision-signals.sh` and
`skill-signals.sh` into `core/scripts/`. Break `core → plan-archive` either by moving
`plan-index.sh` to core or by making `script-review` call it only when `plan-lifecycle` is
installed. The remaining six edges are legitimate upward or sibling calls and are satisfied by
§3.10's mechanism.

One dead reference surfaced in the same sweep: `skill-creator/SKILL.md` references
`.claude/skills/skill-name`, which does not exist. Fix or remove before extraction.

`stop-review-sweep` has zero *skill* callers and no Stop hook, but it is **not dead** — see §3.11.
It is reached through the generated executable index, which is a fourth invocation path the
`invocation:` taxonomy does not currently model.

### 3.10 — `${CLAUDE_PLUGIN_ROOT}` does not solve cross-pack refs *(found in review)*

44 skills resolve resources through `$(git rev-parse --show-toplevel)/.claude/…`. Those refs are
three classes, not one, and §6 step 1 silently assumed they were all the first:

| Class | Fixed by `${CLAUDE_PLUGIN_ROOT}`? |
|---|---|
| own-resource (skill → its own `scripts/`) | yes — 9 skills already use `${CLAUDE_SKILL_DIR}` |
| cross-skill, same pack | yes |
| **cross-pack** (§3.9; plus 10 skills on `enforce-worktree-branch.sh` and the dual-dispatch template's `detect-agent-harness.sh`) | **no** |

`${CLAUDE_PLUGIN_ROOT}` expands to the *calling* pack's cache directory. There is no documented
variable for another plugin's root, and installed packs land in a versioned cache path that must not
be hardcoded.

**Decision: `core` installs a `harness` shim on PATH.** Every cross-pack call becomes
`harness exec <script> [args]`, which resolves the owning pack from the installed set and fails
loudly with the missing pack's name when it isn't there. Consequences:

- `harness exec` and `harness doctor` must exist **before** `core` is extracted — this reorders §6.
- The dual-dispatch template in `.grok/workflows/README.md`, adopted by 10 skills, must be reissued:
  `HARNESS=$(harness exec detect-agent-harness --print)`.
- `harness doctor` gains a check that no artifact contains `rev-parse --show-toplevel`.

### 3.11 — The executable index is a whole-tree catalog, and extraction breaks it *(found in review)*

`.claude/scripts/INDEX.md` is a **generated** 76-entry catalog of every shared
`.claude/scripts/*.sh` and `.claude/workflows/*.js`, produced by `build-executable-index.sh` and
loaded into every session as `additionalContext` by the `surface-executable-index.sh` SessionStart
hook. It is the demand side of Skill Discovery Optimization for executables — the reason a workflow
with no skill caller is still reachable.

This is a **fourth invocation path** the §4.3 axis does not model: not explicit (you don't type it),
not discovered-by-description (it has no skill), but *discovered through a generated catalog
injected at session start*. `stop-review-sweep` is exactly this case, and it carries
`meta.whenToUse` specifically to be surfaced that way.

Extraction breaks it in three places at once:

1. **The scan roots vanish.** `build-executable-index.sh` walks `.claude/scripts/` and
   `.claude/workflows/`. After the split, scripts and workflows live in per-pack plugin caches.
2. **The catalog must become pack-set-relative.** A project enabling only `core` + `swift` must get
   an index of *those* entries — not 76 rows, most naming executables it does not have. A catalog
   advertising uninstalled tooling is worse than none.
3. **The hook's root breaks.** It resolves `${CLAUDE_PROJECT_DIR}` (with a `git rev-parse` fallback
   — itself a §3.10 violation) to find the index. Migrated into `core/hooks/hooks.json` per §6 step
   8, `${CLAUDE_PLUGIN_ROOT}` points at core's cache, where a project-specific index cannot live.

**Fix:** `harness doctor` gains index regeneration, or `harness sync` emits
`.claude/scripts/INDEX.md` from the installed pack set as it already will for `.grok/`. Either way
the index becomes a **sync artifact**, not a repo artifact, and `build-executable-index.sh` moves to
`core` and takes the pack set as input rather than scanning a tree. Add this to §6 step 8 — the
hook and its data source have to move together, or SessionStart silently surfaces nothing.

---

## 4. Recommendations

### 4.1 — A: Workflows orchestrate, scripts decide, dialects are generated

**Move 1 — evict deterministic logic from the workflow layer.**
Host languages differ enormously in *computation* (JS has regex, Rhai has none) but barely at all in
*orchestration*. So put nothing in the workflow layer but orchestration. Every field parse, regex and
rule moves to a **bash 5 script emitting JSON**.

> This is the `script-extract` skill's existing rule ("prose containing a deterministic step-flow
> should move into a script") applied one layer up.

**Move 2 — one workflow spec, per-host emitters.** See §7.5 for a worked example.

**Move 3 — QuillCode as reference implementation.** Since the QuillCode workflow surface is
greenfield and authorable, it runs specs natively and *defines* correct behaviour. This inverts the
capability problem: author to the **ceiling**, let weaker hosts degrade explicitly.

| Host | Role | Relationship to spec |
|---|---|---|
| QuillCode | reference implementation | Runs specs directly; full primitive set |
| Claude Code | emitted target | Rich host; most specs emit with no degradation |
| Grok Build | emitted target | `pipeline` → sequential, recorded in generated header |

**Bonus capability:** a runtime you control means specs become executable outside any agent harness.
Current workflow tests are source-contract only ("Not live agents"). `harness doctor` could actually
*run* a workflow against stub agents — the first real test surface the workflow layer would have.

#### The primitive set (AST census of all 13 workflows — `.claude/scripts/workflow-census.mjs`)

The earlier grep-derived census was wrong in one load-bearing way and drifted in several others; the
`Primitive set` row in §5.1 is demoted to open until this table is reviewed. Counts below are
`CallExpression` nodes with an `Identifier` callee, with locally-declared functions separated out.

| Primitive | Calls | Files | Notes |
|---|---|---|---|
| `log` | **114** | 12/13 | Most-used call in the corpus |
| `agent` | 69 | 13/13 | Schema must be **optional** (`impl`/`scout`/`triage` return free text) |
| `phase` | 41 | 13/13 | Recurs *inside* loops — labels, not a static sequence |
| `parallel` | 8 | 6/13 | Barrier |
| `pipeline` | 4 | 3/13 | No barrier |
| `branch` | 104 `if` + 96 ternary | 13/13 | Includes top-level mode dispatch (`issue-triage` is 2 workflows in 1 file) |
| `foreach` | 2 `for` + 16 `for…of` | — | Only 3 are order-load-bearing (store lock, commit ordering) |
| `return` | 13 top-level, 115 total | 13/13 | **The terminal form.** Exactly one top-level return per workflow |
| `script` | 0 | — | New; where the 154 evicted decision sites land |
| `fragment` | 9 helpers, **18 call sites** | 4/13 | See below |

**`complete` does not exist.** The previous table listed it as used by all 13; `complete(` occurs
**zero** times in the corpus. Workflows terminate with a single top-level `return {…}`. The spec
must model `return`, and the "terminal-from-loop" modifier is really *early return from a loop*.

**`fragment` is stronger than one caller, not weaker.** Nine locally-declared helpers are called 18
times across 4 files: `stopWithTriage`×5, `keyOf`×3, `sqEscape`×3, `parseBugTsv`×2, plus
`normalizeId`, `cmpId`, `extractPriority`, `hasPriorityLabel`, `buildGroupTable`. Note the split:
`stopWithTriage` is genuine orchestration (it builds a return *and* fires a triage workflow) and
wants `fragment`; the other eight are data transforms that **disappear into scripts** under Move 1.
So the open question in §5.2 resolves as: keep `fragment`, but expect exactly one survivor.

One **step modifier**, not a primitive:

- `on_null` — declared fallback when an agent returns nothing (19 `??` guard sites)

Of 18 loops corpus-wide, only 3 need `foreach`; the other 15 are data transforms that also
disappear into scripts.

### 4.2 — B: Runtime-neutral pack repos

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

Skills total 71 ✓ (the earlier table summed to 69), workflows 13 ✓. Full assignment:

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

**Every workflow has one owning pack, but callers cross packs.** The earlier claim "no workflow
straddles a pack" is false:

| Workflow | Owner | Cross-pack callers |
|---|---|---|
| `plan-implement` | plan-lifecycle | `gh-pr-create` (vcs), `script-review` (core), `skill-graph`/`workflow-create`/`workflow-promote`/`workflow-review` (meta) |
| `skill-review` | meta | `git-commit` (vcs), `plan-review` (plan-lifecycle), `script-extract`/`script-review` (core) |
| `issue-fix` | plan-lifecycle | `session-audit`, `skill-creator` (meta) |

Same resolution problem as §3.10, one layer up — cross-pack workflow dispatch also goes through
`harness exec`, which fails loudly when the owning pack is not installed rather than silently
falling back to ad-hoc subagents.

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

This is the **target** graph. The tree does not have it yet: §3.9 records nine cross-pack edges,
including `core → meta` and `core → plan-lifecycle`, which invert it, and three cycles. Making the
graph above true is prerequisite work, not a description — it is why §6 gains a step before any
extraction happens.

**Delivery is split** — plugins deliver the Claude half; a sync command materialises the Grok half.
`portable-pack`'s deploy machinery (manifest walk, write-scope fence, provenance stamp, 2 bats
suites) is **retargeted, not retired** — it becomes `harness sync --grok`.

Sync writes pack-owned content into a consuming repo, which is the re-vendoring §4.6 forbids for
packs. Three rules keep it honest:

1. **Provenance stamp.** Every generated `.rhai` carries a header naming its source pack and version.
2. **Drift detection.** `harness doctor --sync-drift` fails when the installed pack version differs
   from the stamp — otherwise a pack upgrade silently leaves every project's Grok half stale, and the
   parity gate keeps reporting green against last month's workflows.
3. **`.grok/workflows/` is gitignored.** The pack stays the single source of truth; a fresh clone
   runs `harness sync --grok`. (If Grok Build must work on a clone with no harness installed, commit
   it instead and accept per-project vendored copies — but then rule 2 is the only thing standing
   between you and silent divergence, so it is not optional.)

**Vendor tier** for third-party skills:

```text
packs/vendor/pfw-spm/
  upstream.lock        # source URL + commit — what was forked, and when
  SKILL.md             # the fork — freely edited
  scripts/             # the hardening: prose rules promoted to toolcalls
  hardening/NOTES.md   # what changed vs upstream, and why
```

### 4.3 — C: Three orthogonal frontmatter axes

Declared **inside the existing `metadata:` block** (12 skills already carry one), not as new
top-level keys. Nothing in Claude Code reads them — they exist for `harness doctor` — so they belong
in the block the schema already reserves for author-defined data:

```yaml
---
name: plan-implement
description: …
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: explicit
---
```

| Field | Kind | Values | Answers |
|---|---|---|---|
| `metadata.tier` | declared | core · meta · pack · vendor · project | Where does it live? |
| `metadata.pack` | declared | core · meta · vcs · plan-lifecycle · swift · knowledge · vendor | Which repo owns it? |
| `metadata.invocation` | declared | explicit · discovered · both | Who decides to run it? |
| `RELOCATABLE` | derived | yes/no + findings | Can it move without edits? |

**`invocation` is inert until conversion.** It buys nothing at runtime on its own; its value is that
it drives §4.4's conversion, where it maps onto fields the harness genuinely reads.

### 4.4 — D: Command/skill split, then family collapse

The invoke/discover distinction is **real, not personal**: Claude Code implements it as separate
component types with different frontmatter schemas, and MCP formalises the same axis as control
ownership (prompts = user-controlled, tools = model-controlled).

| `metadata.invocation` | Becomes | Work | Native fields emitted |
|---|---|---|---|
| `explicit` | `commands/<name>.md` | Move file; drop `name:`; use `$ARGUMENTS`; relocate `scripts/`+`references/` to pack level | `argument-hint`, `allowed-tools`, `disable-model-invocation: true` |
| `discovered` | stays a skill | Rewrite description into trigger phrases | — |
| `both` | skill **and** thin command | Skill keeps implementation; command takes `$ARGUMENTS` and loads it via the Skill tool | `argument-hint`, `allowed-tools` on the command; no `disable-model-invocation` |

**The axis already exists natively — use it.** Command frontmatter in the shipped Anthropic
marketplace uses `description` (60/60), `allowed-tools` (39), `argument-hint` (28),
`hide-from-slash-command-tool` (5) and `disable-model-invocation` (2). `disable-model-invocation:
true` *is* `invocation: explicit`, enforced by the harness rather than by convention. Emit it on
conversion; otherwise `metadata.invocation` is documentation that nothing checks.

**Structural constraint:** a command is a *single flat file* and cannot own a directory. Skills that
carry `references/`/`tests/`/`assets/` can only convert after those move to pack level — hence the
split happens *after* extraction.

#### Mechanical derivation of `invocation` across all 71

Rule: a documented `/name` signature or an `argument-hint` → **explicit**; referenced by another
skill → **discovered**; both signals → **both**; neither → needs judgment.

| Verdict | Count |
|---|---|
| `discovered` | 25 |
| `explicit` | 12 |
| `both` | 8 |
| needs judgment | 26 |

Applying the family verdicts this section already reaches (`wiki-*`/`skill-*` explicit, `git-*` and
`swift-*-expert` discovered) resolves 10 more, leaving **16 that genuinely need your call**:

```text
bash-length  context-review  for-each  gh-pr-merge  inductive-keypath  law-verify
obsidian-cli  obsidian-defuddle  obsidian-markdown  parallel-agents  phase-ledger
pipeline-map  plan-brainstorm  scout  swift-testing-pro  xcode-build-expert
```

The rule invents no judgments — the residue is exactly the set where the signals are silent. Note
its shape: most are `core` primitives (`for-each`, `scout`, `parallel-agents`, `bash-length`) and
domain experts (`xcode-build-expert`, `swift-testing-pro`), which is the population you would expect
to be discovered-only, since nothing calls them by name and nobody types them.

Reproduce with the loop in §2 plus the `argument-hint` frontmatter check.

**Residue resolved.** 13 of the 16 are `discovered`; 3 leave the initial scope:

| Skill | Verdict | Reason |
|---|---|---|
| `bash-length` · `context-review` · `for-each` · `gh-pr-merge` · `obsidian-cli` · `obsidian-defuddle` · `obsidian-markdown` · `parallel-agents` · `phase-ledger` · `pipeline-map` · `plan-brainstorm` · `scout` · `swift-testing-pro` | `discovered` | Nothing calls them by name and nobody types them |
| `inductive-keypath` · `law-verify` | **out of initial scope** | Deeply project-specific; stay in `.claude/` and are not extracted |
| `xcode-build-expert` | **deferred** | Likely subsumed by Xcode's built-in MCP services; do not port it, revisit after |

Final tally: **43 discovered · 17 explicit · 8 both · 3 out of scope** = 71.

Two consequences worth carrying into the sequence:

- **Deferring `xcode-build-expert` leaves two prose cross-references** — `swift-macro-expert:33` and
  `swift-syntax-expert:30` both say "see `xcode-build-expert`". Prose, not executable, so nothing
  breaks at runtime, but `harness doctor`'s dangling-reference sweep will flag them. Rewrite both to
  point at the MCP path, or the sweep produces two permanent false positives. Its own two scripts
  (`detect-build-environment.sh`, `list-schemes.sh`, with bats coverage) have no external callers, so
  they leave with it cleanly. `swift` drops from 14 skills to 13.
- **"Out of scope" is not "untouched."** `law-verify` and `vision-consistency-review` both call
  `.claude/scripts/session-subagent-audit.sh` through `git rev-parse --show-toplevel` — a **`core`**
  script. They still need the §3.10 rewrite to `harness exec` in step 2, or they break the moment
  `core` moves out of the repo. Staying in `.claude/` exempts a skill from *extraction*, never from
  *relocatability*.

**Family collapse**, keyed on `invocation:`:

| Family | Now | Invocation | Verdict |
|---|---|---|---|
| `skill-*` | 4 | explicit | collapse (maintenance) |
| `workflow-*` | 3 | explicit | collapse (maintenance) |
| `wiki-*` | 6 | explicit | collapse (maintenance) |
| `project-*` | 4 | explicit | collapse (maintenance) |
| `issue-*` | 5 | explicit | collapse (maintenance) |
| `session-*` | 2 | explicit | collapse (maintenance) |
| `gh-pr-*` | 3 | mixed | collapse |
| `plan-*` / `phase-*` | 9 | mixed | partial — keep `plan-lifecycle` as router |
| `obsidian-*` | 3 | mixed | merge 2; keep `defuddle` |
| `git-*` | 3 | discovered | **keep** — different trigger signals |
| `swift-*-expert` | 4 | discovered | **keep** — must be noticed independently |

Collapsing `explicit` families is a **maintenance** call (flat multi-command families are idiomatic —
`hookify` ships 4, `ralph-wiggum` 3; menu entries do not compete). Collapsing `discovered` families is
a **correctness** call, because their descriptions do compete. Only the second is forced.

### 4.5 — E: The `harness` CLI

```text
harness exec <script> [args…]       # resolve + run a script from whichever pack owns it
harness new <archetype> <name>      # scaffold repo + wire pack set
harness pack add|rm <pack>          # edit this project's settings.json opt-ins
harness pack list                   # installed vs available, with versions
harness pack split <glob> <newrepo> # extract into a new pack, history intact
harness sync [--grok|--claude]      # materialise pack trees into .grok/ and .claude/
harness graph [--mermaid]           # pack DAG + unmet requires:
harness link <projectA> <projectB>  # declare/inspect project dependency edges
harness vendor pull <pack>          # fetch upstream, show diff vs fork, never auto-merge
harness doctor                      # relocatability + parity + invocation + dangling refs
harness doctor --cycles             # cross-pack edge set; fails on an inverted or cyclic edge
harness doctor --sync-drift         # installed pack version vs the stamp in .grok/
```

**`harness exec` is the load-bearing command, not a convenience.** It is the answer to §3.10: it
resolves a script to its owning installed pack and fails loudly naming the missing pack. Everything
else in the refactor is blocked on it, because `${CLAUDE_PLUGIN_ROOT}` cannot express a cross-pack
reference and 44 skills currently need one.

Build order: `harness exec`, then `harness doctor` (= `check-portability.sh` +
`check-workflow-parity.sh` + a dangling-reference sweep + an invocation check + the cycle check),
then `harness pack split`. All three before the first extraction.
`harness sync` is `portable-pack`'s `deploy.sh` retargeted, not new code.

### 4.6 — F: Git mechanics

Packs span **multiple non-adjacent directories** (`knowledge` pulls from `skills/wiki-*`,
`skills/obsidian-*`, `scripts/wiki-*.sh`, `workflows/wiki-audit.js`).

- `git subtree split -P <prefix>` handles exactly one prefix → **wrong tool** here.
- **`git filter-repo`** (`brew install git-filter-repo`) takes repeated `--path` args → **correct**;
  this is what `harness pack split` should shell out to.
- Work on a **clone per pack**, never the live repo.
- Do **not** re-vendor extracted packs as submodules — the marketplace is the consumption path.

### 4.7 — G: Repo + marketplace topology

**Decided:** `core` in its own repo (strict semver, slow, heavily tested); everything else in a
monorepo with the marketplace.

A marketplace `source` supports three forms — the second makes this topology free:

```jsonc
"source": "./packs/plan-lifecycle"            // same repo
"source": { "source": "git-subdir",           // another repo, pinned
            "url": "https://github.com/rvs/rvs-harness-core.git",
            "path": ".", "ref": "v1.0.0", "sha": "…" }
"source": { "source": "url", "url": "…", "sha": "…" }   // whole external repo
```

So one marketplace lists mono packs by relative path **and** `core` by pinned tag. A breaking core
change is a one-line `ref` bump, not a parallel PR.

```text
rvs-harness-core/                  # SEPARATE repo
  .claude-plugin/plugin.json
  skills/ commands/ scripts/ scripts/lib/ hooks/ hooks-handlers/
  rules/{claude,grok,quill}.md

rvs-harness/                       # monorepo + marketplace
  .claude-plugin/marketplace.json
  packs/
    plan-lifecycle/
      .claude-plugin/plugin.json
      skills/          # discovered — dirs, may own references/ assets/
      commands/        # explicit — FLAT single .md files, no subdirectories
      scripts/         # bash 5 mechanism — serves BOTH
      hooks/hooks.json  hooks-handlers/
      workflows/*.workflow.toml + generated/{claude,grok}/
    meta/ vcs/ swift/ knowledge/ vendor/
  emitters/claude.sh  emitters/grok.sh
  bin/harness
  archetypes/swiftui-app.json
```

**`${CLAUDE_PLUGIN_ROOT}` is the relocatability fix** *for own-pack references only.* Installed
plugins are copied to a cache path, so nothing may use repo-relative self-references. This is the
same rewrite §3.3 requires — but see §3.10: it does not reach across packs, and 44 skills need to.

**Rules ownership (§3.1's third artifact class).** `core` ships the runtime-neutral discipline as
`core/rules/{claude,grok,quill}.md`; each project's own `CLAUDE.md` and `.grok/rules/` append
project-specific rules on top. `harness sync` concatenates core's defaults with the project layer in
that order, so a project can extend but never silently lose the shared discipline. This is the one
place where "ships with every project" (§3.4's claim about methodology) is enforced mechanically
rather than by convention.

### 4.8 — H: The spec format is the easy half; bound the expression language

The container choice (`*.workflow.toml`) is close to arbitrary and is not where the risk lives.
§7.5's worked example already smuggles a second language into string values:

```toml
when   = "evaluate.state == 'already-flagged'"
prompt = "… ${evaluate.state == 'compliant' ? 'compliance-ok' : 'needs-actionability'}"
```

That is an expression grammar, a scoping rule (step `id` → its result) and a string-interpolation
syntax — none of them specified. The census makes the stakes concrete: **200 branch points**
(104 `if` + 96 ternary) is the second-most-used construct after `log`. Every one is a place the
expression language either carries the load or hands it to a script.

**The bound, and it follows directly from Move 1:** *if an expression cannot be emitted to Rhai
without a helper function, it belongs in a script.* Rhai has no regex and no rich string methods, so
the grammar is forced small — and that is the point, not a limitation:

| Allowed in a spec expression | Belongs in a `script` step |
|---|---|
| field access on a prior step's JSON (`evaluate.state`) | regex, `match`, `split`, `replace` |
| comparison (`==`, `!=`, `<`, `>`) against a literal | any string *parsing* or reshaping |
| boolean composition (`&&`, `\|\|`, `!`) | sorting, grouping, dedup |
| ternary select between two literals | anything needing a loop |
| **arithmetic** (`+ - * /`, counts, indices) | anything a Rhai emitter would need a helper for |
| **string concatenation** (message building) | |
| `${…}` interpolation of the above into a prompt | |

Arithmetic and concatenation are included deliberately: both are native Rhai operators, so they
cost the emitter nothing, and excluding them would push trivial message-building into scripts, which
is worse ergonomics for no safety gain. **The line is parsing, not producing** — a spec may compose a
string, never decompose one.

That grammar is roughly 25 productions, trivially emittable to both JS and Rhai, and validatable by
`harness doctor` without a bespoke parser. It also makes the emitter's job mechanical rather than
clever, which is what makes the "N hosts, one source" claim survive contact.

**Watch this boundary.** Arithmetic and concatenation are exactly where GitHub Actions' expression
layer began accreting. The schema should enumerate the permitted operators as a closed set, so
adding one is a deliberate edit to the grammar rather than something that quietly starts working.

**The cautionary precedent is GitHub Actions.** It solved exactly this problem — declarative step
graph, `${{ }}` expression sublanguage, matrix fan-out — and its expression layer accreted functions
until it became a language nobody can statically check. Bounding the grammar *up front*, and writing
down what is deliberately excluded, is the whole lesson.

### 4.9 — I: Authoring tooling — never hand-edit a tightly specified file

There is no tooling for `.workflow.toml` as such — it is a format being invented. The point of
choosing TOML is that you inherit *generic* TOML tooling, which is the whole argument against a
bespoke container.

**Note the direction of travel: today's format is the worse one.** `js-syntax-gate.sh` says so
outright — the workflow dialect is a hybrid no off-the-shelf JS linter can parse, so `node --check`
is the only available gate. An LLM editing a workflow today gets exactly one bit of feedback: does
it parse. TOML + JSON Schema is a strict upgrade on precisely that axis.

**The JSON Schema is the keystone.** Write it once; it powers everything below and `harness doctor`.

| Layer | Tool | What it prevents |
|---|---|---|
| Authoring | taplo LSP (VS Code / Zed / nvim) | Writing an invalid spec at all — completion from the schema |
| Validation | `taplo lint --schema` | Field-level errors, not "syntax error at line 40" |
| Normalisation | `taplo fmt` | Whitespace and key-order churn; diffs become semantic-only |
| Mutation | `harness workflow add-step\|add-phase\|set-return` | Structural edits touching text at all |
| Gate | `spec-gate.sh` | A malformed spec reaching a commit |

`taplo` is available via Homebrew (0.10.0); it is the one new dependency.

**`spec-gate.sh` is modeled directly on `js-syntax-gate.sh`** — same shape, same call sites
(`git-commit` pre-commit and `workflow-review`), same blocking semantics. It runs `taplo lint
--schema` plus the §4.8 grammar check. Unlike the JS gate it validates *meaning*, not just parseability.

**`harness workflow` subcommands** make the common mutations CLI operations rather than text edits —
the `npm install` versus hand-editing `package.json` distinction. Scope them to the structural
operations (add/remove a step or phase, set the return block, rename a step id and update every
reference to it); anything finer is not worth the surface area.

Net effect: an LLM or a human editing a spec has four feedback channels — schema completion,
field-level lint, a canonical formatter, and a blocking gate — where the current JS dialect offers
one.

**Structural validation:** TOML arrays-of-tables preserve order, which `phases`/`steps` require, so
the container is adequate. The schema plus the bounded grammar of §4.8 is what makes it *sufficient*.

---

## 5. Decision matrix

### 5.1 Settled

| Question | Decision | Consequence |
|---|---|---|
| `plan-lifecycle` scope | Ships with every project | First-class pack: 15 skills + 8 specs |
| Runtime strategy | Multi-runtime, open-ended, ACP-based | 3 runtimes / 2 emitters; clients are free |
| QuillCode workflow surface | Authorable, greenfield | Reference implementation; spec targets the ceiling |
| Primary client | Xcode — **confirmed ACP support** | Free client, no shim. Removes the last unverified premise under Move 3 |
| Repo layout | `core` separate, rest mono | Native via `git-subdir` pinning |
| Third-party skills | Fork and harden | `vendor` tier with `upstream.lock` + delta |
| Platform | macOS + Homebrew assumed | §3.6 reduced to the prefix fix |
| Invoke/discover split | Adopted as `metadata.invocation` axis | Drives command extraction + collapse verdicts; emits `disable-model-invocation` |
| Cross-pack resolution | `harness exec` shim installed by `core` | §3.10; reorders §6 — the CLI precedes the first extraction |
| Grok delivery | Sync + provenance stamp + drift check | §4.2; `.grok/workflows/` gitignored |
| Hooks | All 5 move to `core/hooks/hooks.json` | Project declarations deleted in the same commit |
| Pack assignment | All 71 assigned (§4.2) | 3 project-local, not 5 |
| Spec origin | **Authored** — `*.workflow.toml` is canonical | JS *and* Rhai both generated; one-time migration of 13 workflows; no host is privileged |
| bash lookup | Probe both Homebrew prefixes, then fail | §3.6; survives a stripped `PATH` in hook context |
| Rules ownership | `core` ships defaults, project overrides | `core/rules/{claude,grok,quill}.md` + project-local append |
| `stop-review-sweep` | Live — reached via the executable index | §3.11; a fourth invocation path |
| Spec expression grammar | Rhai-emittable only, **plus arithmetic and string concat** | §4.8; the line is parsing vs producing — compose a string, never decompose one |
| Spec authoring tooling | JSON Schema + taplo + `spec-gate.sh` + `harness workflow` subcommands | §4.9; one new dep (taplo); gate modeled on `js-syntax-gate.sh` |
| `invocation` derivation | Complete: 43 discovered · 17 explicit · 8 both · 3 out of scope | §4.4 |
| Spec runner location | **In-fork for now**, extraction left open | Revisit if the `swift-acp` boundary rule starts to bite; nothing in the sequence depends on it |
| `inductive-keypath`, `law-verify` | Out of initial scope — stay in `.claude/` | Still need the step-2 `harness exec` rewrite; exempt from extraction, not from relocatability |
| `xcode-build-expert` | Deferred — likely subsumed by Xcode's built-in MCP | `swift` drops to 13 skills; 2 prose cross-refs to rewrite |

### 5.2 Open

1. **Does the primitive set survive the corrected census?** *(demoted from Settled in review.)* The
   original was grep-derived and listed `complete`, which does not exist. §4.1's table is now
   AST-derived; it needs one read-through before the spec language is frozen. `fragment` resolves to
   *include* — 9 helpers exist, though 8 evict into scripts and only `stopWithTriage` survives.
2. **How does the executable index survive extraction?** §3.11 — it must become a `harness sync`
   artifact generated from the installed pack set. Mechanism agreed; the emit format and the
   per-pack `whenToUse` merge order are not yet specified.

---

## 6. Migration sequence

Ordered — each step depends on the one before. Revised in review: a pilot moved to the front, three
prerequisite steps inserted before the first extraction, and hooks given a step of their own.

```mermaid
graph TD
  S0["0 · Pilot: evict issue-compliance-check<br/>in place, no repo surgery"]
  S1["1 · Break the 9 cross-pack edges<br/>+ build harness exec"]
  S2["2 · Fix relocatability<br/>to plugin-root / harness exec"]
  S3["3 · Declare tier / pack / invocation<br/>on all 71"]
  S4["4 · Create both repos<br/>+ empty marketplace"]
  S5["5 · Prove the loop<br/>throwaway 2-pack test"]
  S6["6 · Build harness doctor<br/>+ pack split"]
  S7["7 · Extract core<br/>own repo, pinned by ref"]
  S8["8 · Migrate hooks<br/>into core/hooks.json"]
  S9["9 · Extract knowledge<br/>1 workflow pair"]
  S10["10 · Extract vcs, swift,<br/>meta, plan-lifecycle"]
  S11["11 · Evict remaining<br/>deterministic logic"]
  S12["12 · Split commands<br/>out of skills"]
  S13["13 · Collapse families"]
  S14["14 · Retarget portable-pack<br/>+ archetypes"]

  S0 --> S1 --> S2 --> S3 --> S4 --> S5 --> S6 --> S7 --> S8 --> S9 --> S10 --> S11 --> S12 --> S13 --> S14
```

0. **Pilot the eviction, in place, before touching anything structural.** Take
   `issue-compliance-check` (88 JS lines), write `scripts/issue-compliance-eval.sh` to the §7.5
   contract, cut the JS to 2 agent calls, re-port the Rhai against the same script, add bats
   coverage. About a day. It closes a live defect — today the Rhai lets *the model* decide
   compliance from prose — and it proves the "scripts decide, workflows orchestrate" thesis before
   you spend weeks on repo surgery that delivers no behaviour change. Steps 1–10 are pure structure;
   if the project stalls in there, this is the one thing you will be glad you did first.
1. **Break the nine cross-pack edges and build `harness exec`.** §3.9 + §3.10. Move
   `check-portability.sh`, `decision-signals.sh`, `skill-signals.sh` into `core/scripts/`; resolve
   `core → plan-archive`; reissue the dual-dispatch template. Nothing below is safe until the graph
   in §4.2 is actually true.
2. **Fix relocatability.** Rewrite own-resource refs to `${CLAUDE_PLUGIN_ROOT}/…` (or
   `${CLAUDE_SKILL_DIR}`, already used by 9 skills) and cross-pack refs to `harness exec`. Mechanical
   only for the first class — the second needed step 1 first.
3. **Declare `tier`, `pack`, `invocation` under `metadata:` on all 71.** Cheap and reversible.
   `invocation` needs judgment, not a script. The pack assignment is already derived in §4.2.
4. **Create the two repos and a marketplace that lists nothing.** `plugins: []` is valid and
   installable. Stand it up *before* moving a skill, so there is somewhere correct to relocate to.
5. **Prove the loop with two throwaway packs.** Not one — the one-skill case only tests
   `${CLAUDE_PLUGIN_ROOT}`, which was never the risk. Make pack B call a script in pack A via
   `harness exec` and register one hook, then confirm both resolve *from the cache*, not your source
   tree. This is the cheapest possible test of the two things that can invalidate steps 7–10.
   (Interactive: `/plugin marketplace add`, `/plugin install` — run from a terminal `claude` session.)
6. **Build `harness exec`, `harness doctor` and `harness pack split`.** Doctor must include
   `--cycles`, or step 1's work silently regresses on the first new skill.
7. **Extract `core` into its own repo; pin it from the marketplace.** Tag `v0.1.0`, reference by
   `git-subdir` with explicit `ref` **and** `sha`. Exercises the harder source form while the pack
   is small.
8. **Migrate the hooks.** All 5 declarations in `.claude/settings.json` (PreToolUse ×3, SessionStart,
   PostToolUse) move to `core/hooks/hooks.json` with handlers under `core/hooks-handlers/`.
   `$CLAUDE_PROJECT_DIR` → `${CLAUDE_PLUGIN_ROOT}` is a semantic change, not a rename — it repoints
   from project tree to plugin cache, so verify each handler still finds its inputs. **Delete the
   project-level declarations in the same commit:** project settings hooks and plugin hooks both
   fire, so a partial migration double-runs every guard.
9. **Extract `knowledge`.** Most independent; exactly one workflow pair (`wiki-audit`) — proves the
   multi-runtime split and the relative-path source form.
10. **Extract `vcs`, `swift`, `meta`, then `plan-lifecycle`.** Last: most skills, deepest coupling,
    depends on `vcs`.
11. **Evict the remaining deterministic logic.** 154 decision sites and 20 regex literals → bash
    scripts with bats coverage; re-port Rhai against those scripts. Now done inside each pack repo,
    following the pattern step 0 established. Worth doing even if no emitter is ever written.
12. **Split commands out of skills, per pack.** Apply the §4.4 table, emitting the native
    `disable-model-invocation` / `argument-hint` / `allowed-tools` fields. After extraction, because
    conversion requires `references/`/`scripts/` to have moved to pack level.
13. **Collapse families, one pack at a time.** Forced for `discovered`; optional for `explicit`.
    Last, because it changes names and therefore what `enabledPlugins` resolves to.
14. **Retarget `portable-pack`; write the archetypes.** Then validate by running
    `harness new swiftui-app` and building something real.

---

## 7. Verified reference schemas

All verified against `~/.claude/plugins/marketplaces/` on 2026-08-15.

### 7.1 `marketplace.json` — at `<repo>/.claude-plugin/marketplace.json`

```jsonc
{
  "$schema": "https://json.schemastore.org/claude-code-marketplace.json",
  "name": "rvs-harness",
  "version": "1.0.0",
  "description": "Swift project harness packs",
  "owner": { "name": "Van Simmons" },
  "plugins": [
    { "name": "core", "description": "Shared mechanism layer", "category": "development",
      "source": { "source": "git-subdir",
                  "url": "https://github.com/rvs/rvs-harness-core.git",
                  "path": ".", "ref": "v1.0.0",
                  "sha": "30287f5e3f122a646d1ac5ca3ab96e130c52a3ad" } },
    { "name": "plan-lifecycle", "description": "Plan/phase/issue methodology",
      "category": "development", "source": "./packs/plan-lifecycle" }
  ]
}
```

Optional top-level `renames: { "old": "new" }` is supported. Every `git-subdir` and `url` entry
observed in the wild pins **both** `ref` and `sha` — without the `sha` you do not get the
reproducibility the pinned-tag story claims, since a tag can be moved.

### 7.2 `plugin.json` — at `<pack>/.claude-plugin/plugin.json`

```jsonc
{
  "name": "plan-lifecycle",
  "version": "1.0.0",
  "description": "Plan, phase and issue lifecycle skills and workflows",
  "author": { "name": "Van Simmons" }
}
```

**No dependency field exists** — `requires: [core]` is your convention, enforced by `harness doctor`.

### 7.3 Project opt-in — `<project>/.claude/settings.json`

```jsonc
{
  "enabledPlugins": {
    "core@rvs-harness": true,
    "vcs@rvs-harness": true,
    "swift@rvs-harness": true,
    "plan-lifecycle@rvs-harness": true
  }
}
```

### 7.4 `hooks/hooks.json`

Target for the 5 declarations currently in `.claude/settings.json` (PreToolUse ×3, SessionStart,
PostToolUse), all of which today use `$CLAUDE_PROJECT_DIR` and a hardcoded `/opt/homebrew`. See
§6 step 8 — the project-level declarations must be deleted in the same commit or every guard fires
twice.

```jsonc
{
  "description": "…",
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command",
                     "command": "${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh" } ] }
    ]
  }
}
```

### 7.5 Worked example — a workflow spec

Source of truth, authored:

```toml
# issue-compliance-check.workflow.toml
[meta]
name        = "issue-compliance-check"
description = "Check one open bug for actionability compliance."
pack        = "plan-lifecycle"

[[args]]
name     = "bugId"
type     = "string"
required = true

[[phases]]
title = "Check"

# Step 1 — the deterministic half. No model involved.
[[steps]]
id         = "evaluate"
phase      = "Check"
kind       = "script"
run        = "scripts/issue-compliance-eval.sh ${args.bugId}"
capability = "read"
emits      = "json"

[[steps.branch]]
when   = "evaluate.state == 'already-flagged'"
return = { bugId = "${args.bugId}", action = "already-flagged", reason = "${evaluate.reason}" }

# Step 2 — the only part that needs an agent.
[[steps]]
id         = "write-label"
phase      = "Check"
kind       = "agent"
capability = "execute"
prompt     = "Run exactly this command … ${evaluate.state == 'compliant' ? 'compliance-ok' : 'needs-actionability'}"

[return]
bugId = "${args.bugId}"
action = "${evaluate.state == 'compliant' ? 'compliant' : 'flagged'}"
labelWritten = "${write-label.ok}"
```

Companion script `scripts/issue-compliance-eval.sh` emits one JSON object:
`{ bugId, state, hasOwner, hasResolution, hasHorizon, missing, reason }` where `state` is
`already-flagged | already-ok | compliant | non-compliant | error`.

Effect, measured against the current hand-written pair:

| | Agent calls | Prose-rule lines | Who decides compliance |
|---|---|---|---|
| JS today | 4 | 0 | the JS regex |
| Rhai today | 1 | 20 | **the model** |
| Generated JS | 2 | 1 | the script |
| Generated Rhai | 2 | 1 | the same script |

---

## 8. Terminology

Words that caused confusion, and what replaced them.

| Term | Status | Meaning |
|---|---|---|
| **workflow spec** | ✅ use this | `*.workflow.toml` — plain data file listing one workflow's steps in order, in no host's language. Read natively by QuillCode; emitted to `.js`/`.rhai` for others. |
| ~~IR~~ | ❌ retired | Compiler jargon; said nothing about what the file does. |
| ~~manifest~~ (for the above) | ❌ retired | Already means three other things below. |
| plugin manifest | existing | `plugin.json` — a pack's descriptor |
| marketplace manifest | existing | `marketplace.json` — the pack list |
| package manifest | existing | `Package.swift` — Swift's own, untouched |
| portable set | rename | What `portable-pack` calls its "manifest": live output of `--list-portable` |
| **emitter** | use | Per-host generator: spec → `.js` / `.rhai` |
| **pack** | use | One versioned unit of skills+commands+scripts+workflows = one plugin |
| **invocation class** | use | `explicit` (you type it) / `discovered` (model finds it) / `both`. Declared as `metadata.invocation`; emitted as `disable-model-invocation` on conversion |
| **`harness exec`** | use | The cross-pack call form. `${CLAUDE_PLUGIN_ROOT}` resolves only the *calling* pack; `harness exec` resolves the owning one |

### Runtime topology

```mermaid
graph LR
  subgraph R["Workflow runtimes — need an emitter"]
    CC["Claude Code<br/>JS"]
    GB["Grok Build<br/>Rhai"]
    QC["QuillCode agent<br/>spec, native"]
  end
  subgraph C["ACP clients — cost nothing"]
    XC["Xcode<br/>primary surface<br/>ACP confirmed"]
    Z["Zed"]
    T["TUI / web"]
    X["Cursor / pi.dev / dsh"]
  end
  XC --> QC
  Z --> QC
  T --> QC
  X --> QC
```

**ACP standardises the editor↔agent seam, not the orchestration language.** It has no concept of
phases, fan-out or pipelines. What it decides is *which component* runs workflows. Anything speaking
ACP to your agent is a **client** and costs nothing; only something shipping its own agent loop *and*
workflow language is a **runtime**.

**Xcode's ACP support is confirmed**, which closes the last unverified premise in the plan. The
consequence is larger than "no shim needed": the primary surface reaches QuillCode over a standard
seam, so QuillCode-as-reference-implementation (§4.1 Move 3) is a real target rather than an
aspiration, and the client row genuinely costs nothing. Every remaining open item is now about
*emitting* the spec, not about whether anything can consume it.
