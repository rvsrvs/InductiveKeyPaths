# Project and Expert Skill Suite

> **Release:** patch
> **Landed:** 0.3.48
> **Spec:** docs/specs/2026-08-06-project-skills-design.md, docs/specs/2026-08-06-expert-skills-process-gap-remediation-design.md
> **Depends on:** none

---

## Overview

Delivers nine new skills and one `plan-review` enhancement across two coordinated tracks.
The **project-\* track** (Phases 1–4) encodes canonical Swift project layout knowledge —
two-track detection (Package vs Tuist/App), six archetypes, Xcode 27 `#Playground` placement,
XCFramework distribution — so agents no longer need to hold project structure conventions in
context. The **expert-advisory track** (Phases 5–10) builds on that foundation: `swift-macro-expert`
and `xcode-build-expert` reference the canonical layouts from the project-\* skills rather
than duplicating them. The two tracks are unified into one plan to enforce that sequencing;
`swift-macro-expert` (Phase 7) explicitly depends on Phase 1 (`project-create`) being complete.

### Delivered vs. deferred

| Skill | Before | After |
|---|---|---|
| `project-create` | absent | delivered Phase 1 |
| `project-add` | absent | delivered Phase 2 |
| `project-review` | absent | delivered Phase 3 |
| `project-distribute` | absent | delivered Phase 4 |
| `xcode-build-expert` | absent | delivered Phase 5 |
| `swift-syntax-expert` | absent | delivered Phase 6 |
| `swift-macro-expert` | absent | delivered Phase 7 |
| `swift-compiler-expert` | absent | delivered Phase 8 |
| `pipeline-map` | absent | delivered Phase 9 |
| `plan-review` traceability | absent | delivered Phase 10 |

### Unchanged behaviors

- All existing skills in `.claude/skills/` are unchanged.
- `Package.swift`, all Swift source files, and all test files are unchanged.
- `CLAUDE.md` tool-routing rules are unchanged; `pipeline-map` augments them, does not replace them.
- Existing `plan-review` dimensions 1–4 produce identical verdicts; the new Dimension 5 is
  warning-only and cannot change a PASS verdict to FAIL.

---

## Non-Goals

- No Swift source changes of any kind (PATCH release kind; zero regression risk to the library).
- No `project-migrate` skill (converting bare `.xcodeproj` to Tuist — future plan).
- No `project-distribute-ci` skill (GitHub Actions XCFramework hosting pipeline — future plan).
- No `project-rename` or `project-remove-target` (additive only in v1).
- No macro compiler-plugin CI/CD pipeline for binary distribution (flagged as known gap in `project-distribute`).
- No modifications to `validation-gated-skill-optimize` or `skill-improvement` designs (separate track).
- No `flex-structural-mutation` implementation (pending its own plan after prerequisite designs land).
- No Xcode Cloud workflow configuration.
- No multi-repo workspace setups.
- `plan-review` Dimension 5 does not block an existing plan — warning only on introduction.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Tuist DSL changes between design and implementation | Low | Check `tuist --version` at Phase 1; pin examples to the installed version |
| `swift-macro-expert` duplicates layout info from `project-create` | Medium | Phase 7 prerequisite is Phase 1 complete; cross-reference, do not copy tables |
| `pipeline-map` names a skill that does not exist | Low | Pre-check all named skills exist in `.claude/skills/` before authoring Phase 9 |
| `plan-review` workflow edit breaks existing 4 dimensions | Low | Run existing plan through `plan-review` before and after; verify verdicts match |
| Markdown gate false-positive on spec cross-references | Low | All cross-references in plan files use relative paths; `check-doc-links.sh` validates |

---

## Global Constraints

