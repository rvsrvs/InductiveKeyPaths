# coding-standards split

> **Release:** patch
> **Landed:** 0.3.14
> **Design:** `docs/specs/2026-07-29-coding-standards-split-design.md`
> **Tracks:** git-bug family `standards-split` — umbrella `4f5fade`; children `b2ce1b4` B1 ·
> `cbd3eee` B2 · `82de716` B3 · `ce5a3ec` B4 · `13af9a4` B5 · `624ed0f` B6 · `4dc5068` B7 ·
> `4ef5726` B8 · `6ca3034` B9 · `e5624a2` B10. Closes `0af15c9`, `1b00d83`.

---

## Overview

The `coding-standards` skill's `description:` scopes it to "Swift coding style rules", but its
`references/` tree has silently accumulated **four-plus distinct file-format standards domains**
under one flat, globally-numbered list with permanent gaps (`01–19`, `97–99`; missing
`10/11/14/15/16`). This conflation is the root cause of two open bugs — `0af15c9` (permanent
numbering gaps) and `1b00d83` (the `SKILL.md` index cannot track the non-Swift topic refs
17/18). Even within Swift, Embedded, UI/SwiftUI, and Macros carry differing standards and
deserve distinct hierarchies.

This plan reorganizes `coding-standards` into a **hub skill**: `references/` becomes per-format
subtrees, each numbered locally from `01`, and `SKILL.md` becomes a **navigation map** that
routes a consumer to exactly the format (and sub-format) they need. It adds the one intentional
net-new content — a real `swift/ui/` hierarchy sourced from `xcode-integration:swiftui-specialist`
— and one intentional net-new rule: a single interpreter/scripting-language policy (bash-5
standard; JavaScript harness-only; no Python/Perl) enforced by a deterministic guard wired into
**both** the `git-commit` non-Swift gate and a `PreToolUse` hook.

This is a **tooling/meta plan**: it touches only `.claude/` skills, scripts, hooks, and
markdown, plus repo-wide citation text in `CLAUDE.md`, `AGENTS.md`, `plans/`, and `CHANGELOG.md`.
**No Swift library sources, no `Package.swift` changes.**

The reorg is coherent only if it arrives whole — a half-moved tree leaves dangling citations —
so it lands as a **single plan, one release, one merge** covering the umbrella + B1–B10.

Each phase traces to a bug in the `standards-split` family:

