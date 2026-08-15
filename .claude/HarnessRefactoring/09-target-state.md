# Target state — what everything looks like when this is finished

*Up: [Map](README.md)*

Every other page in this package describes a *change*. This one describes the *destination*: the
contents of both repos, the contents of `.claude/` and `.grok/` at every scope on your machine, and
where each of the six component kinds lives. Read it before starting
[B4](05-steps/b4-repos-and-marketplace.md), and again whenever a step's "done when" makes you ask
"…but where was that supposed to end up?"

## How to read the annotations

| Mark | Meaning |
|---|---|
| **=** | exists today, stays where it is |
| **→** | exists today, moves — the step that moves it is named |
| **~** | exists today, needs rewriting before it moves |
| **+** | does not exist; must be written |
| **?** | **needs your decision** — collected in [§9.9](#99-what-still-needs-your-call) |

Counts are derived, and the derivation is recorded. Where a number here disagrees with an earlier
page, this page is newer and says so explicitly.

---

## 9.1 One pack, both hosts

Both runtimes install the same packs. Grok Build has a native plugin and marketplace system, and it
reads Claude's manifests:

```text
$ grok plugin validate <a pack with .claude-plugin/plugin.json>
Plugin manifest is valid.
  components: 1 skill dir(s), 1 command dir(s), 0 agent dir(s)

$ grok plugin marketplace add <a repo with .claude-plugin/marketplace.json>
Added marketplace source: mkt2

$ grok plugin list --json --available | grep -A3 '"name": "core"'
  "name": "core", "version": "0.1.0", "marketplace": "mkt2", "skill_count": 1
```

Grok's own docs: *"Grok reads the index from `.grok-plugin/marketplace.json`. **It also accepts
`.grok-plugin/plugin.json` and the `.claude-plugin/` equivalents**"*, and *"Place this file at
`~/.grok/settings.json` **or `~/.claude/settings.json`**"*. Skills are qualified the same way
(`/deploy-tools:release`).

**One pack repo. One marketplace file. Both hosts.** How each component is delivered:

| Component | Delivery |
|---|---|
| skills · commands · agents | plugin, both hosts |
| hooks | plugin, both hosts (Grok requires `--trust` before hooks run) |
| scripts | ride along inside the pack; reached by `harness exec` |
| **workflows** | **`harness sync` — the only component that needs it** |
| rules | `harness sync`, concatenated core-then-project |

A Grok plugin carries `skills/`, `commands/`, `agents/`, `hooks/hooks.json`, `.mcp.json` — **not
workflows**. Grok discovers those from `<repo>/.grok/workflows/` and `~/.grok/workflows/`. So
`harness sync` survives, but shrinks to two jobs: workflows and rules.

And because `~/.grok/workflows/` is a **user scope**, sync runs once per machine rather than once per
project — which is what keeps it from being a re-vendoring problem. See
[§9.5](#95-workflows--the-one-component-that-still-needs-sync).

---

## 9.2 Repo topology

```mermaid
graph TB
  subgraph SRC["What you author — 2 git repos"]
    CORE["<b>rvs-harness-core</b><br/>separate repo, strict semver<br/>24 scripts · 8 skills · 3 hooks · 3 rules · bin/harness"]
    MONO["<b>rvs-harness</b><br/>monorepo + the marketplace index<br/>6 packs · emitters · archetypes"]
  end
  subgraph IDX[".claude-plugin/marketplace.json — one file, read by both hosts"]
    E1["core → git-subdir, ref + sha"]
    E2["meta · vcs · swift<br/>knowledge · plan-lifecycle · vendor<br/>→ ./packs/&lt;name&gt;"]
  end
  subgraph HOSTS["Installed"]
    CC["Claude Code<br/>~/.claude/plugins/cache/"]
    GB["Grok Build<br/>~/.grok/plugins/"]
    QC["QuillCode<br/>reads specs natively"]
  end
  CORE --> E1
  MONO --> E2
  E1 --> CC
  E1 --> GB
  E2 --> CC
  E2 --> GB
  MONO -.->|"workflows only:<br/>harness sync"| QC
```

`core` is a separate repo because it wants strict semver and slow, heavily tested change; everything
else is a monorepo because a coordinated change across `vcs` and `plan-lifecycle` should be one
commit. The marketplace lists mono packs by relative path **and** `core` by pinned tag, so a breaking
core change is a one-line `ref` bump rather than a parallel PR.

---

## 9.3 `rvs-harness-core` — the separate repo

```text
rvs-harness-core/                              24 scripts · 8 skills · 3 hooks · 3 rules
  .claude-plugin/plugin.json                 + name, version, description, author; dependencies: []
  bin/
    harness                                  + THE shim. B0 writes it. On PATH two ways — see §9.7
  skills/                                    → from .claude/skills/, B7
    bash-length/ for-each/ parallel-agents/ route-verify/
    scout/ script-extract/ script-review/ verify/
  commands/                                  + B12 emits these from the `explicit` skills above
  scripts/                                   → 13 files, B7  (derivation: §9.6)
    build-executable-index.sh                ~ B8 rewrites it to take the pack set as input
    check-agents-claude-sync.sh              → CLAUDE.md ↔ AGENTS.md drift guard; core owns rules
    check-bash-hazards.sh   check-bash-length.sh   check-doc-links.sh
    check-scripting-language-policy.sh
    check-workflow-parity.sh                 ~ A4 repoints it to regenerate-and-diff
    cli-preflight.sh        detect-agent-harness.sh
    enforce-worktree-branch.sh               = fan-in 10; the archetypal cross-pack call
    js-syntax-gate.sh       parse-plan-id.sh   run-project-rules.sh
    check-portability.sh                     → from meta/skill-review/scripts/, B1 (breaks core→meta)
    decision-signals.sh  skill-signals.sh    → same move, same reason
    lib/                                     → 11 files, B7
      build-executable-index-lib.sh  check-doc-links-{collect,cycles,lib}.sh
      executable-header.md  gitbug-snapshot.sh  gitbug-store-lock.sh  test-isolation.sh
      check-agents-claude-sync-lib.sh
      diagnostic-log.sh                      → failure log + heartbeat; pure substrate
      yq-helpers.sh                          → YAML access, enforces mikefarah yq. B3 needs it
  hooks/hooks.json                           + B8; core's 3 of the 8 handlers — the rest ship
                                             |  in the pack whose domain they guard
  hooks-handlers/                            → block-zsh-hazards.sh · surface-executable-index.sh
    check-settings-allow-paths.sh            + extracted from inline JSON in settings.json
  rules/
    claude.md  grok.md                       → distilled from CLAUDE.md + .grok/rules/*.md (5 files), B7
    quill.md                                 + does not exist yet
  tests/                                     → bats suites travel with their scripts
```

**`core` ships no workflows.** The pack everything depends on carries no workflow obligation, and
that is deliberate.

---

## 9.4 `rvs-harness` — the monorepo

```text
rvs-harness/
  .claude-plugin/
    marketplace.json                         + B4. Read by BOTH hosts — see §9.1
  packs/
    plan-lifecycle/    15 skills · 7 workflows · 29 scripts · 23 libs
    meta/              12 skills · 5 workflows ·  6 scripts ·  7 libs
    vcs/                7 skills · 0 workflows ·  7 scripts ·  0 libs · 1 hook
    standards/          1 skill  · 0 workflows ·  2 scripts ·  0 libs · 1 hook
    swift/             12 skills · 0 workflows ·  0 scripts ·  0 libs · 2 hooks
    knowledge/         12 skills · 1 workflow  ·  2 scripts ·  2 libs
    vendor/            20 skills · 0 workflows ·  0 scripts ·  0 libs   (B11)
  emitters/
    claude.sh  grok.sh                       + bash 5 entry points — Rec J
    <front end>                              + ? language open — §5.2 #3; bash+jq / .mjs / Swift
  schemas/workflow.json                      + A2 — the keystone
  archetypes/swiftui-app.yaml                + B14 — ours, so YAML (§10)
  bin/harness                                → symlink or copy of core's; one implementation
```

Each pack has the same internal shape:

```text
packs/<name>/
  .claude-plugin/plugin.json     + incl. "dependencies": ["core@rvs-harness", …]   (native — §8)
  skills/<skill>/SKILL.md        → discovered; may own references/ assets/ tests/
  commands/<name>.md             + explicit; flat, OR namespaced in a subdir (B13)
  scripts/  scripts/lib/         → mechanism; serves both skills and commands
  workflows/<name>.workflow.toml + A4 authors these; the .js/.rhai are build output
  hooks/hooks.json               (only core has any today)
```

**The 13 workflows by owner:** **plan-lifecycle 7** — `issue-compliance-check`, `issue-fix`,
`issue-fix-sweep`, `issue-triage`, `plan-implement`, `plan-review`, `plan-review-complete`;
**meta 5** — `session-audit`, `session-refine`, `skill-review`, `stop-review-sweep`,
`workflow-create`; **knowledge 1** — `wiki-audit`.

---

## 9.5 Workflows — the one component that still needs sync

```mermaid
graph LR
  SPEC["packs/&lt;pack&gt;/workflows/<br/><b>*.workflow.toml</b><br/>the only authored artifact"]
  EC["emitters/claude.sh"]
  EG["emitters/grok.sh"]
  JS[".claude/workflows/*.js<br/>generated, stamped"]
  RH["~/.grok/workflows/*.rhai<br/>generated, stamped"]
  QC["QuillCode<br/>runs the spec directly"]
  SPEC --> EC --> JS
  SPEC --> EG --> RH
  SPEC --> QC
  JS -.->|"regenerate<br/>and diff"| GATE["check-workflow-parity.sh<br/>~ repointed in A4"]
  RH -.-> GATE
```

Grok discovers workflows from **`<repo>/.grok/workflows/` (project)** and **`~/.grok/workflows/`
(user)**, with built-ins winning over project and project over user. That user scope is the
important one: `harness sync --grok` can write **once per machine** to `~/.grok/workflows/` instead
of into every consuming repo.

Two rules keep that honest: every generated `.rhai` carries a provenance header naming its source
pack and version, and `harness doctor --sync-drift` fails when the installed pack version differs
from the stamp. Reserve project-scope `.grok/workflows/` for genuine per-project overrides. **?**
Confirm you want user scope as the default.

---

## 9.6 Scripts — the derived assignment

The plan assigns **5** of the **105** shared files ([F5](02-findings/05-shared-script-layer.md)).
This is the other 100, derived rather than invented. Method, in order of precedence:

1. **Name-prefix ownership.** `plan-*`/`phase-*`/`issue-*`/`triage-*` → plan-lifecycle;
   `wiki-*` → knowledge; `skill-*`/`workflow-*`/`session-*`/`portable-*` → meta;
   `git-*`/`gh-*`/`branch-*`/`staged-*`/`land-*` → vcs; `swift-*`/`package-*`/`xcode-*` → swift.
   This is the rule F5 itself used when it put `plan-bug-enumerate.sh` (fan-in 11) in plan-lifecycle
   rather than core.
2. **Single-pack callers** → that pack.
3. **Callers in 3+ packs and no owning prefix** → `core`.
4. **`lib/` inherits** the union of the packs of every script that sources it, transitively.

| Pack | Scripts | Libs | Total |
|---|---|---|---|
| `plan-lifecycle` | 29 | 23 | 52 |
| `core` | 13 | 11 | **24** |
| `meta` | 6 | 7 | 13 |
| `vcs` | 7 | 0 | 7 |
| `standards` | 2 | 0 | 2 |
| `knowledge` | 2 | 2 | 4 |
| `swift` | 0 | 0 | 0 |
| deferred (`xcode-build-expert`) | 1 | 1 | 2 |
| **retired — not ported** | 1 | 0 | **1** |
| | **61** | **44** | **105** |

`core` landing at 24 is the check that the method is sane: [F5](02-findings/05-shared-script-layer.md)
predicted *"roughly a dozen scripts plus `scripts/lib/`"* from independent evidence, and this arrives
at 13 + 11.

**core (13)** — `build-executable-index` `check-agents-claude-sync` `check-bash-hazards`
`check-bash-length` `check-doc-links` `check-scripting-language-policy` `check-workflow-parity`
`cli-preflight` `detect-agent-harness` `enforce-worktree-branch` `js-syntax-gate` `parse-plan-id`
`run-project-rules` · plus the three moved in by [B1](05-steps/b1-break-edges.md).

**core libs (11)** — `build-executable-index-lib` · `check-agents-claude-sync-lib` ·
`check-doc-links-{collect,cycles,lib}` · `diagnostic-log` · `executable-header.md` ·
`gitbug-snapshot` · `gitbug-store-lock` · `test-isolation` · `yq-helpers`. `diagnostic-log` (failure
log + heartbeat) and `yq-helpers` (YAML access, enforcing mikefarah `yq`) are pure substrate, and
both become load-bearing at [B3](05-steps/b3-frontmatter-axes.md), when all 71 skills gain
frontmatter something has to parse.

**vcs (7)** — `assert-bot-identity` `branch-swift-files` `check-post-tag-leftovers` `ensure-bot-gh`
`post-squash-push` `resync-worktree-after-squash` `staged-swift-files` · `check-post-tag-leftovers`
sits with its two siblings in the same failure class — a commit lost to a squash-merge — rather than
with the plan-landing workflow that calls it.

**meta (6)** — `detect-deterministic-llm` `session-allowlist-update` `session-context-growth`
`session-skill-audit` `session-subagent-audit` `validate-workflow-meta`

**knowledge (2)** — `check-md-structure` `wiki-archive-bug` · **standards (2)** —
`resolve-coding-standard` `check-coding-standards-index`. The standards pack owns both the reference
hierarchy and its checker, which is what keeps the edge count at zero.

**Retired (1)** — `retrofit-plan-names.sh`. A one-time Dewey→date-slug migration; extraction
is the right moment to drop dead migration tooling rather than carry it into a versioned pack
forever. **Delete it in [B10](05-steps/b10-extract-remaining-packs.md)**, in the `plan-lifecycle`
commit, rather than porting it.

**No new cross-pack edge.** Because `standards` owns the reference hierarchy *and* the script that
checks it, `coding-standards` calls nothing outside its own pack — so
[F9](02-findings/09-not-a-dag.md)'s edge set stays at nine no matter how many language subtrees you
add.

`plan-lifecycle`'s 29 + 23 are the `plan-*`, `phase-*`, `triage-*` and `bench-gitbug-*` families;
they assign unambiguously by prefix and are not listed here.

Reproduce the whole derivation:

```bash
# caller analysis + transitive lib propagation; prints the same table
node .claude/scripts/script-assign.mjs   # + must be written; the method is above
```

---

## 9.7 Your machine — every scope, both hosts

```mermaid
graph TB
  subgraph U["User scope — once per machine"]
    UC["<b>~/.claude/</b><br/>CLAUDE.md · settings.json<br/>skills/ (pfw-* → vendor pack, B11)<br/>commands/ · hooks/"]
    UCACHE["~/.claude/plugins/cache/<br/>rvs-harness/&lt;pack&gt;/&lt;version&gt;/<br/><i>every pack lands here</i>"]
    UG["<b>~/.grok/</b><br/>config.toml · settings.json<br/>plugins/ (auto-trusted)<br/><b>workflows/*.rhai</b> ← harness sync"]
    UL["~/.local/bin/harness<br/>the symlink Grok + QuillCode need"]
  end
  subgraph P["Project scope — checked in, shared with anyone who clones"]
    PC["<b>&lt;repo&gt;/.claude/</b><br/>settings.json → enabledPlugins<br/>skills/ — only the 3 project-local<br/>scripts/INDEX.md ← sync artifact"]
    PG["<b>&lt;repo&gt;/.grok/</b><br/>rules/ — project overrides only<br/>workflows/ — overrides only"]
  end
  subgraph L["Local scope — yours, gitignored"]
    LL["&lt;repo&gt;/.claude/settings.local.json"]
  end
  UCACHE -.->|"PATH injection<br/>&lt;pack&gt;/bin"| UL
  PC -->|enabledPlugins| UCACHE
  UG -.->|"trust"| UCACHE
```

### `~/.claude/` — user scope

| Path | State | Notes |
|---|---|---|
| `CLAUDE.md` | **=** | your global instructions; `core/rules/claude.md` does **not** replace it |
| `settings.json` | **~** | gains `extraKnownMarketplaces`; Grok reads this file too |
| `plugins/cache/rvs-harness/<pack>/<version>/` | **+** | where all 7 packs land. Internal layout — [§8](08-native-mechanisms.md) |
| `plugins/installed_plugins.json` | **=** | `harness exec` arm 3 reads it |
| `skills/pfw-*` (20 symlinks) | **→** | broken and replaced by the `vendor` pack in [B11](05-steps/b11-vendor-tier.md) |
| `commands/`, `hooks/` | **=** | untouched by this refactor |

### `~/.grok/` — user scope

| Path | State | Notes |
|---|---|---|
| `config.toml` | **~** | `[plugins] enabled = [...]` — packs are **off by default** in Grok |
| `settings.json` | **~** | or reuse `~/.claude/settings.json`; Grok accepts either |
| `plugins/` | **+** | auto-trusted by Grok (project `.grok/plugins/` is not) |
| `workflows/*.rhai` | **+** | **13 files, `harness sync --grok`.** The user-scope option in [§9.5](#95-workflows--the-one-component-that-still-needs-sync) |
| `bin/`, `bundled/`, `vendor/` | **=** | Grok's own; nothing of yours goes here |

### `<repo>/.claude/` — project scope, checked in

| Path | State | Notes |
|---|---|---|
| `settings.json` | **~** | shrinks to `enabledPlugins` — **all 5 hook declarations deleted** ([B8](05-steps/b8-migrate-hooks.md)) |
| `skills/` | **→** | 71 → **3**: `inductive-keypath`, `law-verify`, `vision-consistency-review` |
| `scripts/` | **→** | 61 + 44 → **0**; all move to packs ([§9.6](#96-scripts--the-derived-assignment)) |
| `scripts/INDEX.md` | **~** | becomes a **sync artifact**, pack-set-relative, not a repo artifact ([F11](02-findings/11-executable-index.md)) |
| `workflows/*.js` | **→** | 13 → 0 in-repo; generated into place, stamped, from the pack specs |
| `bin/harness` | **→** | to `core/bin/`; the symlink target changes with it |
| `settings.local.json` | **→** | declares an 8th hook and is **tracked**; hook moves to `swift`, file gets gitignored ([B8](05-steps/b8-migrate-hooks.md)) |
| `hooks/post-merge`, `hooks/post-rebase` | **~** | **git** hooks, not Claude hooks → `plan-lifecycle`. `post-rebase` renamed `post-rewrite` (no such git hook exists) |
| `.githooks/` | **+** | sync target; `git config core.hooksPath .githooks` points git at it |
| `HarnessRefactoring/` | **=** | this package. Delete it when B14 passes |

### `<repo>/.grok/` — project scope, checked in

| Path | State | Notes |
|---|---|---|
| `rules/*.md` (5) | **→** | distilled into `core/rules/grok.md`; only project-specific overrides stay |
| `workflows/*.rhai` (13) | **→** | to `~/.grok/workflows/` via sync — **? or keep project scope; §9.5** |
| `plugins/` | **+ ?** | only if you want a pack enabled for one project and not machine-wide |

### `<repo>/.claude/settings.local.json` — local scope

**=** Unchanged, gitignored, yours. Good place for `enabledPlugins` while you are still iterating —
see the scope decision in [B4](05-steps/b4-repos-and-marketplace.md).

---

## 9.8 What still needs to be written

Nothing below exists today. This is the true scope of new work, separate from the moving.

| Artifact | Where | Step | Size |
|---|---|---|---|
| `bin/harness` — `exec` with 4 arms + `--which` | `core/bin/` | [B0](05-steps/b0-harness-exec.md) | 2–3 d |
| `harness doctor`, `pack split`, `sync`, `graph`, `vendor pull` | `core/bin/` | [B6](05-steps/b6-doctor-and-split.md) | 3–5 d |
| `schemas/workflow.json` | mono root | [A2](05-steps/a2-schema-and-gate.md) | 1 d |
| `spec-gate.sh` | `core/scripts/` | [A2](05-steps/a2-schema-and-gate.md) | 1 d |
| emitter front end + `emitters/{claude,grok}.sh` | mono root | [A3](05-steps/a3-emitters.md) | 3–5 d |
| 13 × `*.workflow.toml` | per pack | [A1](05-steps/a1-pilot-eviction.md) + [A4](05-steps/a4-migrate-workflows.md) | 1–2 wk |
| ~154 eviction scripts + bats | per pack | [A5](05-steps/a5-evict-remaining.md) | 2–3 wk |
| 25 command files (17 explicit + 8 both) | per pack `commands/` | [B12](05-steps/b12-split-commands.md) | 2–3 d |
| 7 × `plugin.json` | per pack | [B4](05-steps/b4-repos-and-marketplace.md), [B7](05-steps/b7-extract-core.md) | — |
| `marketplace.json` | mono root | [B4](05-steps/b4-repos-and-marketplace.md) | — |
| 5 × `hooks/hooks.json` + 8 handlers (1 extracted from inline JSON) | per pack | [B8](05-steps/b8-migrate-hooks.md) | 2–3 d |
| `.githooks/` sync + `core.hooksPath`; `post-rebase` → `post-rewrite` | plan-lifecycle | [B8](05-steps/b8-migrate-hooks.md) | — |
| `core/rules/quill.md` | `core/rules/` | [B7](05-steps/b7-extract-core.md) | — |
| 20 × `upstream.lock` + `hardening/NOTES.md` | `packs/vendor/` | [B11](05-steps/b11-vendor-tier.md) | 1 wk |
| `archetypes/*.yaml` | mono root | [B14](05-steps/b14-archetypes.md) | 3–5 d |
| `script-assign.mjs` (reproduces [§9.6](#96-scripts--the-derived-assignment)) | `core/scripts/` | [B6](05-steps/b6-doctor-and-split.md) | — |

## 9.9 What still needs your call

| # | Decision | Blocks |
|---|---|---|
| ~~1~~ | ~~7 unassigned scripts~~ — **resolved 2026-08-15**, see [§9.6](#96-scripts--the-derived-assignment). All 105 are assigned; one is retired | — |
| 2 | **Grok workflow scope** — `~/.grok/workflows/` (once per machine, kills H3) or `<repo>/.grok/workflows/` (per project, keeps it) | [B9](05-steps/b9-extract-knowledge.md) |
| 3 | **Which 25 skills become commands** — the tally is settled, the per-skill mapping is not published | [B12](05-steps/b12-split-commands.md) |
| 4 | The three from [B4](05-steps/b4-repos-and-marketplace.md): repo visibility · GitHub handle · install scope per pack | [B4](05-steps/b4-repos-and-marketplace.md) |
| 5 | The two unsourced premises in [§5.2](04-decisions.md#52-open) — Xcode ACP, `xcode-build-expert` | [B10](05-steps/b10-extract-remaining-packs.md) |

---

## 9.10 Now → target, in one picture

```mermaid
graph LR
  subgraph NOW["Today — one repo, 805 tracked files under .claude/"]
    N1["71 skills"]
    N2["13 .js + 13 .rhai<br/>hand-written, diverged"]
    N3["61 scripts + 44 libs"]
    N4["5 hooks in settings.json"]
    N5["6 rules files"]
    N6["20 pfw symlinks"]
  end
  subgraph TGT["Target"]
    T1["68 skills in 7 packs<br/>+ 3 project-local"]
    T2["13 *.workflow.toml<br/>+ generated dialects"]
    T3["105 files across 7 packs<br/>core: 20"]
    T4["core/hooks/hooks.json"]
    T5["core/rules/{claude,grok,quill}.md"]
    T6["packs/vendor/ — forked"]
  end
  N1 -->|"B3 declare · B7–B10 extract"| T1
  N2 -->|"A0–A4 author + emit"| T2
  N3 -->|"B1 break edges · B7–B10"| T3
  N4 -->|"B8"| T4
  N5 -->|"B7"| T5
  N6 -->|"B11"| T6
```

---

**Reads:** [Rec B — pack decomposition](03-recommendations/B-pack-repos.md) ·
[Rec G — repo topology](03-recommendations/G-repo-and-marketplace-topology.md) ·
[§8 — native mechanisms](08-native-mechanisms.md) ·
[F5 — the shared-script layer](02-findings/05-shared-script-layer.md)
**Supersedes:** [F1](02-findings/01-multi-runtime.md)'s plugin constraint ·
[Rec B](03-recommendations/B-pack-repos.md)'s delivery split ·
[H3](audit/02-design-holes.md)'s scope