- No Swift source changes — all deliverables are `.claude/skills/`, `.claude/workflows/`, or plans.
- All shell scripts use `#!/opt/homebrew/bin/bash` shebang (bash-5 policy).
- No Python, Perl, or non-harness `.js` files.
- Skill descriptions are WHEN-only, third person, ≤500 chars (SDO rule).
- CLAUDE.md remains ≤100 lines; no skill procedures duplicated inside it.
- `plan-review` Dimension 5 must be `WARN` (not `FAIL`) on first introduction.
- Tuist app-track skills reference `tuist generate` as the ephemeral `.xcworkspace` producer;
  the workspace is never committed.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Session verified clean; worktree on correct branch |
| 1 | `project-create` skill | Scaffold new archetype projects (6 archetypes, two tracks) |
| 2 | `project-add` skill | Add targets, dependencies, and playgrounds to existing projects |
| 3 | `project-review` skill | Audit project structure and manifest hygiene |
| 4 | `project-distribute` skill | Build XCFramework + binary-distribution package snippet |
| 5 | `xcode-build-expert` skill | Xcode build advisory (MCP, `xcodebuild`, platforms, diagnostics) |
| 6 | `swift-syntax-expert` skill | SwiftSyntax AST visitors, rewriters, node construction, trivia |
| 7 | `swift-macro-expert` skill | Macro construction (roles, expansion, diagnostics, module setup) |
| 8 | `swift-compiler-expert` skill | Generics, ABI, Swift Evolution, stdlib, compiler error diagnosis |
| 9 | `pipeline-map` skill + wiki | Explicit develop→plan→implement→review→merge routing |
| 10 | `plan-review` traceability | Dimension 5: WARN when requirements→phases→verification absent |
| 11 | Exports, Docs, CHANGELOG | Context review, CHANGELOG entries, stale reference cleanup |
| 12 | Commit & Tag | Plan-final commit; version assigned at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Unified plan for both spec tracks | `swift-macro-expert` must reference `project-create` layouts; separate plans cannot enforce sequencing | Two separate plans vs one unified plan | One plan; Phase 7 lists Phase 1 as prerequisite |
| D2 | Two-track detection (Package vs App) | Most projects are one or the other; hybrid is rare | Single-track (SPM only), single-track (Tuist only), two-track auto-detect | Two-track: `Package.swift` → Package track; `Project.swift` → App/Tuist track |
| D3 | `#Playground` macro over standalone `.playground` files | Xcode 27 deprecated standalone playground files | Keep standalone, migrate to `#Playground`, omit playgrounds | `#Playground { }` blocks in dedicated `Sources/Playgrounds/` target (Package) or source group (App) |
| D4 | `plan-review` Dimension 5 as WARN not FAIL | Existing plans have no traceability section; hard block would retroactively fail them | Hard block (FAIL), soft advisory (WARN), skip introduction | WARN on first introduction; can upgrade to FAIL in a follow-on plan after plans are updated |

### D1 — Unified plan for two coordinated spec tracks

The expert-advisory skills (`xcode-build-expert`, `swift-macro-expert`) directly reference canonical
project layouts defined by the project-\* skills. If the two groups were separate plans, there
is no mechanical guarantee that `swift-macro-expert` is authored after `project-create` establishes
the `macro` archetype layout. Unifying into one plan with a Phase 7 prerequisite of Phase 1
enforces the dependency in the plan file itself, making it visible to any implementer without
relying on external documentation.

### D2 — Two-track detection

A single-track SPM approach cannot express Tuist's `Project.swift` manifest or the generated
`.xcworkspace` ephemeral artifact. A single-track Tuist approach forces users to adopt the
full Tuist DSL even for pure library packages that `swift package` handles natively. Two-track
auto-detection gives each project the right tool with no user configuration: the detection
file (`Package.swift` or `Project.swift`) is already present in every project.

### D3 — `#Playground` macro

Xcode 27 replaced standalone `.playground` bundles with inline `#Playground { }` blocks using
`import Playgrounds`. The standalone format is deprecated and unsupported in Xcode 27+. The
skills must not generate or reference standalone `.playground` files; all playground placement
uses the `#Playground` pattern described in the spec.