| Bug | Phase |
|---|---|
| `6ca3034` B9 | Phase 1 — Scaffold: `SKILL.md` map + broadened description + subtree skeleton |
| `ce5a3ec` B4 | Phase 2 — `swift/core/` |
| `13af9a4` B5 | Phase 3 — `swift/embedded/` |
| `4dc5068` B7 | Phase 4 — `swift/macros/` |
| `624ed0f` B6 | Phase 5 — `swift/ui/` (authored from `swiftui-specialist`) |
| (Swift hub, umbrella `4f5fade`) | Phase 6 — `swift/testing/` |
| `b2ce1b4` B1 | Phase 7 — `bash/` |
| `cbd3eee` B2 | Phase 8 — `workflow/` (+ JS-harness-only prose) |
| `82de716` B3 | Phase 9 — `context/` |
| `4ef5726` B8 | Phase 10 — `governance/` |
| `e5624a2` B10 | Phase 11 — scripting-language policy + guard + `PreToolUse` hook (covers B2's JS facet) |
| `0af15c9`, `1b00d83` | Phase 12 — repo-wide citation sweep (also closed structurally by the reorg) |

---

## Non-Goals

- Splitting `coding-standards` into separate top-level skills (rejected — hub-with-map chosen; D1).
- Redirect stubs at the old `references/NN-*.md` paths (rejected — clean sweep instead; D6).
- New Swift/Bash/workflow **rules** beyond what exists today. The only intentional net-new
  additions are (a) `swift/ui/` content sourced from Apple guidance and (b) the
  interpreter/scripting-language policy + its guard, which largely codifies the bash-5 rule
  already in `CLAUDE.md`.
- Guarding interpreters beyond bash-5 / JavaScript / Python / Perl (e.g. Ruby) — added later if
  drift appears; the guard is structured to extend.
- Any Swift library or `Package.swift` change; the library must build and test identically after.
- Rewriting the standards **content** itself — this is a reorganization; rules move verbatim
  except the two net-new additions above.

---

## Unchanged Behaviors

Explicit regression contract — these must behave identically after this plan:

- `coding-standards` still triggers for Swift style/naming/comment/exception questions — the
  description is **broadened, never narrowed** (D9).
- The `SKILL.md` **Step-1 capability detection** (Embedded flag, macro targets) is preserved.
- Every existing standards **rule** survives verbatim; `git mv` preserves file history. Only
  file _paths_ and _local numbering_ change (plus the two net-new additions).
- `check-doc-links.sh` and `check-agents-claude-sync.sh` stay **green at every phase gate** — no
  dangling relative link is ever committed (D7).
- The `git-commit` gates keep their current behavior; the new scripting-language guard is
  **additive** to the non-Swift gate.
- No Swift source or `Package.swift` is touched; `BuildProject` and `RunAllTests` are unaffected.
- Plan-label resolution (Dewey + date-slug, git-bug + file fallback) is unaffected — the sweep
  rewrites citation **text**, never plan labels or tag trailers.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Citation sweep misses a bare mention or breaks a relative link | Med | Per-phase relative-link fixes (D7) keep `check-doc-links.sh` green each gate; Phase 12 gates on a clean repo-wide grep **and** `check-doc-links.sh` + `check-agents-claude-sync.sh` |
| Rewriting historical `CHANGELOG`/landed plans falsifies the record | Med | User-chosen (D6); rewrite only the path token, preserve surrounding wording; the sweep is mechanical and greppable so the change is auditable |
| `git mv` of nested Dewey-numbered macro files (`4.4.x`) loses history or breaks intra-file cross-refs | Med | Use `git mv` (history preserved); after each move, grep the moved subtree for intra-subtree links and fix; `check-doc-links.sh` gate |
| `swift/ui/` content sourced from external `swiftui-specialist` over-scopes into a tutorial | Med | Scope to _standards_ at the altitude of sibling subtrees; cite the source; `skill-review` gate |
| Broadened `description:` over-triggers | Med | WHEN-scoped phrasing (D9); `/context-review` gate in Phase 13 |
| `PreToolUse` hook false-positives block legitimate `.js`/`.py` use | Med | Hook scoped to tracked-write of a non-harness `.js` and `python`/`perl` invocations; `governance/` exception path documented; hook has its own test/fixture |
| Large phase count risks a partial landing | Low | Single plan, single merge (design doc: lands whole); `plan-implement` drives all phases; the sweep phase is the atomicity keystone |

---

## Global Constraints

Project-wide invariants every phase must respect (adapted for a tooling/meta plan):

- **No Swift or `Package.swift` changes** — this plan is `.claude/` + repo markdown only.
- All scripts start with the brew bash-5 shebang `#!/opt/homebrew/bin/bash`; never `mapfile` in
  a raw Bash-tool call (use `while IFS= read -r`); guard a non-empty list before any
  `--fix`/`rm`/expansion (CLAUDE.md hard rules).
- Mechanism belongs in scripts, judgment in agents (repeatable-process principle); routing
  decisions get `route-verify` fixtures.
- Changed scripts pass `shellcheck` + `shfmt -d` + their `bats` suite + `script-review`; changed
  skills pass `skill-review`; changed markdown passes `markdownlint` + `check-doc-links.sh`;
  changed workflow `.js` passes `node --check` + `workflow-review`; `CLAUDE.md`/`AGENTS.md`
  changes pass `check-agents-claude-sync.sh`.
- Zero-warnings discipline: a `shellcheck`/`markdownlint`/`vale`-error violation is a failure.
- **Dogfooding:** the plan's own new scripts, hook, and docs must satisfy the standards it ships
  — its scripts carry the bash-5 shebang and pass `check-scripting-language-policy.sh`; its doc
  additions are reachable from the new navigation map. If the plan can't pass its own guard, it
  isn't done.

---

## Phases at a Glance

| # | Title | Delivers | Bug |
|---|---|---|---|
| 0 | Housekeeping | Clean tree, orient, confirm max tag | — |
| 1 | Scaffold: map + description + skeleton | `SKILL.md` navigation routing table, WHEN-scoped broadened `description:`, empty per-format subtree skeleton with per-subtree `README.md` | `6ca3034` B9 |
| 2 | `swift/core/` | Core Swift refs moved + locally renumbered | `ce5a3ec` B4 |
| 3 | `swift/embedded/` | Embedded Swift refs moved | `13af9a4` B5 |
| 4 | `swift/macros/` | Macro-development refs (incl. nested `4.4.x`) moved | `4dc5068` B7 |
| 5 | `swift/ui/` | NEW SwiftUI standards from `swiftui-specialist` | `624ed0f` B6 |
| 6 | `swift/testing/` | All `09-Testing/*` moved together | umbrella `4f5fade` |
| 7 | `bash/` | Script-development refs moved | `b2ce1b4` B1 |
| 8 | `workflow/` | Workflow-route refs moved + JS-harness-only prose | `cbd3eee` B2 |
| 9 | `context/` | Context-engineering + verification-loop refs moved | `82de716` B3 |
| 10 | `governance/` | Exception process + trailers moved | `4ef5726` B8 |
| 11 | Scripting-language policy + guard + hook | `check-scripting-language-policy.sh` (bats) + `PreToolUse` hook + CLAUDE.md hard lines + prose | `e5624a2` B10 |
| 12 | Repo-wide citation sweep | Every old `references/NN-*.md` citation rewritten; clean grep; links green | `0af15c9`, `1b00d83` |
| 13 | Docs, PROJECT.md, CHANGELOG | PROJECT.md/skill updates, CHANGELOG, `/context-review`, `skill-review` on the hub | — |
| 14 | Commit & Tag | Land-time computed **minor** tag on the master merge commit | — |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Hub skill with a navigation map | Four+ formats conflated under one Swift-scoped skill | (a) split into separate top-level skills; (b) one hub skill + map | One hub; `references/` per-format subtrees; `SKILL.md` is the map |
| D2 | Numbering restarts locally per subtree | Global list has permanent gaps (`10/11/14/15/16`) | (a) keep global renumbered; (b) restart at `01` inside each subtree | Restart locally; kills gaps (closes `0af15c9`) |
| D3 | Swift is itself a hub | Embedded/UI/Macros carry differing Swift standards | (a) one flat `swift/`; (b) `swift/{core,embedded,ui,macros,testing}` | Swift sub-hub with five subtrees |
| D4 | Scaffold (B9) lands first | Map must exist before content has slots to move into | (a) move first, index after; (b) map/skeleton first, fill after | Map + description + skeleton first; later phases fill defined slots |
| D5 | Scripting-language policy enforced at commit-gate **and** `PreToolUse` | Drift observed toward `python`/`perl`/non-harness `.js` | (a) commit-gate only; (b) commit-gate + authoring-time hook | Both: `check-scripting-language-policy.sh` in the non-Swift gate **and** a `PreToolUse` hook |
| D6 | Repo-wide sweep rewrites **all** citations incl. history | 89 citations across 33 files; 32 in `CHANGELOG.md` | (a) live consumer docs only; (b) everything incl. `CHANGELOG`/landed plans | Everything; no redirect stubs (design doc criterion 6, literal) |
| D7 | Per-phase link integrity, deferred bare-mention sweep | Per-bug phases move files before the final sweep | (a) accept intermediate dangling links; (b) fix resolvable links per phase, batch bare mentions | Each move phase fixes resolvable relative `*.md` links; bulk bare-mention grep-sweep batched into Phase 12 |
| D8 | Testing consolidated under `swift/testing/` | `09-Testing/` includes macro-testing | (a) split macro-testing under `swift/macros/`; (b) all under `swift/testing/` | All under `swift/testing/` (macro-testing co-located with general testing) |
| D9 | Broadened `description:` uses WHEN-scoped phrasing | Must cover all formats without over-triggering | (a) broad coverage list; (b) broad coverage + tight WHEN-clauses | WHEN-scoped phrasing (matches context-review description discipline) |
| D10 | `governance/` shared once by the hub | Exception process + trailers are cross-cutting | (a) duplicate per subtree; (b) one shared subtree | One `governance/` subtree referenced once by the hub |

### D1 — Hub skill with a navigation map

`coding-standards` stays the single entry skill. `references/` is reorganized into per-format
subtrees; `SKILL.md` becomes the navigation map — one discovery point, shared governance living
once at the hub. Separate top-level skills were rejected because they fragment discovery and
duplicate the shared exception process/trailers.

### D2 — Numbering restarts locally per subtree

Each subtree numbers its own files from `01` (`swift/core/01-…`, `bash/01-…`). This eliminates
the permanent global gaps that bug `0af15c9` names, and removes the incentive to reserve global
slots across unrelated formats.

### D3 — Swift is itself a hub

Swift is subdivided into `swift/{core, embedded, ui, macros, testing}`. Embedded, UI/SwiftUI,
and Macros carry materially different standards and stay distinct so a consumer editing an
Embedded target or a macro target is routed only to its matching sub-format.

### D4 — Scaffold (B9) lands first

The `SKILL.md` navigation map + broadened description + empty subtree skeleton land first as
scaffolding (Phase 1), authored against the _target_ layout. Subsequent phases move each
hierarchy's content into the slot the map already defines. The map is a **routing table keyed by
task → hierarchy directory**, so it does not itself contain dangling per-file `*.md` links; each
subtree carries a `README.md` from Phase 1 so the map's targets exist immediately.

### D5 — Scripting-language policy enforced at commit-gate and `PreToolUse`

One policy, three facets: (a) scripting standardizes on brew **bash-5** (`#!/opt/homebrew/bin/bash`);
(b) **JavaScript** only for harness code (`.claude/workflows/*.js`) — else HALT; (c) **Python /
Perl / other interpreters** are not used for scripting or ad-hoc terminal commands — HALT unless
approved via a `governance/` exception. It is documented as prose hard rules (in `bash/` and
`workflow/`, plus `CLAUDE.md` hard-constraint lines) **and** enforced by a single deterministic
guard, `.claude/scripts/check-scripting-language-policy.sh` (bash-5, bats-tested), wired into the
`git-commit` non-Swift gate **and** a `PreToolUse` hook that blocks a non-harness `.js` write or
a `python`/`perl` invocation at authoring time.

### D6 — Repo-wide sweep rewrites all citations including history

The migration is a single repo-wide sweep rewriting every reference to an old
`references/NN-*.md` path — in skills, `PROJECT.md`, `CLAUDE.md`, `AGENTS.md`, `plans/`, **and
`CHANGELOG.md`** — to the new subtree paths. No redirect stubs. The user chose to rewrite
historical records too (rather than freezing them) so a repo-wide grep for an old path returns
empty (design doc criterion 6, literal). The rewrite touches only the path token; surrounding
wording is preserved, keeping the change mechanical and auditable.

### D7 — Per-phase link integrity, deferred bare-mention sweep

Per-bug phases move files before the final sweep, which would otherwise leave dangling links
between phases. To keep the "never dangling" invariant at every gate: each move phase fixes
every **resolvable relative `*.md` link** to files it moves (chiefly inside `SKILL.md` itself),
so `check-doc-links.sh` stays green per phase. The bulk of citations are **bare-mention prose**
(`coding-standards → references/NN-*.md`) that `check-doc-links.sh` does not police; those are
batched into the Phase 12 repo-wide sweep whose gate asserts a clean grep.

### D8 — Testing consolidated under `swift/testing/`

All of `09-Testing/*` (including `02-MacroTesting.md` and `02-MacroTesting/10-Recording.md`)
moves together under `swift/testing/`. Macro-testing is co-located with general Swift Testing
standards rather than split into `swift/macros/`, keeping the testing domain one hierarchy.

### D9 — Broadened `description:` uses WHEN-scoped phrasing

The `description:` broadens from "Swift coding style rules" to cover Swift, Bash, workflow-JS,
and context/markdown standards, but keeps tight WHEN-clauses so it triggers only on genuine
standards questions — matching the project's WHEN-only description discipline enforced by
`/context-review`.

### D10 — `governance/` shared once by the hub

The exception process and the `97/98/99` trailers move into a single `governance/` subtree
referenced once by the hub, shared across all hierarchies rather than duplicated per subtree.

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean tree on `wt/slot3`, orient from the plan ledger, and verify the current max tag
before starting work.

### Prerequisites

The `standards-split` git-bug family exists (umbrella `4f5fade` + B1–B10); the design spec
`docs/specs/2026-07-29-coding-standards-split-design.md` is committed.

### Steps

1. Run the worktree pre-flight (`enforce-worktree-branch.sh --preflight --rebase`); HALT if non-zero.
2. `git status` — confirm the working tree is clean (this plan file + INDEX row are the only additions).
3. Confirm the current max tag: `git tag --sort=-v:refname | head -1` (record it; the land-time minor bump is computed from it).
4. Orient: run `plan-project.sh ready` (or the file-checklist fallback) and confirm no other plan is in-progress on this branch.

### Checklist

- [x] Worktree pre-flight passed on `wt/slot3`
- [x] Working tree clean apart from this plan's own files
- [x] Current max tag recorded
- [x] No other in-progress plan on this branch

---

## Phase 1 — Scaffold: navigation map + broadened description + subtree skeleton (`6ca3034` B9)

### Goal

Author `SKILL.md`'s navigation routing table and WHEN-scoped broadened `description:` against
the _target_ subtree layout, and create the empty per-format subtree skeleton with a per-subtree
`README.md` — the scaffolding all later phases fill.

### Interfaces

- **Consumes:** the current `SKILL.md` (flat topic index, Step-1 capability detection); the target layout from the design spec.
- **Produces:** a `SKILL.md` routing table (task → hierarchy); a broadened WHEN-scoped `description:`; `references/{swift/{core,embedded,ui,macros,testing},bash,workflow,context,governance}/README.md` stubs.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Create the subtree skeleton directories, each with a short `README.md` naming the hierarchy
   and what lives there (so the map's targets exist immediately; D4/D7):
   `references/swift/{core,embedded,ui,macros,testing}/README.md`, `references/{bash,workflow,context,governance}/README.md`.
2. Rewrite the `SKILL.md` index as the **navigation routing table** (D9 map format — routing
   table, keyed by editing/task → hierarchy directory):

   | Editing / task | Hierarchy |
   |---|---|
   | `.swift` production/source | `swift/` → `core`, plus `embedded` (Embedded), `ui` (SwiftUI), `macros` (macro targets) |
   | `.swift` tests | `swift/testing/` |
   | `.sh` shell script | `bash/` |
   | `.claude/workflows/*.js` | `workflow/` |
   | skill / `CLAUDE.md` / markdown / context authoring | `context/` |
   | requesting a standards exception; trailers | `governance/` |

3. State the convention (B9): _every file format the standards know about gets its own reference
   hierarchy; consult the map to find yours._
4. Preserve the existing **Step-1 capability detection** section verbatim.
5. Broaden the `description:` with WHEN-scoped phrasing covering Swift, Bash, workflow-JS, and
   context/markdown standards (D9) — tight WHEN-clauses, not a bare coverage list.

### Checklist

- [x] Subtree skeleton created; each subtree has a `README.md` reachable from the map
- [x] `SKILL.md` navigation routing table routes each listed file-format/task to exactly one hierarchy
- [x] Convention statement present (every format → its own hierarchy)
- [x] Step-1 capability detection preserved verbatim
- [x] `description:` broadened, WHEN-scoped (Swift/Bash/workflow-JS/context)
- [x] `markdownlint` clean; `check-doc-links.sh` green (map targets exist)
- [x] `skill-review` run on `coding-standards`; findings fixed

---

## Phase 2 — `swift/core/` (`ce5a3ec` B4)

### Goal

Establish the base of the Swift hub: move the core-Swift references into `swift/core/`,
renumbered locally from `01`.

### Interfaces

- **Consumes:** `references/{01-QuickReference,02-CodeOrganization,06-TypeSafety,07-MemoryManagement,08-ErrorHandling,13-SyntaxTargetOrganization}.md`.
- **Produces:** `references/swift/core/01-…` … locally renumbered, no gaps.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` each core-Swift reference into `references/swift/core/`, renumbering locally from
   `01` (contiguous, no gaps; D2).
2. Fix every resolvable relative `*.md` link to the moved files inside `SKILL.md` and within the
   moved files themselves (D7).
3. Update the `swift/core/README.md` to list its contents.

### Checklist

- [x] Core-Swift refs moved to `swift/core/`, renumbered `01…` contiguous
- [x] Resolvable relative links to moved files fixed (`SKILL.md` + intra-subtree)
- [x] Verified by — `check-doc-links.sh` green (no dangling `*.md` link)
- [x] `markdownlint` clean on changed markdown
- [x] `markdown-review` clean on moved reference markdown

---

## Phase 3 — `swift/embedded/` (`13af9a4` B5)

### Goal

Move Embedded Swift into its own sub-format hierarchy under Swift.

### Interfaces

- **Consumes:** `references/03-EmbeddedSwift.md` and `references/03-EmbeddedSwift/*` (`01-TypeRestrictions` … `04-AdvancedRestrictions`).
- **Produces:** `references/swift/embedded/` with a local `01…` numbering (the overview file + its sub-restrictions).

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` the Embedded overview file and its directory contents into `references/swift/embedded/`, renumbered locally.
2. Fix resolvable relative links (`SKILL.md` capability-detection routing + intra-subtree).
3. Update `swift/embedded/README.md`.

### Checklist

- [x] Embedded overview + sub-restriction files moved to `swift/embedded/`, renumbered locally
- [x] Step-1 capability detection routing points at `swift/embedded/`
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` clean
- [x] `markdown-review` clean on moved reference markdown

---

## Phase 4 — `swift/macros/` (`4dc5068` B7)

### Goal

Move Macro development (including the nested `02-SwiftSyntaxCodeGeneration/` Dewey-numbered
`4.4.x` files) into its own sub-format hierarchy under Swift.

### Interfaces

- **Consumes:** `references/04-MacroDevelopment.md` and `references/04-MacroDevelopment/*` — including `02-SwiftSyntaxCodeGeneration.md`, the nested `02-SwiftSyntaxCodeGeneration/4.4.1…4.4.8` files, `02b-SwiftSyntaxBestPractices`, `03-FormattingStandards`, `04-InliningStandards`, `05-MacroLimitations`, `06-FunctionParameterFormatting`.
- **Produces:** `references/swift/macros/` with local numbering; the nested code-generation subtree preserved.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` the macro-development overview + directory (including the nested
   `02-SwiftSyntaxCodeGeneration/` tree) into `references/swift/macros/`, renumbering the
   top level locally; preserve the nested code-generation tree structure.
2. Audit the moved subtree for intra-file cross-references (the `4.4.x` files reference each
   other and the parent) and fix any that break.
3. Fix resolvable relative links in `SKILL.md` (capability-detection macro routing).
4. Update `swift/macros/README.md`.

### Checklist

- [x] Macro refs (incl. nested `4.4.x`) moved to `swift/macros/`, top level renumbered locally
- [x] Nested code-generation subtree intact; intra-subtree cross-refs fixed
- [x] Step-1 capability detection routing points at `swift/macros/`
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` clean
- [x] `markdown-review` clean on moved reference markdown (nested `4.4.x` cross-refs)

---

## Phase 5 — `swift/ui/` authored from `swiftui-specialist` (`624ed0f` B6)

### Goal

Populate `swift/ui/` with **real** SwiftUI standards sourced from the
`xcode-integration:swiftui-specialist` guidance — not a stub. This is the plan's one net-new
Swift content.

### Interfaces

- **Consumes:** the `xcode-integration:swiftui-specialist` skill guidance (external plugin; consult it during implementation — content is not on local disk).
- **Produces:** `references/swift/ui/01-…` real SwiftUI standards at the altitude of sibling subtrees.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Consult `xcode-integration:swiftui-specialist` for the authoritative SwiftUI best-practice
   topics (Animatable, Environment, Equatable on `@Observable`, `ForEach`/`List` identity,
   localization, soft-deprecated APIs).
2. Author `swift/ui/` standards files scoped to _standards_ (do-this/not-that rules at the same
   altitude as `swift/core/`), citing the source; do **not** reproduce a tutorial.
3. Number locally from `01`; wire the files into the `swift/ui/README.md` and ensure they are
   reachable from the `SKILL.md` map.

### Checklist

- [x] `swift/ui/` contains real SwiftUI standards derived from `swiftui-specialist` (not a stub)
- [x] Scoped to standards altitude; source cited; no tutorial sprawl
- [x] Files reachable from the `SKILL.md` map via `swift/ui/README.md`
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` + `vale` (error-only) clean; `skill-review` on `coding-standards`

---

## Phase 6 — `swift/testing/` (Swift hub; umbrella `4f5fade`)

### Goal

Move all of `09-Testing/*` together into `swift/testing/` (D8 — macro-testing stays co-located).

### Interfaces

- **Consumes:** `references/09-Testing/01-General.md`, `09-Testing/02-MacroTesting.md`, `09-Testing/02-MacroTesting/10-Recording.md`.
- **Produces:** `references/swift/testing/` with local numbering; the recording sub-file preserved.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` all `09-Testing/*` (general + macro-testing + `10-Recording.md`) into `references/swift/testing/`, renumbered locally, preserving the macro-testing/recording nesting.
2. Fix resolvable relative links (`SKILL.md` testing routing + intra-subtree). Note the
   `10-Recording.md` §10.5 reference in `CLAUDE.md` is a bare mention handled in the Phase 12 sweep.
3. Update `swift/testing/README.md`.

### Checklist

- [x] All `09-Testing/*` moved to `swift/testing/`, renumbered locally; recording sub-file preserved
- [x] `SKILL.md` `.swift` tests routing points at `swift/testing/`
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` clean
- [x] `markdown-review` clean on moved reference markdown

---

## Phase 7 — `bash/` (`b2ce1b4` B1)

### Goal

Separate Bash/shell-script standards into their own reference hierarchy.

### Interfaces

- **Consumes:** `references/05-ScriptDevelopment.md`.
- **Produces:** `references/bash/01-…`.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` `05-ScriptDevelopment.md` into `references/bash/`, renumbered locally from `01`
   (split into topic files only if the single file is unwieldy — otherwise keep as `01`).
2. Fix resolvable relative links (`SKILL.md` `.sh` routing + citing skills' relative links).
3. Update `bash/README.md`. (The bash-5 scripting-standard prose is added in Phase 11.)

### Checklist

- [x] Script-development refs moved to `bash/`, renumbered locally
- [x] `SKILL.md` `.sh` routing points at `bash/`
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` clean
- [x] `markdown-review` clean on moved reference markdown

---

## Phase 8 — `workflow/` (`cbd3eee` B2)

### Goal

Separate workflow/JavaScript standards into their own reference hierarchy and add the
JS-is-harness-only prose (the deterministic guard for this facet lands in Phase 11).

### Interfaces

- **Consumes:** `references/17-WorkflowRouteDiscipline.md`.
- **Produces:** `references/workflow/01-…` + a JS-harness-only hard-rule prose section.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` `17-WorkflowRouteDiscipline.md` into `references/workflow/`, renumbered locally.
2. Add a prose hard-rule section: **JavaScript is used only for harness code**
   (`.claude/workflows/*.js`); any other `.js` use → HALT (cross-references the Phase 11 guard).
3. Fix resolvable relative links (`SKILL.md` `.js` routing + citing skills).
4. Update `workflow/README.md`.

### Checklist

- [x] Workflow-route refs moved to `workflow/`, renumbered locally
- [x] JS-harness-only hard-rule prose present (cross-refs the Phase 11 guard)
- [x] `SKILL.md` `.claude/workflows/*.js` routing points at `workflow/`
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` clean
- [x] `markdown-review` clean on moved reference + net-new JS-harness-only prose

---

## Phase 9 — `context/` (`82de716` B3)

### Goal

Separate the LLM/context-engineering/markdown meta-standards into their own reference hierarchy.

### Interfaces

- **Consumes:** `references/18-ContextEngineering.md`, `references/19-VerificationLoops.md`.
- **Produces:** `references/context/01-…`.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` `18-ContextEngineering.md` and `19-VerificationLoops.md` into `references/context/`, renumbered locally (`01`, `02`).
2. Fix resolvable relative links (`SKILL.md` context routing + citing skills; note the many
   `§18.5`/`§19.x` bare mentions across skills/plans are handled in the Phase 12 sweep).
3. Update `context/README.md`.

### Checklist

- [x] Context/verification refs moved to `context/`, renumbered locally
- [x] `SKILL.md` context-authoring routing points at `context/`
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` clean
- [x] `markdown-review` clean on moved reference markdown

---

## Phase 10 — `governance/` (`4ef5726` B8)

### Goal

Move the cross-cutting governance (exception process + trailers) into a single `governance/`
subtree referenced once by the hub (D10).

### Interfaces

- **Consumes:** `references/12-ExceptionProcess.md`, `references/97-References.md`, `references/98-Appendices.md`, `references/99-RevisionHistory.md`.
- **Produces:** `references/governance/` with local numbering; a single hub reference to it.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `git mv` the exception process + `97/98/99` trailers into `references/governance/`, renumbered locally.
2. Reference `governance/` once from the `SKILL.md` map (exception requests + trailers row).
3. Fix resolvable relative links; update `governance/README.md`.
4. Confirm `references/` root now contains **only** the per-format subtrees — no flat `NN-*.md` remain at the root (design doc criterion 1).

### Checklist

- [x] Exception process + trailers moved to `governance/`, renumbered locally
- [x] Hub references `governance/` exactly once
- [x] `references/` root contains only per-format subtrees (no flat `NN-*.md`)
- [x] Verified by — `check-doc-links.sh` green
- [x] `markdownlint` clean
- [x] `markdown-review` clean on moved reference markdown

---

## Phase 11 — Scripting-language policy + guard + `PreToolUse` hook (`e5624a2` B10)

### Goal

Codify the one interpreter/scripting-language policy (three facets) as prose hard rules +
`CLAUDE.md` hard-constraint lines, and enforce it with a single deterministic guard wired into
**both** the `git-commit` non-Swift gate **and** a `PreToolUse` hook (D5). Covers B2's JS facet.

### Interfaces

- **Consumes:** the `bash/` and `workflow/` hierarchies (Phases 7–8); the `git-commit` non-Swift gate (`markdown-gate.sh` / commit pre-flight); the `.claude/hooks/` directory + `settings.json` hook registration.
- **Produces:** `.claude/scripts/check-scripting-language-policy.sh` (bash-5, bats-tested); a `PreToolUse` hook; `CLAUDE.md` hard-constraint lines; prose facets in `bash/` + `workflow/`.

### Prerequisites

Phases 7 (`bash/`) and 8 (`workflow/`) checklists all `[x]`.

### Steps

1. Author `.claude/scripts/check-scripting-language-policy.sh` (`#!/opt/homebrew/bin/bash`) that,
   over tracked files, fails on: (a) a script lacking the bash-5 shebang; (b) any `.js` outside
   `.claude/workflows/`; (c) any tracked `.py`/`.pl`. Structure it to extend to other interpreters.
2. Add a `bats` suite under `.claude/scripts/tests/` asserting the guard fails on a planted
   `.js` outside `.claude/workflows/`, a planted `.py`/`.pl`, and a script missing the shebang;
   and passes on the clean tree (design doc criterion 5).
3. Wire the guard into the `git-commit` non-Swift gate.
4. Add a `PreToolUse` hook (registered in `settings.json`) that blocks a non-harness `.js` write
   or a `python`/`perl` invocation at authoring time; document the `governance/` exception path.
   Give the hook its own fixture/test.
5. Document the three facets as prose hard rules in `bash/` (bash-5 standard) and `workflow/`
   (JS-harness-only), and add the `CLAUDE.md` hard-constraint line(s) for the policy.

### Checklist

- [x] `check-scripting-language-policy.sh` created (bash-5 shebang; extensible)
- [x] Verified by — `bats` suite: guard fails on planted `.js` outside `.claude/workflows/`, planted `.py`/`.pl`, and missing-shebang script; passes on clean tree
- [x] Guard wired into the `git-commit` non-Swift gate
- [x] `PreToolUse` hook registered + blocks non-harness `.js`/`python`/`perl`; exception path documented; hook fixture/test present
- [x] Prose facets present in `bash/` + `workflow/`; `CLAUDE.md` hard-constraint line added
- [x] `shellcheck` + `shfmt -d` clean; `script-review` on the guard; `check-agents-claude-sync.sh` green (CLAUDE.md touched)
- [x] The plan's own scripts pass `check-scripting-language-policy.sh` (dogfood)

---

## Phase 12 — Repo-wide citation sweep (`0af15c9`, `1b00d83`)

### Goal

Rewrite **every** old `references/NN-*.md` citation across the repo to its new subtree path —
including `CHANGELOG.md` and landed plan files (D6) — with no redirect stubs, so a repo-wide grep
for an old path returns empty and all doc-integrity gates are green. Structurally closes the
numbering-gap bug (`0af15c9`) and the untrackable-index bug (`1b00d83`).

### Interfaces

- **Consumes:** the ~89 citations across ~33 files (skills, `PROJECT.md`, `CLAUDE.md`, `AGENTS.md`, `plans/*`, `CHANGELOG.md`); the old→new path map established by Phases 2–10.
- **Produces:** a fully migrated citation set; a clean grep; green `check-doc-links.sh` + `check-agents-claude-sync.sh`.

### Prerequisites

Phases 2–10 checklists all `[x]` (every target path exists) and Phase 11 (final CLAUDE.md hard lines settled).

### Steps

1. Build the authoritative old→new path map from the completed moves (e.g.
   `references/17-WorkflowRouteDiscipline.md` → `references/workflow/01-…`;
   `references/18-ContextEngineering.md` → `references/context/01-…`; §-anchors updated to the
   new local numbering).
2. Sweep every citing file (skills, `PROJECT.md`, `CLAUDE.md`, `AGENTS.md`, `plans/*`,
   `CHANGELOG.md`), rewriting only the path token and preserving surrounding wording. Use a
   bash-5 script over a `while IFS= read -r` file list (never `mapfile` in a raw call; guard
   non-empty before any mutating expansion).
3. Verify: a repo-wide grep finds **no** live citation of an old `references/NN-*.md` path.
4. Run `check-doc-links.sh` and `check-agents-claude-sync.sh`; both green.

### Checklist

- [x] Old→new path map complete (paths + §-anchors)
- [x] Every citing file rewritten (skills, PROJECT.md, CLAUDE.md, AGENTS.md, plans, CHANGELOG); wording preserved
- [x] Verified by — repo-wide grep finds no live old `references/NN-*.md` citation (design doc criterion 6)
- [x] Verified by — `check-doc-links.sh` green **and** `check-agents-claude-sync.sh` green
- [x] No redirect stubs left at old paths (design doc criterion 6)
- [x] `markdownlint` clean on changed markdown; sweep script `shellcheck`/`shfmt`/`script-review` clean

---

## Phase 13 — Docs, PROJECT.md, CHANGELOG

> **Title note:** the plan template names the second-to-last phase "Exports, Docs, CHANGELOG".
> This is a tooling/meta plan with no Swift public-API exports, so no "Exports" section applies.
> Not template drift.

### Goal

Update project documentation and the skill-configuration tables, run the context-efficiency
audit, and record the CHANGELOG entry.

### Prerequisites

Phase 12 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md`: record the reorganized `coding-standards` hub + navigation map,
   the new subtree layout, the `check-scripting-language-policy.sh` guard, and the `PreToolUse` hook.
2. Update any skill bodies whose relative links changed; run `skill-review` on `coding-standards`
   (SDO/description green — design doc criterion 8).
3. Run `/context-review`; resolve all Must-fix items (CLAUDE.md stays a ≤100-line map — note the
   pre-existing >100 finding, bug `f4f3fc5`; descriptions stay WHEN-only).
4. Add a CHANGELOG entry recording the reorg (subtree layout, guard, hook, sweep); advance the
   Evolution progress table if applicable.
5. Update the `plans/INDEX.md` row if needed.

### Checklist

- [x] PROJECT.md reflects the hub, navigation map, subtree layout, guard, and hook
- [x] CLAUDE.md overview + Tools table + `coding-standards` citations reflect the new hub + subtree layout (key reference docs current)
- [x] `skill-review` clean on `coding-standards` (SDO/description green — criterion 8)
- [x] `/context-review` run; all Must-fix items resolved; descriptions WHEN-only
- [x] CHANGELOG entry added; Evolution table advanced if applicable
- [x] `markdownlint` clean; `check-doc-links.sh` + `check-agents-claude-sync.sh` green

---

## Phase 14 — Commit & Tag

### Goal

Land the plan with a land-time-computed **minor** version tag on the master merge commit.

### Prerequisites

Phase 13 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Land via `gh-pr-merge`: the concrete version is **computed at land** from origin's current max
   tag plus the declared `minor` bump (do not hard-code).
3. The land path stamps the `> **Landed:** X.Y.Z` header line + the `plan: <label>` tag trailer.
4. Confirm the tag lands on the master merge commit and `plans/INDEX.md` reflects the version.

### Checklist

- [x] Working tree clean
- [ ] Version computed at land (minor bump); not hard-coded
- [ ] Tag on the master merge commit; `> **Landed:**` header + `plan:` tag trailer stamped
- [ ] `plans/INDEX.md` Version column reflects the landed tag

---

## Open Questions

- **`swift/ui/` breadth:** how many SwiftUI standards topics from `swiftui-specialist` belong in
  the first cut (Animatable, Environment, `@Observable` Equatable, `ForEach`/`List` identity,
  localization, soft-deprecated APIs) vs. deferred? `/plan-review` should confirm the intended
  scope stays at standards altitude.
- **`PreToolUse` hook precision:** does the hook risk blocking legitimate ad-hoc `node`
  one-offs, and is a `governance/` exception the right escape hatch, or should the hook be
  advisory (warn) rather than blocking for the `python`/`perl` invocation facet?
- **History-rewrite auditability (D6):** should the CHANGELOG carry a one-line note that old
  `references/NN-*.md` paths were mechanically migrated on this date, so the rewritten historical
  entries remain traceable to the reorg?
- **`references/` root README:** should the hub keep a top-level `references/README.md` mirroring
  the `SKILL.md` map, or is the map in `SKILL.md` the single source (avoiding a second index that
  can drift — the very failure mode `1b00d83` names)?

---

## Implementation History

- `8cfaaf4` Plan 2026-07-30-coding-standards-split · Phase 13 — Docs, PROJECT.md, CHANGELOG
- `60179e1` Plan 2026-07-30-coding-standards-split · Phase 14 — Commit & Tag