### D4 — `plan-review` Dimension 5 as WARN

Upgrading to FAIL immediately would retroactively fail all plans currently in the plans/
directory, as none of them have a traceability section. The WARN path allows gradual adoption:
new plans authored with the updated template will have the section; existing plans are not
broken. A follow-on plan can upgrade to FAIL once plans have been updated.

> **Architectural Notes stand-in:** Decision Log D1–D4 is the architectural record for this plan. D1 documents the unified-plan decision; D2 the two-track detection approach; D3 the `#Playground` migration; D4 the WARN-only introduction of plan-review Dimension 5. See each D-section above for rationale.

---

## Phase 0 — Housekeeping

### Goal

Verify the worktree is on the correct branch and the tree is clean before any authoring begins.

### Prerequisites

No prior phase (first plan on this worktree slot).

### Steps

1. Run `enforce-worktree-branch.sh --preflight --rebase` — non-zero exits halt work.
2. Verify `butler` and `swiftastlinttool` are available at `/opt/homebrew/bin/` — install any missing Swift AST CLIs before relying on AST preflight (see CLAUDE.md § Session start for installation hints).
3. Confirm `git status` is clean (no uncommitted changes).

### Checklist

- [x] `enforce-worktree-branch.sh --preflight --rebase` exits 0
- [x] Swift AST CLIs (`butler`, `swiftastlinttool`) available at `/opt/homebrew/bin/` (or confirmed not needed for this plan)
- [x] `git status` reports clean working tree
- [x] No annotated release tag created in this phase

---

## Phase 1 — `project-create` skill

### Goal

Author the `project-create` skill so agents can scaffold any of the six canonical archetypes
(macro, library, embedded, plugin, swiftui-app, swiftui-app-with-packages) with correct
folder layouts, manifests, and `.gitignore` files.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-project-skills-design.md` §§ Canonical folder layouts, Skill specifications → project-create
- **Produces:** `.claude/skills/project-create/SKILL.md`, `.claude/skills/project-create/references/canonical-layouts.md`, `.claude/skills/project-create/references/package-swift-target-types.md`, `.claude/skills/project-create/references/tuist-project-swift-dsl.md`, `.claude/skills/project-create/references/xcode27-playground-placement.md`, `.claude/skills/project-create/references/platform-deployment-minimums.md`

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Author `SKILL.md` — invocation syntax, two-track detection table, 6-step procedure, next-steps output contract.
2. Author `references/canonical-layouts.md` — the six folder-tree tables from the spec verbatim.
3. Author `references/package-swift-target-types.md` — target factory methods and when to use each.
4. Author `references/tuist-project-swift-dsl.md` — `Project.swift` DSL quick reference for the two App archetypes.
5. Author `references/xcode27-playground-placement.md` — `#Playground` macro rules, platform restrictions, placement table.
6. Author `references/platform-deployment-minimums.md` — minimum deployment targets by SDK and platform.
7. Run `/skill-review` on `project-create`; fix all Must-fix findings.
8. Run `/markdown-review` on all reference files; fix all Must-fix findings.
9. Run `/git-commit`.

### Checklist

- [x] All 6 archetypes covered (macro, library, embedded, plugin, swiftui-app, swiftui-app-with-packages)
- [x] Two-track detection logic documented (Package.swift / Project.swift / hybrid)
- [x] Canonical layouts reference file has all 6 folder trees
- [x] `#Playground` placement table covers all 4 contexts (package, app, colocated package, embedded/unsupported)
- [x] Step 1 of procedure validates no clobbering (no existing Package.swift or Project.swift)
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes (`markdownlint` + `vale`)

---

## Phase 2 — `project-add` skill

### Goal

Author the `project-add` skill so agents can add targets, dependencies, and playgrounds to
existing projects without assuming the canonical layout — inferring local conventions instead.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-project-skills-design.md` § Skill specifications → project-add; Phase 1 `references/canonical-layouts.md` (cross-reference, not duplicate)
- **Produces:** `.claude/skills/project-add/SKILL.md`

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Author `SKILL.md` — invocation syntax, track-detection step, convention-inference step, routing to `swift package` subcommands vs direct edit, `playground` type special handling.
2. Encode the scope boundary explicitly: additive only; renaming and removing targets are out of scope.
3. Run `/skill-review`; fix all Must-fix findings.
4. Run `/markdown-review`; fix all Must-fix findings.
5. Run `/git-commit`.

### Checklist

- [x] Track detection (Package.swift / Project.swift) documented in step 1
- [x] Convention-inference step present (do not assume canonical layout on existing projects)
- [x] `swift package add-target`, `add-dependency`, `add-setting`, `add-target-dependency` routing documented
- [x] `playground` type: creates `.swift` file with `import Playgrounds` + `#Playground { }` stub
- [x] `local` dependency path documented for both tracks
- [x] Scope boundary (additive only) explicit in SKILL.md
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 3 — `project-review` skill

### Goal

Author the `project-review` skill so agents can audit a project's folder structure and manifest
hygiene, producing warnings (default) or errors (with `--strict`) against the canonical layout.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-project-skills-design.md` § Skill specifications → project-review; Phase 1 `references/canonical-layouts.md`
- **Produces:** `.claude/skills/project-review/SKILL.md`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Author `SKILL.md` — invocation syntax (bare and `--strict`), Package-track checks, App-track checks, delegation to `package-standards-review` and `swift-project-rules`.
2. Encode the 7 Package-track checks from the spec (missing platforms, product-leaked impl targets, tools-version floor, unsafeFlags on non-embedded, missing test target, etc.).
3. Encode the 4 App-track checks (all Packages/ members referenced, no colocated-as-external, test scheme present, generated files not committed).
4. Run `/skill-review`; fix all Must-fix findings.
5. Run `/markdown-review`; fix all Must-fix findings.
6. Run `/git-commit`.

### Checklist

- [x] All 7 Package-track checks present
- [x] All 4 App-track checks present
- [x] `--strict` promotes folder-structure deviations from warning to error
- [x] Delegation to `package-standards-review` and `swift-project-rules` documented (optional, at user request)
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 4 — `project-distribute` skill

### Goal

Author the `project-distribute` skill so agents can build an XCFramework, compute its checksum,
and emit a companion `Package.swift` snippet for binary distribution.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-project-skills-design.md` § Skill specifications → project-distribute
- **Produces:** `.claude/skills/project-distribute/SKILL.md`

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Author `SKILL.md` — Package-track-only gate (error if called on App track), invocation syntax, 6-step procedure (verify archetype, archive per platform, assemble XCFramework, compute checksum, emit Package.swift snippet, emit next-steps).
2. Document the known gap for macro compiler-plugin binary distribution: flag the requirement, generate host-platform archives, emit a `// TODO:` in the generated Package.swift marking the plugin binary target.
3. Run `/skill-review`; fix all Must-fix findings.
4. Run `/markdown-review`; fix all Must-fix findings.
5. Run `/git-commit`.

### Checklist

- [x] Package-track-only gate documented (errors on App track)
- [x] 6-step procedure complete
- [x] `BuildProject` MCP used for `xcodebuild archive` invocations (not raw xcodebuild)
- [x] Known gap for macro compiler-plugin binary distribution explicit with `// TODO:` instruction
- [x] `.binaryTarget(name:url:checksum:)` and `.binaryTarget(name:path:)` snippets both covered
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 5 — `xcode-build-expert` skill

### Goal

Author the `xcode-build-expert` hub skill covering Xcode build commands, platform guidance,
IDE vs headless distinction, and diagnostics interpretation.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-expert-skills-process-gap-remediation-design.md` § Phase 1 (expert skills file list); Phase 1 `references/canonical-layouts.md` (cross-reference)
- **Produces:** `.claude/skills/xcode-build-expert/SKILL.md`, `scripts/detect-build-environment.sh`, reference hierarchy under `references/`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Author `SKILL.md` as a hub — SDO description triggers, navigation map to references.
2. Author `scripts/detect-build-environment.sh` (bash-5 shebang) — detects whether Xcode IDE is running and routes to MCP vs `xcodebuild` accordingly.
3. Author `references/xcodebuild/` files (README + 3 topic files: basic invocation, schemes/destinations, archiving).
4. Author `references/xcode-mcp/` files (README + 1 topic file: available MCP tools and when to use each vs raw xcodebuild).
5. Author `references/platforms/` files (README + 3 topic files: Apple platform SDK matrix, deployment targets, embedded constraints).
6. Author `references/diagnostics/` files (README + 2 topic files: build failure interpretation, warning suppression rules).
7. Cross-reference Phase 1's `project-create` canonical layouts for the Tuist + SPM build paths (no duplication).
8. Run `/skill-review`; fix all Must-fix findings.
9. Run `/script-review` on `detect-build-environment.sh`; fix all Must-fix findings.
10. Run `/markdown-review`; fix all Must-fix findings.
11. Run `/git-commit`.

### Checklist

- [x] `detect-build-environment.sh` has `#!/opt/homebrew/bin/bash` shebang; passes shellcheck and shfmt
- [x] Hub SKILL.md navigates to all reference subdirectories
- [x] MCP vs `xcodebuild` routing decision documented (prefer MCP when Xcode IDE open)
- [x] Platform deployment minimums cross-reference `project-create` not duplicated
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/script-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 6 — `swift-syntax-expert` skill

### Goal

Author the `swift-syntax-expert` hub skill covering SwiftSyntax AST visitors, rewriters, node
construction, and trivia handling.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-expert-skills-process-gap-remediation-design.md` § Phase 1 (expert skills file list)
- **Produces:** `.claude/skills/swift-syntax-expert/SKILL.md`, reference hierarchy under `references/`

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Author `SKILL.md` — hub with SDO description and navigation map.
2. Author `references/` files (README + 4 topic files: syntax tree fundamentals, visitors/walkers, rewriters/mutating visitors, trivia and formatting).
3. Run `/skill-review`; fix all Must-fix findings.
4. Run `/markdown-review`; fix all Must-fix findings.
5. Run `/git-commit`.

### Checklist

- [x] All 4 topic reference files authored
- [x] Visitor vs rewriter distinction explicit (read-only walk vs mutating transform)
- [x] Trivia handling covered (leading/trailing trivia, whitespace preservation)
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 7 — `swift-macro-expert` skill

### Goal

Author the `swift-macro-expert` hub skill covering Swift macro construction: roles, expansion
patterns, diagnostics emission, and multi-target module setup. References `project-create`'s
macro archetype layout; does not duplicate it.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-expert-skills-process-gap-remediation-design.md` § Phase 1 (expert skills file list); Phase 1 `references/canonical-layouts.md` (macro archetype cross-reference)
- **Produces:** `.claude/skills/swift-macro-expert/SKILL.md`, reference hierarchy under `references/`

### Prerequisites

Phase 6 checklist all `[x]`. **Phase 1 (`project-create`) must also be complete** — this phase cross-references the macro archetype layout from `project-create/references/canonical-layouts.md`.

### Steps

1. Author `SKILL.md` — hub with SDO description, navigation map, and explicit pointer to `project-create` for the module layout.
2. Author `references/` files (README + 4 topic files: macro roles and protocol conformances, expansion entry points and context, diagnostics emission, `@CompilerPlugin` module setup and coding-standards exemption).
3. In the module-setup reference, cross-reference `project-create/references/canonical-layouts.md` § macro rather than reproducing the folder tree.
4. Run `/skill-review`; fix all Must-fix findings.
5. Run `/markdown-review`; fix all Must-fix findings.
6. Run `/git-commit`.

### Checklist

- [x] All 4 topic reference files authored
- [x] `@CompilerPlugin` module (`MyMacroImpl`) coding-standards exemption documented
- [x] Module setup reference cross-references `project-create` canonical layout (no duplicate folder tree)
- [x] Diagnostics emission covers `context.diagnose()` and `MacroExpansionContext`
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 8 — `swift-compiler-expert` skill

### Goal

Author the `swift-compiler-expert` hub skill covering Swift compiler internals not addressed by
`swift-ownership-expert`: generics, ABI stability, Swift Evolution, stdlib, and compiler
error diagnosis patterns.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-expert-skills-process-gap-remediation-design.md` § Phase 2
- **Produces:** `.claude/skills/swift-compiler-expert/SKILL.md`, reference hierarchy under `references/`

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Author `SKILL.md` — hub with explicit scope-boundary statement vs `swift-ownership-expert` (which owns `~Copyable`, `~Escapable`, `@lifetime`, Span types).
2. Author `references/generics/` (README + 3 files: type parameters and where clauses, existentials vs opaque types, protocol witness tables).
3. Author `references/abi/` (README + 2 files: ABI stability / `@frozen` / `@inlinable` / resilience, symbol mangling with `swift demangle`).
4. Author `references/evolution/` (README + 1 file: key SE proposals relevant to this project).
5. Author `references/stdlib/` (README + 1 file: Collection/Sequence protocols, UnsafePointer, RawRepresentable).
6. Author `references/diagnostics/` (README + 1 file: generic constraint failures, ambiguous overloads, missing conformances).
7. Run `/skill-review`; fix all Must-fix findings.
8. Run `/markdown-review`; fix all Must-fix findings.
9. Run `/git-commit`.

### Checklist

- [x] Scope boundary with `swift-ownership-expert` explicit in SKILL.md
- [x] `generics/03-ProtocolWitnessTables.md` covers `@_alwaysEmitIntoClient` and `@inlinable`
- [x] `abi/01-ABIStability.md` covers `@frozen` (used by InductiveKeyPath types)
- [x] All reference links resolve
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 9 — `pipeline-map` skill + wiki page

### Goal

Author the `pipeline-map` flat-routing skill and the companion wiki page
`Development/Pipeline-Map` so both agents and humans have an explicit map of the
develop→plan→implement→review→merge pipeline.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-expert-skills-process-gap-remediation-design.md` § Phase 3; current `.claude/skills/` directory (to verify all named skills exist)
- **Produces:** `.claude/skills/pipeline-map/SKILL.md`, wiki page `Development/Pipeline-Map`

### Prerequisites

Phase 8 checklist all `[x]`.

### Steps

1. Pre-check: verify every skill named in the routing table exists in `.claude/skills/` — do not publish a table with phantom skill references.
2. Author `pipeline-map/SKILL.md` — flat router, no `references/` subdirectory; body is the full pipeline table (stage, trigger, skill(s), entry condition, exit condition).
3. Author wiki page `Development/Pipeline-Map` via `/wiki-ingest` — sections: pipeline diagram (Mermaid), stage reference table, common entry points by intent, skill routing quick-reference.
4. Run `/skill-review` on `pipeline-map`; fix all Must-fix findings.
5. Run `/markdown-review` on `pipeline-map/SKILL.md`; fix all Must-fix findings.
6. Run `/wiki-lint` on the wiki page; fix all broken references.
7. Run `/git-commit`.

### Checklist

- [x] All named skills in the routing table verified to exist in `.claude/skills/`
- [x] Pipeline table covers all 8 stages: Triage, Ideation, Planning, Review gate, Implementation, Code review, Landing, Merge
- [x] SKILL.md fits in a single context load (≤200 lines)
- [x] Wiki page has Mermaid flowchart, stage table, entry-by-intent section, and skill quick-reference
- [x] `/wiki-lint` passes with no broken references
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Markdown gate passes

---

## Phase 10 — `plan-review` traceability dimension

### Goal

Add Dimension 5 (traceability matrix) to `plan-review` as a WARN-only check, and add a
traceability section placeholder to the plan template.

### Interfaces

- **Consumes:** `docs/specs/2026-08-06-expert-skills-process-gap-remediation-design.md` § Phase 4; current `plan-review/SKILL.md` and `plan-review.js` workflow
- **Produces:** modified `plan-review/SKILL.md`, modified `.claude/workflows/plan-review.js`, modified `plan-create/references/plan-template.md`

### Prerequisites

Phase 9 checklist all `[x]`.

### Steps

1. Read the current `plan-review/SKILL.md` and `.claude/workflows/plan-review.js` in full before editing.
2. Add Dimension 5 to `plan-review/SKILL.md`:

   ```text
   Dimension 5 — Traceability
   Check: does the plan include a section (or inline table) mapping each stated goal /
   requirement to: (a) the phase(s) that address it, (b) at least one task per phase,
   (c) how completion will be verified?
   Verdict: WARN if section is absent or incomplete; PASS if present.
   Does not produce FAIL (informational only on first introduction).
   ```

3. Add Dimension 5 as a parallel agent in `plan-review.js` alongside the existing four. Weight: WARN does not block COMPLETE verdict; treat as informational.
4. Add the traceability section placeholder to `plan-create/references/plan-template.md`:

   ```markdown
   ## Traceability

   | Goal / requirement | Phase(s) | Key tasks | Verification |
   |---|---|---|---|
   | ...                | ...       | ...       | ...          |
   ```

5. Run a test review against a known plan (e.g. this plan file) and confirm: Dimension 5 emits WARN (no traceability section), Dimensions 1–4 verdicts unchanged.
6. Run `/skill-review` on `plan-review`; fix all Must-fix findings.
7. Run `/workflow-review` on `plan-review.js`; fix all Must-fix findings.
8. Run `/markdown-review` on modified files; fix all Must-fix findings.
9. Run `/git-commit`.

### Checklist

- [x] Dimension 5 present in `plan-review/SKILL.md` with WARN (not FAIL) verdict
- [x] Dimension 5 runs as a parallel agent in `plan-review.js`; does not block COMPLETE on WARN
- [x] Traceability section placeholder in `plan-template.md`
- [x] Test review confirms Dimensions 1–4 verdicts unchanged; Dimension 5 emits WARN on a plan without the section
- [x] `/skill-review` passes; all Must-fix resolved
- [x] `/workflow-review` passes; all Must-fix resolved
- [x] `/markdown-review` passes; all Must-fix resolved
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this phase
- [x] Workflow parse gate (`js-syntax-gate.sh`) passes
- [x] Markdown gate passes

---

## Phase 11 — Exports, Docs, CHANGELOG

### Goal

Finalise the skill surface, run context review, and record CHANGELOG entries for all ten
delivered items.

### Interfaces

- **Consumes:** all phase outputs (skills, workflow edits) from Phases 1–10
- **Produces:** updated `CHANGELOG.md`; `plans/INDEX.md` row verified present

### Prerequisites

Phase 10 checklist all `[x]`.

### Steps

1. Run `/context-review`; resolve all Must-fix items.
   - CLAUDE.md must remain ≤100 lines; no skill procedures duplicated.
   - All new skill `description:` fields must be WHEN-only, third person, ≤500 chars.
2. Remove any stale skill references from CLAUDE.md introduced during this plan.
3. Add CHANGELOG entries for all phases (Phases 1–10), grouped under a single plan header.
4. Update `plans/INDEX.md` if the plan row is missing (typically added post-land, but verify).

### Checklist

- [x] `/context-review` run; all Must-fix items resolved
- [x] CLAUDE.md ≤100 lines; no skill procedures present
- [x] All 9 new skill descriptions are WHEN-only, third person, ≤500 chars
- [x] Stale references removed from CLAUDE.md
- [x] CHANGELOG entries added for all 10 deliverables
- [x] Evolution series overall-progress table in CHANGELOG.md updated
- [x] N/A — swiftformat / swiftlint / /code-review: no Swift source changes in this plan
- [x] N/A — All new public symbols have DocC comments: no Swift source changes
- [x] N/A — Vision.md reflects current API: no API changes in this plan
- [x] Markdown gate passes

---

## Phase 12 — Commit & Tag

### Goal

Create the plan-final commit. The annotated release tag is assigned at land, not on the feature branch.

### Interfaces

- **Consumes:** Phase 11 checklist all `[x]`; clean working tree
- **Produces:** plan-final commit on `wt/slot1`; annotated tag assigned at land on `master` merge commit

### Prerequisites

Phase 11 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2026-08-06-project-and-expert-skill-suite · Phase 12 — Commit & Tag

   Delivers 9 new skills (project-create, project-add, project-review,
   project-distribute, xcode-build-expert, swift-syntax-expert, swift-macro-expert,
   swift-compiler-expert, pipeline-map) and plan-review Dimension 5 traceability check.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on this branch. Land path stamps the version on the master merge commit.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

| # | Question | Where to resolve |
|---|---|---|
| Q1 | Should `project-add` support `--type executable` for adding new executable targets, or is that deferred to a future phase? | Settle at Phase 2 start; additive scope suggests yes but the spec is silent on it |
| Q2 | Does `project-review` delegate to `package-standards-review` automatically or only at explicit user request? | Spec says "optional, at user request" — encode that in Phase 3 SKILL.md |
| Q3 | Does Phase 9's wiki page replace or augment the existing CLAUDE.md pipeline guidance? | Unchanged Behaviors (§ "CLAUDE.md tool-routing rules are unchanged") says augment; confirm no duplication at Phase 9 authoring |

---

## Implementation History

- `8f2619d9` Plan 2026-08-06-project-and-expert-skill-suite · Phase 0 — Housekeeping
- `9fec663c` Plan 2026-08-06-project-and-expert-skill-suite · Phase 1 — project-create skill
- `99fa1a09` Plan 2026-08-06-project-and-expert-skill-suite · Phase 2 — project-add skill
- `974a9142` Plan 2026-08-06-project-and-expert-skill-suite · Phase 3 — project-review skill
- `e406993d` Plan 2026-08-06-project-and-expert-skill-suite · Phase 4 — \`project-distribute\` skill
- `98ac52c3` Plan 2026-08-06-project-and-expert-skill-suite · Phase 5 — xcode-build-expert skill
- `c1a0137d` Plan 2026-08-06-project-and-expert-skill-suite · Phase 6 — swift-syntax-expert skill
- `c17358ec` Plan 2026-08-06-project-and-expert-skill-suite · Phase 7 — swift-macro-expert skill
- `cf6d7f89` Plan 2026-08-06-project-and-expert-skill-suite · Phase 7 — swift-macro-expert skill (post-flight)
- `ff103597` Plan 2026-08-06-project-and-expert-skill-suite · Phase 8 — swift-compiler-expert skill
- `3b706de0` Plan 2026-08-06-project-and-expert-skill-suite · Phase 9 — pipeline-map skill + wiki page
- `0538faa0` Plan 2026-08-06-project-and-expert-skill-suite · Phase 10 — `plan-review` traceability dimension
- `7e5eb078` Plan 2026-08-06-project-and-expert-skill-suite · Phase 11 — Exports, Docs, CHANGELOG
- `9f5434b6` Plan 2026-08-06-project-and-expert-skill-suite · Phase 12 — Commit & Tag
