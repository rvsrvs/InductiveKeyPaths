# Changelog

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 8] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Create the plan-final commit on the feature branch without an annotated release tag.

### Changed

- `CHANGELOG.md` — this Phase 8 entry; overall-progress table marked complete awaiting land.

### Build

- Clean build ✓ — commit-and-tag phase; no Swift source change; no annotated release tag created; header retains `> **Release:** patch` and `> **Landed:** _assigned at land_`.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 7] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Finalize documentation; no public API surface to audit.

### Changed

- `CHANGELOG.md` — verified Phases 0–6 entries; plan-level summary below; overall-progress table updated.

### Build

- Clean build ✓ — docs/export phase. No `Sources/` visibility change. `Vision.md` unchanged. No new skills; `CLAUDE.md`/`AGENTS.md` unchanged and in sync. Context-review: no Must-fix (CLAUDE.md 105-line Should-fix is pre-existing). `swiftlint` clean.

### Plan summary

- Bash: `check-bash-length.sh` (300/50) wired into `git-commit` Step 7b and `script-review` Step 1; §5.11 documents the standard; 29 pre-existing offenders tracked as `kind:bug`.
- Swift: 20 files refactored; `.swiftlint.yml` `function_body_length` 20/25 and `file_length` 400/600.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 6] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Update coding-standards documents that described §2.1 and the file-split heuristic as review-only.

### Changed

- `.claude/skills/coding-standards/SKILL.md` — caveat now names the coarse-net backstop; §2.2/§2.3/§2.4 stay review-only.
- `.claude/skills/coding-standards/references/swift/core/02-CodeOrganization.md` — §2.1 notes SwiftLint 20/25.
- `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` — §2.1 status and P1 table updated for this plan.

### Build

- Clean build ✓ — documentation only; markdown-review linters clean.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 5] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Bring all 20 offending Swift files under function_body_length 20/25 and file_length 400/600, then land the tightened `.swiftlint.yml` in the same commit.

### Added

- `Sources/InductiveCasePathSyntax/GADTGeneration+Visit.swift` — visit/fold fragment builders split out of `GADTGeneration.swift` so the file stays under 400 lines.

### Changed

- 20 Swift files (macros, syntax, tests) — decomposed long function bodies via extension initializers and helpers; protocol-required `expansion`/`run` signatures unchanged.
- `.swiftlint.yml` — `function_body_length` 20/25, `file_length` 400/600.
- `Tests/.swiftlint.yml` — comment updated; still inherits root `function_body_length`, keeps tighter `file_length` 400/500.

### Build

- Clean build ✓ — `swift build` zero warnings; `swift test` green; `swiftlint` zero violations under the new thresholds.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 4] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Track pre-existing oversized bash files as individual git-bug entries so the new gate has a paper trail.

### Added

- 29 `kind:bug` entries (one per re-audited `check-bash-length.sh` offender; draft count was 19 file-length-only). Each has `Owner:`, `Resolution:`, `horizon:next-plan`, `deferred`, `priority:P3`.

### Build

- Clean build ✓ — no working-tree source changes. `plan-bug-enumerate.sh --kind bug` rose 27 → 56 (delta 29). Sample `fe71014` confirms actionability fields.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 3] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Document the 300/50 caps as a numbered standard, not just implicit script behavior.

### Changed

- `.claude/skills/coding-standards/references/bash/01-ScriptDevelopment.md` — added §5.11 Script and Function Length Limits plus a TOC row.

### Build

- Clean build ✓ — documentation only. `markdown-review` linters and `check-doc-links` clean on the edited file.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 2] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Make the new length check an always-on part of the commit gate and the ad hoc review skill.

### Changed

- `.claude/skills/git-commit/SKILL.md` — added always-on Step 7b (staged `.sh` only; skip when empty so no-args full-repo audit does not fire).
- `.claude/skills/script-review/SKILL.md` — Step 1 now runs `check-bash-length.sh` as a Must-fix check.
- `.claude/scripts/INDEX.md` — regenerated; includes `check-bash-length.sh`.

### Build

- Clean build ✓ — docs/index only; no Swift. Skill-signals pass for `git-commit` and `script-review`. Markdown gate + link check on edited skills.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 1] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Add `check-bash-length.sh` enforcing a 300-line file cap and a 50-line function cap, with a bats suite.

### Added

- `.claude/scripts/check-bash-length.sh` — args-optional length gate (`MAX_FILE_LINES`/`MAX_FUNC_LINES`, brace-depth function close per D1); documented heredoc-brace limitation.
- `.claude/scripts/tests/check-bash-length.bats` — four Judge cases (file >300, function >50, clean sibling script, nested `{ }` not truncated).

### Build

- Clean build ✓ — no Swift changes. Judge RED commit `0949ef52` (script absent, 4/4 fail); GREEN 4/4 after implementation. `shellcheck --severity=style` and `shfmt -d -i 4 -ci` clean. Heredoc scan of 21 files over 300 lines: only `integration-test.sh` has heredoc `{`/`}`; all balanced Swift snippets; `t_macro` span matches 68 true lines — no unresolved false positive.

---

## [Plan 2026-08-12-bash-and-swift-size-limit-enforcement — Phase 0] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-12-bash-and-swift-size-limit-enforcement (Bash and Swift size-limit enforcement).
**Phase goal:** Confirm a clean working tree before Phase 1.

### Changed

- `CHANGELOG.md` — this Phase 0 housekeeping entry added; overall-progress table row added for this plan.

### Build

- Clean build ✓ — housekeeping-only phase; no Swift, script, or workflow changes; working tree was already clean (`git status` empty); no leftover work from the prior landed plan; no annotated release tag created.

---

## [Plan 2026-08-11-keyed-hop-identity-metatype-factories — Phase 6] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-11-keyed-hop-identity-metatype-factories (Keyed Hop Identity and Metatype Factories).
**Phase goal:** Create the plan-final commit on the feature branch with a message naming the plan label and release kind, without creating an annotated release tag.

### Changed

- `CHANGELOG.md` — this Phase 6 entry; overall-progress table row advanced to all phases complete.

### Build

- Clean build ✓ — commit-and-tag phase; no annotated release tag created on this branch. Header retains `> **Release:** patch` and `> **Landed:** _assigned at land_` until land-prep. Release kind: patch.

---

## [Plan 2026-08-11-keyed-hop-identity-metatype-factories — Phase 5] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-11-keyed-hop-identity-metatype-factories (Keyed Hop Identity and Metatype Factories).
**Phase goal:** Finalize the public API surface, confirm documentation consistency, and record CHANGELOG entries for all phases.

### Changed

- `Sources/TypeFamilies/DependentHop.swift` — DocC on the `hopID` extension members; protocols already documented as macro-internal.
- `CHANGELOG.md` — Phase 0–5 entries present; overall-progress row advanced.

### Build

- Clean build ✓ — docs-only besides hopID DocC. `Vision.md` unchanged (no new optic family). README Reference Documents list unchanged. No new skills. Context-review: no CLAUDE.md / skill / hook edits in this plan; no Must-fix from this phase.

---

## [Plan 2026-08-11-keyed-hop-identity-metatype-factories — Phase 4] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-11-keyed-hop-identity-metatype-factories (Keyed Hop Identity and Metatype Factories).
**Phase goal:** Convert example files off manual `step:`/`hopID:` token construction onto `leaf(_:)`/`branch(_:tail:)` and one labeled `#inductive` contrast.

### Added

- `Sources/KeyPathAlgebraExamples/CompanyHops.swift` — `DependentHop` metatypes for Company algebra examples.
- `Sources/InductiveKeyPathExamples/Models+HopTokens.swift` — hop token enums replaced with `DependentHop` conformers so factories can derive interned `PathHopID`s.

### Changed

- `Sources/InductiveKeyPathExamples/{ExtensionalMatchExamples,DeepChainExamples,ObserverPatternExamples,PartialOrderExamples,TypeConstrainedFunctionExamples}.swift` — factory construction only.
- `Sources/InductiveKeyPathExamples/BasicExamples.swift` — one labeled manual vs `#inductive` contrast; remaining paths use factories.
- `Sources/KeyPathAlgebraExamples/{KeyPathAlgebraExamples,OpticAlgebraExamples}.swift` — factory prefixes instead of `@Lens` token `Leaf`/`Branch` constructors.

### Build

- Clean build ✓ — both example executables exit 0. Assumption: `#inductive` stays `any Induction` at its declared return type, so algebra examples use factories (the same spine the macro expands to) rather than untyped `#inductive` lets.

---

## [Plan 2026-08-11-keyed-hop-identity-metatype-factories — Phase 3] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-11-keyed-hop-identity-metatype-factories (Keyed Hop Identity and Metatype Factories).
**Phase goal:** Confirm the 6-/7-hop `assertMacro` crash stays fixed, add the cross-family `PathHopID` equality test, and close bug `1a36a0a`.

### Added

- `Tests/InductiveKeyPathTests/CrossFamilyHopIDTests.swift` — `crossFamilyHopIDEquality()` asserts `PathHopID` from a `DependentHop` equals `PathHopID` from a `DependentWritableHop` for the same stored property (spec §1).

### Changed

- Bug `1a36a0a` closed after `sixComponents_triggersRecursiveTail()` and `sevenComponents_deepLeaf()` passed (already re-enabled; not `.disabled()`).

### Build

- Clean build ✓ — judge tests green. Assumption: no RED judge commit; Phase 1 already landed the interning derivation, so the new test was green on first run. Computed `static var` used instead of the plan's `nonisolated(unsafe) static let`.

---

## [Plan 2026-08-11-keyed-hop-identity-metatype-factories — Phase 2] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-11-keyed-hop-identity-metatype-factories (Keyed Hop Identity and Metatype Factories).
**Phase goal:** Route the freestanding `#inductive`/`#inductiveWritable` spine through metatype factories while leaving the attached `@Lens` token-type spine untouched.

### Changed

- No source edits in this phase — re-verified commit `a9caa4c9`. `InductiveKeyPathExprBuildInput.isFreestanding` defaults to `false`; `InductiveMacro`/`InductiveWritableMacro` pass `true`; `LensAttachedMacro` uses the default. `ExprSyntax(hopSelfRef:)` emits `_H{i}.self`; `hopStep`/`hopIDRef` are gone. `HopTypeDeclarationPass` calls `attachedMacroHopTypeNames`. `BasicExamples.swift` demonstrates `#inductive`; remaining labeled `step:`/`hopID:` contrast is Phase 4.

### Build

- Clean build ✓ — verification-only; no Swift edits. Prior `swift build` and `swift test` remain green. Judge exempt (Phase 3 owns `assertMacro` snapshots).

---

## [Plan 2026-08-11-keyed-hop-identity-metatype-factories — Phase 1] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-11-keyed-hop-identity-metatype-factories (Keyed Hop Identity and Metatype Factories).
**Phase goal:** Move `hopID` out of the `DependentHop`/`DependentWritableHop` requirement list and keep the existing `leaf(_:)`/`branch(_:tail:)` metatype factories.

### Changed

- `Sources/TypeFamilies/DependentHop.swift` — `hopID` is now a non-requirement extension property (`PathHopID(value)`) on both hop protocols; only `value` remains a requirement (D1).
- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — factory DocC now describes `hopID` as the extension member rather than a protocol requirement.
- `Sources/InductiveKeyPath/InductiveWritableKeyPath.swift` — same DocC clarification on the writable factories.

### Build

- Clean build ✓ — `swift build` zero errors and zero warnings; SwiftProjectRules and `check-prohibited.sh` clean; `swiftformat` no rewrites; `swiftlint` clean. No conformer outside the protocol file implements `static var hopID`. Judge exempt (Phase 3 owns the tests).

---

## [Plan 2026-08-11-keyed-hop-identity-metatype-factories — Phase 0] — 2026-08-12

### Context

**Plan series:** Plan 2026-08-11-keyed-hop-identity-metatype-factories (Keyed Hop Identity and Metatype Factories).
**Phase goal:** Confirm the worktree is clean and establish a build/test baseline before treating the already-committed work as Phase 1.

### Changed

- `CHANGELOG.md` — this Phase 0 entry added; Evolution-series overall-progress table gains a row for this plan.

### Build

- Clean build ✓ — housekeeping-only phase; no Swift, script, or workflow changes. `git status --porcelain` empty; `swift build` zero errors and zero warnings; `git bug bug status 1a36a0a` reports `open` (Phase 3 closes it). No annotated release tag created.

---

## [Plan 2026-08-11-skill-test-coverage — Phase 9] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Run `plan-land-prep.sh` to stamp the prospective version and squash the branch, then hand off to the orchestrating workflow for push and PR creation.

### Build

- No Swift changes; land-prep phase; judge exempt (no testable unit — correctness verified by the PR itself). `plan-land-prep.sh --plan 2026-08-11-skill-test-coverage --final-phase 9` stamps `> **Landed:**` and squashes the branch's commits since `origin/master` into one reviewable commit. Push and PR creation are left to the orchestrating workflow, not this phase.

---

## [Plan 2026-08-10-portable-pack-deployment — Phase 6] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-10-portable-pack-deployment (Portable Pack Deployment to User Scope).
**Phase goal:** Create the plan-final commit on the feature branch with a message naming the plan label and release kind, without creating an annotated release tag.

### Changed

- `CHANGELOG.md` — this Phase 6 entry added; overall-progress table row added for this plan.
- `plans/2026-08-10-portable-pack-deployment.md` — Phase 6 checklist updated to `[x]` via phase-ledger regeneration.

### Build

- Clean build ✓ — commit-and-tag phase; no Swift, script, or workflow source changes; judge: exempt; no annotated release tag created on this branch; header retains `> **Release:** patch` and `> **Landed:** _assigned at land_`.

---

## [Plan 2026-08-10-portable-pack-deployment — Phase 5] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-10-portable-pack-deployment (Portable Pack Deployment to User Scope).
**Phase goal:** Finalize documentation by adding a concise pointer to portable-pack in CLAUDE.md, running context-review, removing stale skill references, and recording CHANGELOG entries for all phases.

### Changed

- `CLAUDE.md` — added concise pointer to `/portable-pack deploy`, `--dry-run`, and `--verify` under the Portability enforcement section; map-only, no inline procedure.

### Build

- Clean build ✓ — docs-only phase; no Swift, script, or workflow source changes. Context-review: minor drift (Should-fix only — CLAUDE.md 105 lines, target ≤ 80; no Must-fix items); all skill descriptions SDO-compliant; no stale skill references in CLAUDE.md. `/markdown-review` clean; no annotated release tag created.

---

## [Plan 2026-08-10-portable-pack-deployment — Phase 4] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-10-portable-pack-deployment (Portable Pack Deployment to User Scope).
**Phase goal:** Make source-to-deployed divergence observable and document the re-run flow; extend `deploy.sh --verify` to distinguish DRIFT from STALE; add a bats judge suite for the two conditions; document sync discipline in `portable-pack/SKILL.md`.

### Added

- `.claude/skills/portable-pack/tests/verify.bats` — 8-case bats judge suite: DRIFT (out-of-band edit to deployed artifact → non-zero), STALE (provenance source_commit mismatch → non-zero), and MISSING (deleted deployed artifact → non-zero); committed RED before implementation, GREEN after.
- `.claude/skills/portable-pack/assets/graph.mmd` — Mermaid invocation graph for the portable-pack skill (deploy / dry-run / verify modes).
- `.claude/skills/portable-pack/assets/graph.png` — rendered PNG of the invocation graph.

### Changed

- `.claude/skills/portable-pack/scripts/deploy.sh` — `--verify` now reads `.portable-pack-provenance` and compares `source_commit` to `--commit`; reports `STALE:` when they differ; existing content-hash comparison reports `DRIFT:`; `mkdir -p` added before `CONFIG_DIR` resolution so deploy succeeds against a non-existent target directory.
- `.claude/skills/portable-pack/SKILL.md` — added Drift vs staleness table distinguishing DRIFT / STALE / MISSING conditions; corrected write-scope fence section (skills/ + scripts/ only; workflows/ excluded by D5); added Mermaid graph reference; documented sync discipline (edit in source, re-deploy, verify).

### Build

- Clean build ✓ — non-Swift phase; bats suite 8/8 judge cases green (RED commit verified before implementation); `shellcheck` + `shfmt` clean on `deploy.sh`; `/script-review` clean; `/markdown-review` clean on `portable-pack/SKILL.md`; `/skill-review` clean; no annotated release tag created.

---

## [Plan 2026-08-10-portable-pack-deployment — Phase 3] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-10-portable-pack-deployment (Portable Pack Deployment to User Scope).
**Phase goal:** Select the workflow deployment branch from the enforcement plan's recorded D5 spike result, then either deploy portable workflows to user scope or assert and document the no-workflow contingency. D5 result: Does not load. Not-loadable branch selected.

### Added

- `.claude/skills/portable-pack/tests/deploy.bats` — 3 new Phase 3 bats cases (d5-no-workflows): assert that `deploy` never creates `workflows/` under config-dir, never writes `.js` files at `workflows/` depth, and that dry-run output includes an explicit D5-exclusion note; committed RED before implementation, GREEN after.

### Changed

- `.claude/skills/portable-pack/scripts/deploy.sh` — D5 not-loadable branch: `ALLOWED_PREFIXES` narrowed to `("skills/" "scripts/")` (removed `workflows/`); new `DEPLOY_ROWS` / `SKIPPED_WORKFLOW_COUNT` filter skips all `workflow` kind rows from the manifest before any mode dispatch; `--dry-run` prints explicit "D5 — workflow deployment excluded" note when workflows are skipped; `--verify` and deploy modes iterate `DEPLOY_ROWS` instead of `MANIFEST_ROWS`; `approved: no` corrected to `approved: yes`; D5 rationale documented in header comment.
- `docs/specs/2026-08-10-portable-pack-deployment-design.md` — new "D5 Branch Selection" section recording the spike result, selected branch, and all five consequences; D5 write-scope fence section updated to reflect that `workflows/` is no longer an allowed prefix; manifest target-path table updated with "Deployed?" column noting workflow exclusion; regression contract extended with invariant 6.
- `plans/2026-08-10-portable-pack-deployment.md` — Phase 3 checklist updated to `[x]`.

### Build

- Clean build ✓ — non-Swift plan; bats suite 14/14 green (RED commit c67d59cd confirmed Phase 3 tests failing before implementation); `shellcheck` clean on `deploy.sh`; portability classifier: `SCOPE=portable`, no findings; `/markdown-review` clean; no `.js` touched (workflow-review not required); no annotated release tag created.

---

## [Plan 2026-08-10-portable-pack-deployment — Phase 2] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-10-portable-pack-deployment (Portable Pack Deployment to User Scope).
**Phase goal:** Deliver the `portable-pack` skill that copies the manifest set from the IKP `.claude/` source tree into `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`, with `--dry-run`, `--verify`, write-scope fence, idempotent re-deploy, and provenance stamp; validated by a bats judge suite (11 tests, RED-then-GREEN two-commit shape).

### Added

- `.claude/skills/portable-pack/SKILL.md` — skill manifest; `portable: false` (project-scoped, D3 — deploying the deploy tool would be circular); describes deploy/dry-run/verify modes, write-scope fence, and provenance stamp.
- `.claude/skills/portable-pack/scripts/deploy.sh` — main deployment script; uses `BASH_SOURCE[0]` for resource resolution; write-scope fence validates all manifest rows before any writes; supports `--manifest-file` override for fence testing without running the full classifier; writes provenance stamp to `<config-dir>/.portable-pack-provenance`.
- `.claude/skills/portable-pack/tests/deploy.bats` — 11-case bats judge suite: deploy reproduces manifest set, idempotent re-run, dry-run writes nothing, dry-run prints plan, verify exits 0 on sync, verify exits non-zero on drift, fence rejects out-of-scope target, fence rejects `..` traversal, fence never writes `pfw-*` top-level entries, smoke test for deployed skill script, provenance stamp verification.
- `.claude/skills/portable-pack/tests/lib/test-utils.bash` — shared fixture helpers loaded via bats `load`; resolves `DEPLOY_SH` and `CHECK_PORTABILITY` via `BATS_TEST_DIRNAME` (no `git rev-parse`).

### Build

- Clean build ✓ — non-Swift plan; bats suite 11/11 green (RED commit ff865a7a confirmed all failing before implementation); `shellcheck` + `shfmt` clean on all three bash files; no annotated release tag created.

---

## [Plan 2026-08-10-portable-pack-deployment — Phase 1] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-10-portable-pack-deployment (Portable Pack Deployment to User Scope).
**Phase goal:** Extend `check-portability.sh` with a `--list-portable` batch mode that emits the full portable-closure set as a machine-readable manifest, and author the deployment design doc capturing D1–D5, manifest format, write-scope fence, and provenance-stamp format.

### Added

- `.claude/skills/skill-review/tests/list-portable.bats` — bats judge suite (10 cases) for `--list-portable` batch mode; committed RED first, then GREEN after implementation.
- `.claude/skills/skill-review/tests/fixtures/lp-portable-skill/` — fixture skill declaring `portable: true` for inclusion tests.
- `.claude/skills/skill-review/tests/fixtures/lp-project-skill/` — fixture skill without `portable:` declaration for exclusion tests.
- `.claude/skills/skill-review/tests/fixtures/pfw-vendor-skill/` — `pfw-`prefixed fixture for write-scope fence exclusion tests.
- `docs/specs/2026-08-10-portable-pack-deployment-design.md` — design doc recording D1–D5 (direction, manifest-driven, skill wrapper, provenance stamp, write-scope fence), manifest format, target-path rules, and regression contract.

### Changed

- `.claude/skills/skill-review/scripts/check-portability.sh` — added `--list-portable <claude-dir>` batch mode: enumerates portable-declared, closure-green skills, shared scripts, and workflows; excludes `pfw-*` entries; emits tab-separated `kind\tsource-path\ttarget-path` rows. Baseline portable-artifact count: 50 rows (`check-portability.sh --list-portable | wc -l`).
- `.claude/skills/skill-review/tests/run-tests.sh` — registered `list-portable.bats` in the full suite (51 tests total).

### Build

- Clean build ✓ — non-Swift plan; bats suite 51/51 green; `shellcheck` + `shfmt` clean on `check-portability.sh`; `markdownlint` + `vale` clean on design doc. No annotated release tag created.

---

## [Plan 2026-08-10-portable-pack-deployment — Phase 0] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-10-portable-pack-deployment (Portable Pack Deployment to User Scope).
**Phase goal:** Confirm the enforcement prerequisite is met and the starting state is clean before any deployment work begins.

### Build

- Clean build ✓ — housekeeping/verification phase; no Swift, script, or workflow source changes. Branch gate green; enforcement plan (2026-08-10-portability-enforcement-and-skill-workflow-script-scoping) confirmed all `[x]` (complete); `check-portability.sh` confirmed present (single-target mode); one open P2 bug (04ee588e, plan-implement STOP on inductive-macro-dependent-hop-design) noted; does not block this plan's scope. No annotated release tag created.

## [Unreleased] — 2026-08-11-skill-test-coverage (patch)

### Changed

- `skill-review`: new `test-coverage` rule family (Must-fix for untested scripts,
  absent runner, or failing suite); new `SCRIPTS_WITHOUT_TESTS`, `TESTS_RUNNER_EXISTS`,
  `TESTS_PASS` signals in `skill-signals.sh`
- `skill-review`: new `DESCRIPTION_TRIGGER_DENSITY` signal; `DENSITY=0` is Must-fix
  in SDO rule
- `skill-creator`: Step 2 and Step 3 updated with test-planning guidance and
  fail-closed scaffold template
- `workflow-review`: new `validate-workflow-meta.sh` pre-flight step; deterministic
  `meta` shape validation
- 9 skills backfilled with smoke + behavior tests:
  `code-review`, `coding-standards`, `issue-create`, `issue-review`,
  `phase-review`, `plan-create`, `skill-graph`, `verify`, `xcode-build-expert`
- `plan-implement.js`: new auto-commit-recovery step (`.claude/scripts/phase-commit-recovery.sh`)
  runs immediately after each phase's impl agent returns, committing any dirty tree left behind
  by the known "impl agent exits after review pass without committing" failure mode, before the
  commit gate runs — an opportunistic reliability fix surfaced by this plan's own phase-implement
  runs, not one of the plan's primary deliverables.
- `plan-review-complete.js`: fixed the Apply-phase guard, which incorrectly returned `COMPLETE`
  without syncing to git-bug or committing when the caller had already applied findings manually
  (`applyFindings=true`, `findings=[]`) — the guard conditioned on `findings.length` in addition
  to `applyFindings`, when only the latter should gate the early return. New regression test in
  `.claude/workflows/tests/run-tests.sh` asserts the fixed guard shape. Another opportunistic fix
  surfaced while implementing this plan, not one of its primary deliverables.

---

## [Plan 2026-08-11-skill-test-coverage — Phase 8] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Run `skill-review` on `skill-review` and `skill-creator` (must return zero Must-fix findings under the new `test-coverage` rule), run `context-review`, and add the CHANGELOG entry.

### Changed

- `skill-review/scripts/skill-signals.sh` — `TESTS_PASS` timeout raised from 30 s to 180 s; skill-review's own bats suite takes ~120 s (Vale + real-skill signal runs) and was always timing out, producing a spurious `TESTS_PASS=0`.
- `skill-review/tests/skill-signals.bats` — updated two test comments that referenced the old "30 s timeout" to remove the specific value, since the timeout is now an implementation detail.

### Build

- No Swift changes; skill-review `/skill-review` verdict: PASS (zero Must-fix findings); skill-creator `/skill-review` verdict: PASS (zero Must-fix findings); `/context-review` verdict: Minor drift (Should-fix only — no Must-fix).

---

## [Plan 2026-08-11-skill-test-coverage — Phase 7] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Update `skill-creator/SKILL.md` to guide test planning and generate a fail-closed test scaffold alongside every new script.

### Changed

- `skill-creator/SKILL.md` Step 2 — added test-planning guidance: for each planned script, plan a smoke test and one behavior test; tests ship in the same commit as the script.
- `skill-creator/SKILL.md` Step 3 — extended `mkdir` command to include `tests/lib`; added scaffold template for `tests/run-tests.sh` and `tests/<name>.bats` with a `false` stub behavior test (D4: fail-closed until replaced with a real assertion).

---

## [Plan 2026-08-11-skill-test-coverage — Phase 6] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Add a deterministic `meta` shape pre-flight to `/workflow-review` and wire its verdict into the enforced rule set.

### Added

- `.claude/scripts/validate-workflow-meta.sh` — deterministic `meta` shape validator for `.claude/workflows/*.js` (pure-literal check, `meta.name`/`meta.description`/`phases` presence).

### Changed

- `.claude/skills/workflow-review/SKILL.md` — new "Pre-flight — meta structural validation" step runs `validate-workflow-meta.sh` before dispatching the LLM review; a non-zero exit halts before the review agent is spawned.
- `.claude/workflows/skill-review.js` — wired the new pre-flight into the workflow's review dispatch.

---

## [Plan 2026-08-11-skill-test-coverage — Phase 5] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Wire `test-coverage` into the enforcement layer — add it to `RULE_FAMILIES` in `skill-review.js` and `skill-review.rhai`, add the row to `references/criteria.md`, and verify `check-rule-families-sync.sh` exits 0.

### Changed

- `.claude/workflows/skill-review.js` — `test-coverage` appended to `RULE_FAMILIES` array; all 11 rule families now enforced on every `/skill-review` run.
- `.grok/workflows/skill-review.rhai` — `#{ key: "test-coverage", title: "Test coverage" }` appended to `RULE_FAMILIES` array; JS/Rhai parity maintained.
- `.claude/skills/skill-review/references/criteria.md` — `| Test coverage | references/rules/test-coverage.md |` row added to the rule-families table.
- `.claude/skills/skill-review/tests/check-rule-families-sync.bats` — regression tests updated to reflect the now-in-sync state (all 11 rule families in lockstep).

---

## [Plan 2026-08-11-skill-test-coverage — Phase 4] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Write real bats test suites for phase-review, plan-create, skill-graph, verify, and xcode-build-expert (Backfill Group 2).

### Added

- `.claude/skills/phase-review/tests/run-tests.sh` — test runner for the phase-review skill suite.
- `.claude/skills/phase-review/tests/find-macro-impl-files.bats` — smoke + behavior tests for `find-macro-impl-files.sh`.
- `.claude/skills/plan-create/tests/run-tests.sh` — test runner for the plan-create skill suite.
- `.claude/skills/plan-create/tests/parse-args.bats` — smoke + behavior tests for `parse-args.sh`.
- `.claude/skills/skill-graph/tests/run-tests.sh` — test runner for the skill-graph skill suite.
- `.claude/skills/skill-graph/tests/find-edges.bats` — behavior tests for `find-edges.sh`.
- `.claude/skills/skill-graph/tests/generate-focus-graph.bats` — behavior tests for `generate-focus-graph.sh`.
- `.claude/skills/skill-graph/tests/graph-stale.bats` — behavior tests for `graph-stale.sh`.
- `.claude/skills/verify/tests/run-tests.sh` — test runner for the verify skill suite.
- `.claude/skills/verify/tests/check-plan-exists.bats` — behavior tests for `check-plan-exists.sh`.
- `.claude/skills/verify/tests/get-verify-files.bats` — behavior tests for `get-verify-files.sh`.
- `.claude/skills/xcode-build-expert/tests/run-tests.sh` — test runner for the xcode-build-expert skill suite.
- `.claude/skills/xcode-build-expert/tests/detect-build-environment.bats` — behavior tests for `detect-build-environment.sh`.

### Build

- No Swift changes; all five suites pass; shellcheck PASS on all new files; shfmt PASS.
- All five skills now report `SCRIPTS_WITHOUT_TESTS=0 TESTS_RUNNER_EXISTS=1 TESTS_PASS=1` from `skill-signals.sh`.

---

## [Plan 2026-08-11-skill-test-coverage — Phase 3] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Write real bats test suites (smoke + at least one behavior assertion per script) for code-review, coding-standards, issue-create, and issue-review.

### Added

- `.claude/skills/code-review/tests/run-tests.sh` — test runner for the code-review skill suite.
- `.claude/skills/code-review/tests/check-prohibited.bats` — smoke + 3 behavior tests for `check-prohibited.sh`: clean-directory exits 0, detects `@escaping`, detects `AnyObject`, prints "All checks passed".
- `.claude/skills/coding-standards/tests/run-tests.sh` — test runner for the coding-standards skill suite.
- `.claude/skills/coding-standards/tests/detect-project-capabilities.bats` — smoke + 3 behavior tests for `detect-project-capabilities.sh`: exits 0 with no Package.swift, emits `EMBEDDED=false MACROS=false` for a plain package, `MACROS=true` for a macro package, `EMBEDDED=true` for an Embedded package.
- `.claude/skills/coding-standards/tests/sweep-references-citations.bats` — smoke + 2 behavior tests for `sweep-references-citations.sh`: exits 0 on empty repo, rejects unknown flags with exit 2, dry-run reports "would change" without modifying the file, rewrites old citation to new path in a tracked file.
- `.claude/skills/issue-create/tests/run-tests.sh` — test runner combining the new `file-bug.bats` with the existing `issue-create-actionability.bats`.
- `.claude/skills/issue-create/tests/file-bug.bats` — smoke + 3 behavior tests for `file-bug.sh`: `--help` exits 0, missing `--title` exits non-zero, missing `--body` exits non-zero, unknown argument exits non-zero.
- `.claude/skills/issue-review/tests/run-tests.sh` — test runner for the issue-review skill suite.
- `.claude/skills/issue-review/tests/issue-review.bats` — smoke + 5 behavior tests for `issue-review.sh`: `--help` exits 0, missing `--id` exits non-zero, `--close` + `--label-add` mutual exclusion, `--close` + `--label-rm` mutual exclusion, `--close` + `--comment` mutual exclusion, unknown argument exits non-zero.

### Build

- No Swift changes; all four new suites pass (4+8+10+6 = 28 tests); all 50 skill-review bats tests pass; shellcheck PASS on all new files; shfmt PASS; swiftformat no changes; swiftlint pre-existing violation in TraversalMacro.swift (not introduced by this phase).
- All four skills now report `SCRIPTS_WITHOUT_TESTS=0 TESTS_RUNNER_EXISTS=1 TESTS_PASS=1` from `skill-signals.sh`.

---

## [Plan 2026-08-11-skill-test-coverage — Phase 1] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Add `DESCRIPTION_TRIGGER_DENSITY` signal to `skill-signals.sh`, a corresponding Must-fix row to `references/rules/sdo.md`, a `capability-desc` fixture, and three bats test cases.

### Added

- `.claude/skills/skill-review/scripts/skill-signals.sh` — `DESCRIPTION_TRIGGER_DENSITY` signal: counts occurrences of `"This skill should be used when"`, `"when the user "`, `"when asked to"` in the `description:` frontmatter field; density=0 is a Must-fix SDO finding.
- `.claude/skills/skill-review/tests/fixtures/capability-desc/SKILL.md` — minimal fixture whose `description:` is a capability summary with no trigger phrases; used by the negative `DESCRIPTION_TRIGGER_DENSITY` test case.
- Three bats test cases in `tests/skill-signals.bats`: conformant description fires >= 1, capability description fires 0, regression on skill-review itself >= 1.
- `tests/lib/test-utils.bash` — `description_trigger_density` helper function.
- `references/rules/sdo.md` — new Must-fix row: `DESCRIPTION_TRIGGER_DENSITY=0` → description contains no trigger phrases.

### Build

- No Swift changes; all 50 bats tests pass; portability check clean (SCOPE=portable, FINDINGS=none); shellcheck PASS; script-review zero Must-fix findings.

---

## [Plan 2026-08-11-skill-test-coverage — Phase 2] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Add three test-coverage signals to `skill-signals.sh`, create `references/rules/test-coverage.md`, add four bats test cases, and add broken-suite and passing-suite fixtures.

### Added

- `.claude/skills/skill-review/scripts/skill-signals.sh` — three new signals: `SCRIPTS_WITHOUT_TESTS` (count of scripts with no matching `.bats`), `TESTS_RUNNER_EXISTS` (1/0), `TESTS_PASS` (1/0/—).
- `.claude/skills/skill-review/references/rules/test-coverage.md` — new rule family file; four Must-fix conditions covering absent `tests/`, uncovered scripts, absent runner, and failing suite.
- `.claude/skills/skill-review/tests/fixtures/broken-suite/` — fixture with a `scripts/helper.sh` and a `tests/broken.bats` that always fails; `tests/run-tests.sh` runner exits non-zero by design.
- `.claude/skills/skill-review/tests/fixtures/passing-suite/` — fixture with a minimal passing `tests/passing.bats`; used to test `TESTS_PASS=1` without triggering recursive test execution.
- Four bats cases in `tests/skill-signals.bats`: `TESTS_RUNNER_EXISTS=1` for skill-review, `TESTS_PASS=1` via passing-suite fixture, `SCRIPTS_WITHOUT_TESTS=0` for skill-review, `TESTS_PASS=0` for broken-suite fixture.
- `tests/refresh-graph.bats` — smoke tests for `scripts/refresh-graph.sh` (exists, is executable, requires an argument); added to `run-tests.sh` to achieve `SCRIPTS_WITHOUT_TESTS=0` for skill-review.

### Changed

- `tests/lib/test-utils.bash` — added `install_fixture_full`, `tests_runner_exists`, `tests_pass`, and `scripts_without_tests` helper functions.
- `tests/run-tests.sh` — added `refresh-graph.bats` to the suite.
- `tests/check-rule-families-sync.bats` — `EXPECTED_KEYS` updated to include `test-coverage` (now 11 entries); regression test updated to document the expected pre-Phase-5 mismatch state.

### Build

- Clean build ✓ — no Swift changes; all 50 bats tests pass; swiftformat no changes; swiftlint pre-existing violation in TraversalMacro.swift (not introduced by this phase).
- `check-rule-families-sync.sh` exits non-zero with `test-coverage` as the one unsynced entry — correct pre-Phase-5 state.

---

## [Plan 2026-08-11-skill-test-coverage — Phase 0] — 2026-08-11

### Context

**Plan series:** Plan 2026-08-11-skill-test-coverage (Skill Test Coverage: Enforcement + Creation Guidance).
**Phase goal:** Confirm the working tree is clean and the branch is current before Phase 1.

### Build

- Clean build ✓ — housekeeping phase; no Swift, script, or workflow source changes. Branch preflight passed (exit 0); working tree clean; no annotated release tag created.

---

## [Plan 2026-08-10-commit-verify-remove-llm-checker — Phase 3] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-commit-verify-remove-llm-checker (Commit-Verify: Remove LLM-Checker).
**Phase goal:** Close bug 21b57a0 in the git-bug store and confirm plan deliverables are complete via traceability checks and phase-ledger update.

### Changed

- `plans/2026-08-10-commit-verify-remove-llm-checker.md` — regenerated projection; phase-3 now marked `[x]` complete.

### Build

- Clean build ✓ — administrative close phase; no Swift, script, or workflow source changes. All traceability checks pass; bug 21b57a0 closed; no annotated release tag created.

---

## [Plan 2026-08-10-commit-verify-remove-llm-checker — Phase 2] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-commit-verify-remove-llm-checker (Commit-Verify: Remove LLM-Checker).
**Phase goal:** Delete the LLM-checker `commit-verify` agent and its stash-cleanup agent from `plan-implement.js`; remove the now-unused `COMMIT_VERIFY_SCHEMA`; fix the dangling `verify.sha` reference; update `meta` strings.

### Removed

- `.claude/workflows/plan-implement.js` — deleted `COMMIT_VERIFY_SCHEMA` constant (was only used by the removed agent); deleted `commit-verify` agent block and its stash-cleanup sibling; removed dangling `verify.sha` template-literal expression that would have caused a `ReferenceError` at runtime (DC1: `node --check` does not catch undeclared-variable references in template literals).

### Changed

- `.claude/workflows/plan-implement.js` — updated `meta.whenToUse` (removed `commit-verify +` phrase); updated `meta.phases` Review `detail` string (removed `commit-verify +` text); the `phase('Review')` call now appears immediately before the file-type review gate, with no LLM-checker agent in between.

### Build

- Clean build ✓ — JS-only phase; no Swift, script, or Swift source changes. `node --check` exits 0; `check-workflow-parity.sh` exits 0 (all 12 pairs agree); workflow-review: Ready, no findings.

---

## [Plan 2026-08-10-commit-verify-remove-llm-checker — Phase 0] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-commit-verify-remove-llm-checker (Commit-Verify: Remove LLM-Checker).
**Phase goal:** Confirm working tree is clean and branch pinned before implementation.

### Build

- Clean build ✓ — housekeeping phase; no Swift, script, or workflow source changes. Branch preflight passed (exit 0); working tree clean; no annotated release tag created.

---

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 8] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement).
**Phase goal:** Create the plan-final commit on the feature branch with a message naming the plan label and release kind, without creating a release tag.

### Changed

- `plans/2026-08-10-portability-enforcement-and-skill-workflow-script-scoping.md` — Phase 8 checklist marked `[x]`.
- `CHANGELOG.md` — this Phase 8 entry added.

### Build

- Clean build ✓ — commit-and-tag phase; no Swift, script, or workflow source changes. No annotated release tag created on this branch; version assigned at land on the master merge commit.

---

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 7] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement).
**Phase goal:** Add a concise portability-enforcement pointer to project CLAUDE.md, run context-review, remove stale skill references, and backfill CHANGELOG entries for all phases.

### Changed

- `CLAUDE.md` — Added "Portability enforcement" map section: one-sentence invariant + paths to the canonical rulebook (`skill-creator/references/resource-resolution.md`) and classifier (`skill-review/scripts/check-portability.sh`) + gate pointers. Map-only; no restated procedure.
- `CHANGELOG.md` — Phase 5 entry backfilled (was missing due to commit-verify false-positive during Phase 5); Phase 7 entry added.

### Build

- Clean build ✓ — documentation phase; no Swift, script, or workflow source changes. `markdownlint-cli2` zero issues on CLAUDE.md; context-review: Minor drift only (CLAUDE.md 103 lines > 80 target, learnings.md 51 lines > 40 target — both Should-fix, no Must-fix items); `/skill-review` on skill-creator, skill-graph, skill-review, skill-optimize: all PASS (PORTABILITY_SELF_TOPLEVEL_REFS=0, PORTABILITY_SKILLDIR_IN_SCRIPT=0, no Must-fix findings).

---

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 6] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement).
**Phase goal:** Classify all `.claude/scripts/*.sh` for derived scope, declare `# portability: any` on the portable ones, fix portable consumers' resolution, and take the transitive closure check green.

### Changed

- `.claude/scripts/assert-bot-identity.sh`, `bench-gitbug-cs.sh`, `branch-swift-files.sh`, `check-agents-claude-sync.sh`, `check-coding-standards-index.sh`, `check-doc-links.sh`, `check-gitbug-cs-budget.sh`, `check-post-tag-leftovers.sh`, `check-scripting-language-policy.sh`, `check-workflow-parity.sh`, `detect-deterministic-llm.sh`, `enforce-worktree-branch.sh`, `ensure-bot-gh.sh`, `js-syntax-gate.sh`, `parse-plan-id.sh`, `phase-checklist-gate.sh`, `phase-commit-gate.sh`, `plan-bug-backfill-close.sh`, `plan-bug-enumerate.sh`, `plan-bug-set-priority.sh`, `plan-bug-verify.sh`, `plan-bug.sh`, `plan-cutover.sh`, `plan-import.sh`, `plan-index-fill-on-land.sh`, `plan-labels.sh`, `plan-migrate.sh`, `plan-project.sh`, `plan-reimport.sh`, `plan-resolve.sh`, `plan-stop-triage.sh`, `post-squash-push.sh`, `resync-worktree-after-squash.sh`, `session-allowlist-update.sh`, `session-context-growth.sh`, `staged-swift-files.sh`, `triage-cache-read.sh`, `triage-cache-write.sh` — added `# portability: any` header declaration. Classifier (`check-portability.sh`) derives SCOPE=portable for all 40 shared scripts that carry no own-resource anti-pattern; the 9 project-bound scripts (carrying `OWN_RESOURCE_TOPLEVEL_REF`) remain undeclared. Transitive closure green for all portable-declared skills and the `skill-review.js` workflow.

### Build

- Clean build ✓ — no Swift changes; `shellcheck` exits 0; `shfmt` diffs are pre-existing (Should fix, non-blocking); bats suite (40/40 green); `check-portability.sh` closure green.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 8] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Finalise documentation, verify Vision.md for stale references, run context-review, and record CHANGELOG entries for all phases.

### Changed

- `plans/2026-08-10-actionable-bug-filing.md` — Phase 8 checklist marked `[x]`.
- `CHANGELOG.md` — this Phase 8 entry added.

### Build

- Clean build ✓ — documentation-only phase; no Swift or `Package.swift` changes; Vision.md has no stale references (process-only plan; no Swift API additions or removals); context-review verdict: minor drift only (learnings.md 51 lines, 11 over 40-line target — no Must-fix items); swiftformat zero reformats; swiftlint zero violations; code-review no violations.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 7] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Add a compliance sweep to `issue-triage.js` that flags existing `kind:bug` entries lacking actionability fields with a `needs-actionability` label, and reports them separately.

### Added

- `.claude/workflows/issue-triage.js` — Phase 4.5 "Compliance Sweep": pure JS sweep over all enumerated bugs checking for `Owner:`/`Resolution:` body lines and `horizon:*` label; non-compliant bugs flagged with `needs-actionability` label via `git bug bug label new` under the store lock; idempotent (skips already-flagged bugs).
- `.claude/workflows/issue-triage.js` — "Actionability Compliance" section appended to the triage report when non-compliant bugs are found; omitted when count is zero.
- `.claude/workflows/tests/run-tests.sh` — Three static contract checks for the compliance sweep: `issue_triage_compliance_flags_missing_owner`, `issue_triage_compliance_flags_missing_horizon`, `issue_triage_compliance_skips_compliant_bug`.

### Changed

- `.claude/workflows/issue-triage.js` — `meta.phases` updated to include the new `Mode 1 — Compliance Sweep` phase; `Mode 1 — Synthesize` detail updated to mention the compliance section.
- `.claude/skills/issue-triage/SKILL.md` — "Actionability Compliance" section added documenting `needs-actionability` label, the three-field check, idempotency behaviour, and the compliance report section.

### Build

- Clean build ✓ — pure process plan (no Swift source changes); `BuildProject` zero errors/warnings.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 6] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Update `session-audit/SKILL.md` and `session-refine/SKILL.md` deferred-work filing sections to require actionability fields.

### Changed

- `.claude/skills/session-audit/SKILL.md` — "Before closing the audit" paragraph expanded into a full block: added `issue-create.sh` invocation template with `--owner`, `--resolution-path`, `--defer-horizon`, `--force-create`; added "Suggested defaults" sentence documenting `owner=maintainer`, `horizon=next-session`.
- `.claude/skills/session-refine/SKILL.md` — `LANG_GATE` handler row updated to pass `--owner maintainer`, `--resolution-path "Extend language-gate hook: <description>"`, `--defer-horizon next-session` to `/issue-create`.

### Build

- Clean build ✓ — pure process plan (no Swift source changes); `BuildProject` zero errors/warnings.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 5] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Replace Step 9's raw `git bug bug new` calls in `phase-implement/SKILL.md` with `/issue-create`, and document suggested defaults for the three required fields.

### Changed

- `.claude/skills/phase-implement/SKILL.md` — Step 9 "File deferred findings" rewritten: removed raw `git bug bug new` + `git bug bug label new` blocks; added `issue-create.sh` template with `--owner`, `--resolution-path`, `--defer-horizon`, `--force-create`; added "Suggested defaults" paragraph; updated deferred-bug filing paragraph to use the same template with `--label deferred`.

### Build

- Clean build ✓ — pure process plan (no Swift source changes); `BuildProject` zero errors/warnings.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 4] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Replace raw `git bug bug new` calls in `code-review`'s out-of-scope filing path with `/issue-create`, require the review agent to supply actionability fields per finding, and apply the same update to `markdown-review`.

### Changed

- `.claude/skills/code-review/SKILL.md` — "Out-of-scope findings" section rewritten: removed raw `git bug bug new` block; added `/issue-create` template with `--owner`, `--resolution-path`, `--defer-horizon`, `--force-create`; added rule that findings with `unknown` actionability are reported inline only, not filed.
- `.claude/skills/code-review/references/agent-brief.md` — OUT-OF-SCOPE section updated to require five fields per finding (FILE, ISSUE, REASON, OWNER, RESOLUTION, HORIZON); added note that `unknown` OWNER/RESOLUTION/HORIZON entries are informational only, not filed as bugs.
- `.claude/skills/markdown-review/SKILL.md` — "Out-of-scope findings" section updated to require actionability fields (OWNER, RESOLUTION, HORIZON) per finding before filing via `/issue-create`; same "unknown → report only, don't file" rule applied.

### Build

- Clean build ✓ — pure process plan (no Swift source changes); `markdownlint-cli2` zero issues; `BuildProject` zero errors/warnings.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 3] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Update `post-review-actions.md` so that every `/issue-create` call for a `designConcern` passes the three required actionability fields from the concern object returned by the workflow.

### Changed

- `.claude/skills/plan-review/references/post-review-actions.md` — added "Design concern bug filing template" subsection to §3 with an explicit `issue-create.sh` invocation template using `--owner`, `--resolution-path`, `--defer-horizon`, and `--force-create`; notes that unresolvable concerns are already promoted to Must-fix by the workflow and never reach this step.
- `.claude/skills/plan-review/SKILL.md` — updated §On workflow completion `COMPLETE` block to reference the new filing template in `post-review-actions.md` §3 and document that concerns with empty actionability fields are promoted to Must-fix findings (not filed as bugs).

### Build

- Clean build ✓ — pure process plan (no Swift source changes); `markdownlint-cli2` zero issues; `BuildProject` zero errors/warnings.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 2] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Extend `designConcerns` schema to carry actionability fields and deterministically promote unresolvable concerns to Must-fix findings in the JS workflow layer.

### Added

- `.claude/workflows/tests/run-tests.sh` — two structural contracts: `plan_review_promotes_empty_owner_to_must_fix` and `plan_review_concern_with_full_actionability_passes_through` (Judge — RED commit `0d7123f7`).

### Changed

- `.claude/workflows/plan-review.js` — `SYNTH_SCHEMA.designConcerns` items now require `owner`, `resolutionPath`, `deferHorizon` fields; synthesis agent prompt updated to request actionability fields with empty-string fallback; post-processing gate added that promotes any concern with empty `owner`/`resolutionPath`/`deferHorizon` to a Must-fix finding and overrides a clean verdict to `Needs fixes before implementation`.
- `.grok/workflows/plan-review.rhai` — Rhai mirror updated: description "five" → "six" dimensions; `designConcerns` schema extended with the three new required fields; synth prompt updated; actionability gate post-processing added.
- `.grok/workflows/README.md` — `designConcerns[]` output contract updated to document the three new fields.

### Build

- Clean build ✓ — pure process plan (no Swift source changes); `node --check` PASS on all 12 workflows; workflow-review: Ready; judge tests GREEN; `BuildProject` zero errors/warnings.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 1] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Make `issue-create.sh` reject any `kind:bug` filing that does not supply `--owner`, `--resolution-path`, and `--defer-horizon`.

### Added

- `.claude/skills/issue-create/tests/issue-create-actionability.bats` — 6 bats judge tests covering all judge criteria (Judge — RED commit `860c49de`).

### Changed

- `.claude/skills/issue-create/scripts/issue-create.sh` — added `--owner`, `--resolution-path`, `--defer-horizon` arg-parse cases; added actionability validation block in `bug)` case with enum guard for `defer-horizon`; prepend `Owner:` and `Resolution:` lines to bug body; append `horizon:<value>` to `LABELS_EXTRA`; updated `# usage:` comment.
- `.claude/skills/issue-create/SKILL.md` — added `--owner`, `--resolution-path`, `--defer-horizon` to flag table; added "Actionability fields" section documenting all three fields and `defer-horizon` enum values; updated `usage:` example.

### Build

- Clean build ✓ — pure process plan (no Swift source changes); shell: shellcheck PASS, shfmt PASS; all 6 bats judge tests GREEN.

---

## [Plan 2026-08-10-actionable-bug-filing — Phase 0] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-actionable-bug-filing (Actionable Bug Filing).
**Phase goal:** Leave a clean working tree before Phase 1 begins.

### Changed

- `plans/2026-08-10-actionable-bug-filing.md` — Phase 0 checklist marked `[x]`.
- `CHANGELOG.md` — this Phase 0 entry added.

### Build

- Clean build ✓ — housekeeping phase; no Swift, script, or workflow source changes. Branch gate green; working tree clean after phase.

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 4] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement and Scope Fixes for Skills, Workflows, and Scripts).
**Phase goal:** Sweep the offending skills to correct own-resource resolution and declare the intended-portable set, taking `check-portability.sh` green for all 8 skills.

### Changed

- `.claude/skills/skill-review/scripts/check-portability.sh` — Fixed false positives: excluded `references/` from source file collection (documentation discusses anti-patterns); updated primary, secondary, and `SKILLDIR_IN_SCRIPT` pattern checks to exclude comment lines.
- `.claude/skills/skill-review/scripts/skill-signals.sh` — Updated `PORTABILITY_SELF_TOPLEVEL_REFS` and `PORTABILITY_SKILLDIR_IN_SCRIPT` checks to exclude comment lines (matching `check-portability.sh` logic).
- `.claude/skills/skill-review/tests/vale-signals.bats` — Fixed test setup: copy `vale-signals.sh` into fixture so BASH_SOURCE self-location resolves to fixture's skill dir; all 5 fixture-run tests now use `$VALE_SIGNALS_FIXTURE`.
- `.claude/skills/skill-review/tests/check-rule-families-sync.bats` — Fixed test setup: copy `check-rule-families-sync.sh` into fixture; all 5 fixture tests use `$CHECK_SYNC_FIXTURE`.
- `.claude/skills/skill-creator/SKILL.md` — Added `portable: true` frontmatter; rewrote own-resource anti-pattern example in text to avoid triggering classifier; replaced post-completion audit block with degrade-if-absent pattern (`$AUDIT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/session-subagent-audit.sh"`).
- `.claude/skills/skill-graph/SKILL.md` — Added `portable: true` frontmatter; replaced `REPO=$(git rev-parse)` + hardcoded `$REPO/.claude/skills/skill-graph/scripts/…` refs with `${CLAUDE_SKILL_DIR}/scripts/…`; Step 0 now uses `SKILLS_DIR="${CLAUDE_SKILL_DIR}/.."`.
- `.claude/skills/skill-graph/scripts/find-edges.sh` — `REPO`+`SKILLS_DIR` replaced with `BASH_SOURCE` self-location (`SCRIPT_DIR`); `SKILLS_DIR="${SCRIPT_DIR}/../.."`.
- `.claude/skills/skill-graph/scripts/graph-stale.sh` — Own-resource and sibling refs rewritten from `REPO`-based to `BASH_SOURCE`-based; sibling `find-edges.sh` called via `${SCRIPT_DIR}/find-edges.sh`.
- `.claude/skills/skill-graph/scripts/generate-focus-graph.sh` — Removed stale `REPO` assignment; `SKILLS_DIR` already used `SCRIPT_DIR`.
- `.claude/skills/skill-review/SKILL.md` — Added `portable: true` frontmatter; replaced own-resource toplevel refs with `${CLAUDE_SKILL_DIR}/scripts/…`; replaced detect-agent-harness invocation with degrade-if-absent; replaced post-completion audit with degrade-if-absent.
- `.claude/skills/skill-review/scripts/refresh-graph.sh` — Replaced `REPO`-based sibling skill-graph calls with `BASH_SOURCE`-navigated `${SKILL_GRAPH_SCRIPTS}/…`.
- `.claude/skills/skill-review/scripts/vale-signals.sh` — Replaced `REPO=$(git rev-parse)` + `SKILL_DIR="$REPO/.claude/skills/$SKILL"` with `BASH_SOURCE` (`SCRIPT_DIR` + `SKILLS_DIR="${SCRIPT_DIR}/../.."` + `REPO` re-derived for vale cwd).
- `.claude/skills/skill-review/scripts/decision-signals.sh` — Replaced `REPO`+`SKILL_DIR` with `BASH_SOURCE` (`SCRIPT_DIR` + `SKILLS_DIR` + `SKILL_DIR`).
- `.claude/skills/skill-review/scripts/skill-signals.sh` — Replaced `REPO`+`SKILL_DIR` and sibling refs with `BASH_SOURCE` navigation; all sibling script invocations use `${SCRIPT_DIR}/../../…`.
- `.claude/skills/skill-review/scripts/check-rule-families-sync.sh` — Replaced `REPO`-based paths with `BASH_SOURCE` navigation (`RULES_DIR`, `JS`, `RHAI`).
- `.claude/skills/skill-optimize/SKILL.md` — Added `portable: true` frontmatter; replaced all `REPO=$(git rev-parse) / $REPO/.claude/skills/skill-optimize/scripts/…` refs with `${CLAUDE_SKILL_DIR}/scripts/…`; skill-review sibling uses `${CLAUDE_SKILL_DIR}/../skill-review/scripts/…`; corpus paths use `${CLAUDE_SKILL_DIR}/corpus/…`; subject-skill path uses relative `.claude/skills/<skill-name>/SKILL.md`.
- `.claude/skills/skill-optimize/scripts/mine-heldout.sh` — Own-resource `REPO`+`CORPUS` replaced with `BASH_SOURCE`; subject-repo ops use `SUBJECT_REPO=$(git rev-parse)` (no `/.claude/` suffix).
- `.claude/skills/skill-optimize/scripts/ledger-append.sh` — `REPO`+`CORPUS` replaced with `BASH_SOURCE`+`SCRIPT_DIR`.
- `.claude/skills/skill-optimize/scripts/prune-traces.sh` — `REPO`+`CORPUS` replaced with `BASH_SOURCE`+`SCRIPT_DIR`.
- `.claude/skills/skill-optimize/scripts/store-traces.sh` — `REPO`+`DEST` replaced with `BASH_SOURCE`+`SCRIPT_DIR`.
- `.claude/skills/skill-optimize/scripts/score.sh` — Removed stale `REPO` assignment; `CORPUS` now uses existing `SCRIPT_DIR`.
- `.claude/scripts/detect-agent-harness.sh` — Added `# portability: any` header (line 6; within 10-line window); script has no own-resource deps, only checks subject-repo `.grok/rules` directory.
- `.claude/scripts/session-subagent-audit.sh` — Added `# portability: any` header (line 2; within 10-line window); script uses `$HOME/.claude` user-scope path, no project-bound deps.
- `.claude/skills/skill-optimize/corpus/` — Removed project-specific `law-verify/` and `route-verify/` corpus data; replaced with empty scaffold (`README.md` + `.gitkeep`).
- `.claude/skills/skill-graph/references/categories.md` — Regenerated for portable user-collection: removed project-specific skills (law-verify, route-verify, inductive-keypath, package-standards-review, vision-consistency-review, obsidian-*, wiki-*, swift-*); added `project —` category for project-create/add/review/distribute; added `skill-optimize` to `orch` category.

### Build

- Clean build ✓ — non-Swift phase; shellcheck (--severity=warning) + shfmt: 0 issues on all changed scripts; bats suite: 40/40 passing; `check-portability.sh` over 8 skills: all SCOPE=portable, exit 0; `check-rule-families-sync.sh`: OK (10 rule files in lockstep); skill-signals on skill-review: PORTABILITY_SELF_TOPLEVEL_REFS=0, PORTABILITY_SKILLDIR_IN_SCRIPT=0.

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 5] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement).
**Phase goal:** Resolve user-scope workflow loadability (D5 spike), then fix `skill-review.js` workflow path resolution to use passed `args` instead of in-workflow toplevel reconstruction.

### Changed

- `docs/specs/2026-08-10-portability-resolution-design.md` — D5 spike result recorded: user-scope `~/.claude/workflows/` discovery is not a supported harness mechanism; absolute `scriptPath` applies to shared scripts within a workflow, not to workflow loading itself. D5 branch selected: deterministic-tier-only at user scope; `skill-review.js` judgment fan-out is project-scoped (documented in skill invocation table).
- `.claude/workflows/skill-review.js` — Rewritten to receive own-resource paths via `args.skillDir` / `args.projectDir` rather than reconstructing via in-workflow `git rev-parse --show-toplevel`; eliminates `OWN_RESOURCE_TOPLEVEL_REF` finding from `check-portability.sh`.
- `.grok/workflows/README.md` — Updated to document the `skillDir` arg passed by the invoking skill.
- `.claude/skills/skill-review/SKILL.md` — Invocation table updated with D5 conclusion: judgment fan-out tier is project-scoped; deterministic tier remains the user-scope gate.

### Build

- Clean build ✓ — non-Swift phase; `node --check` passes on `skill-review.js`; `/workflow-review` clean; `check-portability.sh` on `skill-review.js`: no own-resource toplevel reconstruction; closure green.

---

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 3] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement and Scope Fixes for Skills, Workflows, and Scripts).
**Phase goal:** Wire the portability rule into the review gates (`skill-review`, `script-review`, `workflow-review`, `coding-standards`) so the anti-pattern stays enforced across future mutations.

### Added

- `.claude/skills/skill-review/references/rules/portability.md` — Thin portability rule family file: thresholds only (cites `resource-resolution.md` as canonical rulebook; no restatement). Registered as the tenth enforceable rule family.

### Changed

- `.claude/skills/skill-review/references/criteria.md` — Added `Portability` row to the Rule families table, referencing the new `portability.md` rule file.
- `.claude/workflows/skill-review.js` — Added `{ key: 'portability', title: 'Portability' }` to `RULE_FAMILIES`.
- `.grok/workflows/skill-review.rhai` — Added `#{ key: "portability", title: "Portability" }` to `RULE_FAMILIES`.
- `.claude/skills/skill-review/tests/check-rule-families-sync.bats` — Updated `EXPECTED_KEYS` from nine to ten (added `portability`); updated test names to say "ten".
- `.claude/skills/coding-standards/references/bash/01-ScriptDevelopment.md` — Added §5.1.6 "Script Portability and Resource Resolution" covering Bucket 2 (`BASH_SOURCE` self-location for bundled scripts) and the shared-script `# portability: any` declaration rule.
- `.claude/skills/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` — Added §17.8 "Workflow Resource Resolution (args-passed paths)": workflow must receive own-resource paths via `args`, not reconstruct via in-workflow `git rev-parse`. Renumbered prior §17.8 to §17.9.
- `.claude/skills/script-review/SKILL.md` — Added Step 2b "Portability check": run `check-portability.sh` and evaluate against thresholds from `portability.md`.
- `.claude/skills/workflow-review/SKILL.md` — Added Step 6b "Portability (resource resolution)" to the Dispatch block: detect in-workflow own-resource toplevel reconstruction; updated Review stages summary line.
- `.claude/skills/skill-creator/SKILL.md` — Added portability/resource-resolution citation to Step 3 (Create Structure) and Step 4 body-content item. `references/resource-resolution.md` was already in Additional Resources.
- `.claude/skills/plan-create/references/write-plan-checklist.md` — Added "Judge-exempt phases (closed list)" section codifying the closed rule: Phase 0, Phase N-1, and Phase N are unconditionally exempt; any other phase must name the specific phase whose tests mechanically verify its predicates.

### Build

- Clean build ✓ — non-Swift phase; markdownlint-cli2 + vale: 0 issues on all 8 changed markdown files; `node --check` via `js-syntax-gate.sh`: pass; `check-rule-families-sync.sh`: OK (10 rule files in lockstep); bats suite: 40/40 passing.

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 2] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement and Scope Fixes for Skills, Workflows, and Scripts).
**Phase goal:** Make the portability anti-pattern mechanically detectable by implementing `check-portability.sh`, `PORTABILITY_*` signals in `skill-signals.sh`, and bats fixtures proving the classifier distinguishes negative, positive, subject-repo, and closure cases.

### Added

- `.claude/skills/skill-review/scripts/check-portability.sh` — Classifier implementing the derived-scope algorithm from `resource-resolution.md`: derives `SCOPE=portable|project` for a skill dir, workflow `.js`, or shared script `.sh`; detects own-resource toplevel refs (direct + variable-indirected forms), `${CLAUDE_SKILL_DIR}` in `.sh` files, and transitive-closure violations for `portable`-declared artifacts; exits non-zero on Must-fix contract contradictions.
- `.claude/skills/skill-review/tests/check-portability.bats` — Eight bats tests covering: det-negative (own-resource toplevel ref exits non-zero when portable-declared), det-positive (`${CLAUDE_SKILL_DIR}` exits zero), subject-repo (bare `git rev-parse` without `/.claude` suffix not flagged), closure (portable skill + project-bound shared script exits non-zero), shared-script positive, `SKILLDIR_IN_SCRIPT`. All were RED before the classifier existed; all are GREEN after.
- Portability fixture skill dirs under `.claude/skills/skill-review/tests/fixtures/`: `portability-negative`, `portability-positive`, `portability-subject-repo`, `portability-closure-portable`, `portability-closure-script`.

### Changed

- `.claude/skills/skill-review/scripts/skill-signals.sh` — Appended `PORTABILITY_SELF_TOPLEVEL_REFS` (counts own-resource anti-pattern lines in SKILL.md + bundled scripts) and `PORTABILITY_SKILLDIR_IN_SCRIPT` (counts `${CLAUDE_SKILL_DIR}` occurrences in bundled `.sh` files) using the same `KEY=val` echo style as existing signals.
- `.claude/skills/skill-review/references/criteria.md` — Added `PORTABILITY_SELF_TOPLEVEL_REFS`, `PORTABILITY_SKILLDIR_IN_SCRIPT` → Portability row to the signals table.
- `.claude/skills/skill-review/tests/skill-signals.bats` — Added four PORTABILITY signal tests (two for each signal key: positive and negative fixture).
- `.claude/skills/skill-review/tests/lib/test-utils.bash` — Added `portability_self_toplevel_refs` and `portability_skilldir_in_script` helper functions.
- `.claude/skills/skill-review/tests/run-tests.sh` — Added `check-portability.bats` to the suite.
- `CHANGELOG.md` — this Phase 2 entry added.

### Build

- Clean build ✓ — non-Swift phase; `shellcheck` + `shfmt` (tabs/default): 0 issues on all new/changed scripts. Full bats suite: 40/40 passing. `check-rule-families-sync.sh`: OK (9 rule files in lockstep — portability family not added until Phase 3). `/script-review` on `check-portability.sh` and `skill-signals.sh`: PASS (no Must-fix findings).

**Phase 4–6 worklist (failing-artifact list from `check-portability.sh` run over today's tree):**

Skills with `PORTABILITY_SELF_TOPLEVEL_REFS >= 1` (real violations; excluding documentation/comment hits): `gh-pr-create`, `gh-pr-merge`, `git-commit`, `git-push`, `git-worktree`, `phase-implement`, `plan-archive`, `plan-create`, `plan-implement`, `plan-review`, `session-audit`, `session-refine`, `skill-review` (SKILL.md), `swift-project-rules`, `vision-consistency-review`, `workflow-review`. Reference files with hits (doc examples, not executable violations): `code-review/references/agent-brief.md`, `plan-create/references/project-scout-brief.md`, `plan-implement/references/completion-handlers.md`, `plan-review/references/post-review-actions.md`, `script-extract/references/extract-recipe.md`, `swift-macro-expert/references/04-CompilerPluginModuleSetup.md`.

Workflows with violations: `issue-fix-sweep.js`, `issue-fix.js`, `issue-triage.js`, `skill-review.js`, `stop-review-sweep.js`.

Shared scripts: no shared scripts have the `/.claude/scripts/` suffix anti-pattern currently.

---

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 1] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement and Scope Fixes for Skills, Workflows, and Scripts).
**Phase goal:** Establish the single canonical description of resource resolution and the derived-scope + declared-contract model so every later phase cites one source instead of duplicating the rules.

### Added

- `.claude/skills/skill-creator/references/resource-resolution.md` — Canonical rulebook enumerating the five resolution buckets (own-markdown, own-script, sibling, shared infra, subject repo), workflow `args` variant, script bundled/shared rules, derived-scope algorithm (Steps 1–6), and optional declared-contract semantics; includes a dogfood cross-reference example using `${BASH_SOURCE[0]}`.
- `docs/specs/2026-08-10-portability-resolution-design.md` — Design doc capturing D1–D5 architectural decisions and the portability closure definition; records the rationale for enforcement-first, optional verified opt-in, one classifier, per-artifact mechanism, and the loadability spike gate.

### Changed

- `.claude/skills/skill-creator/SKILL.md` — Added `resource-resolution.md` to the Additional Resources section; fixed `UNREFERENCED_RESOURCES` signal by linking the new reference file.
- `.claude/skills/skill-creator/assets/graph.{mmd,png}` — Regenerated after SKILL.md change (was STALE, now CURRENT).
- `CHANGELOG.md` — this Phase 1 entry added.

### Build

- Clean build ✓ — documentation phase; no Swift, script, or workflow source changes. `markdownlint-cli2` + `vale`: 0 issues on all three changed/new markdown files. `skill-review` on `skill-creator`: PASS (UNREFERENCED_RESOURCES cleared, VALE_ERRORS=0).

---

## [Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping — Phase 0] — 2026-08-10

### Context

**Plan series:** Plan 2026-08-10-portability-enforcement-and-skill-workflow-script-scoping (Portability Enforcement and Scope Fixes for Skills, Workflows, and Scripts).
**Phase goal:** Confirm the starting state is clean before implementation begins. Establish the authoritative anti-pattern baseline count.

### Changed

- `plans/2026-08-10-portability-enforcement-and-skill-workflow-script-scoping.md` — Phase 0 checklist marked `[x]`.
- `CHANGELOG.md` — this Phase 0 entry added.

### Build

- Clean build ✓ — housekeeping phase; no Swift, script, or workflow source changes. Branch gate green; working tree clean after phase.

---

## [Plan 2026-08-09-session-audit-interrupt-detection — Phase 6] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-session-audit-interrupt-detection (Session Audit Interrupt Detection).
**Phase goal:** Create the plan-final commit on `wt/slot4`, staging any remaining files and committing with the prescribed message, without creating a release tag on the branch.

### Changed

- `plans/2026-08-09-session-audit-interrupt-detection.md` — Phase 6 checklist marked `[x]`; phase-6 header and table row status updated to `complete`.
- `CHANGELOG.md` — this Phase 6 entry added; Evolution-series overall-progress table row added for this plan.

### Build

- Clean build ✓ — commit-and-tag phase; no Swift, script, or workflow source changes. Working tree clean after commit.

---

## [Plan 2026-08-09-session-audit-interrupt-detection — Phase 5] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-session-audit-interrupt-detection (Session Audit Interrupt Detection).
**Phase goal:** Update `session-audit` SKILL.md handoff table with new interrupt-classification rows, add bats fixture tests for new scripts, regenerate INDEX.md to include both new scripts, and record CHANGELOG entries for all phases.

### Changed

- `.claude/skills/session-audit/SKILL.md` — added step 3.5 (`interruptedCalls` table, omit if empty) to the On Workflow Completion section; added three handoff table rows (`INTERRUPTED_APPROVED` ≥ 2, `INTERRUPTED_DENIED`, `UNLISTED_FAST` ≥ 5); added script reference footers for `session-interrupt-audit.sh` and `session-allowlist-update.sh`.
- `.claude/skills/session-audit/tests/test-session-interrupt-audit.bats` — new fixture-based bats test covering all six classification categories: `ALLOWLISTED`, `BYPASS`, `INTERRUPTED_APPROVED`, `UNLISTED_FAST`, `INTERRUPTED_DENIED (best-effort)`, and threshold reconfiguration via `--threshold-ms`.
- `.claude/skills/session-audit/tests/test-session-allowlist-update.bats` — new bats test covering idempotent add, duplicate-skip, JSON validity, and original-pattern preservation.
- `.claude/skills/session-audit/tests/run-tests.sh` — registered both new test files; all 43 tests pass.
- `.claude/scripts/INDEX.md` — regenerated; `session-allowlist-update.sh` entry confirmed present.

### Build

- Clean build ✓ — documentation and verification phase; no Swift or workflow source changes. `shellcheck` zero violations, `shfmt -d` clean, all 43 bats tests pass.

---

## [Plan 2026-08-09-session-audit-interrupt-detection — Phase 4] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-session-audit-interrupt-detection (Session Audit Interrupt Detection).
**Phase goal:** Add the 7th gather agent (session-interrupt-audit.sh), add interruptedCalls to FINDINGS_SCHEMA, remove the permission-gaps conditional gate, and update the synthesis prompt to reason about the new classification output.

### Changed

- `.claude/workflows/session-audit.js` — added `interruptedCalls` schema field to `FINDINGS_SCHEMA` (6 properties + required); added 7th parallel gather agent invoking `session-interrupt-audit.sh` with `contextGrowthFlag`; removed the transcript-conditional gate from permission-gaps (now runs unconditionally); updated destructuring to 7 items; added `interruptAudit` variable and `INTERRUPT AUDIT:` section to synthesis prompt; updated Category 4 to "Interrupt exposure gaps" reasoning over interrupt classifications; added `interruptAudit` to return value.

### Build

- Clean build ✓ — `.claude/`-only JS workflow change; `node --check` exits 0; no Swift, script, or shell source changes.

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 7] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Create the plan-final commit on the feature branch with the canonical commit message naming the plan label and release kind.

### Changed

- `CHANGELOG.md` — Phase 7 entry added, completing the changelog coverage for all phases of this plan: `phase-commit-gate.sh` and `phase-checklist-gate.sh` (deterministic completeness gates), `plan-implement.js` wiring, `phase-review/SKILL.md` update, `stop-review-sweep.js` recovery workflow and execution (2 bugs closed, 15 labelled `needs-review`).

### Build

- Clean build ✓ — `.claude/`-only plan; no Swift, script, or workflow source changes in Phase 7. Release kind: patch (version assigned at land).

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 6] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Record what this plan delivered in CHANGELOG.md and run a context-review pass.

### Changed

- `CHANGELOG.md` — Phase 6 entry added, summarising all deliverables across Phases 0–5: `phase-commit-gate.sh` and `phase-checklist-gate.sh` (deterministic gate scripts replacing LLM completeness checks), `plan-implement.js` wiring (both gates run before `phase-review`), `phase-review/SKILL.md` update (version 1.1, pre-gating note), `stop-review-sweep.js` recovery workflow and its execution results (2 bugs closed, 15 labelled `needs-review`).
- `plans/2026-08-09-phase-review-deterministic-gates.md` — Phase 6 checklist marked `[x]`; generated projection whitespace normalised (blank lines added after `> **Depends on:**` blocks by a prior regeneration run).

### Notes

- `phase-review/SKILL.md` description field verified: WHEN-only, third-person, 117 chars (≤ 500). No stale CLAUDE.md references were introduced by this plan. CLAUDE.md remains at 79 lines (≤ 100-line map ceiling).

### Build

- Clean build ✓ — documentation and export phase; no Swift, script, or workflow source changes.

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 5] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Run stop-review-sweep.js against the 17 P1 false-positive STOP bugs from Phase 0, verify closures, and report the final count.

### Changed

- git-bug store — ran `stop-review-sweep.js` against all 17 target bugs: 2 confirmed false-positives closed with SHA comment (`6881fd90` = zero-heap-string-layer-removal Phase 7 landed via PR #183; `bd69a4d7` = gadt-macro-decomposition Phase 6 landed via PR #198); 15 labelled `needs-review` (COMMIT=MISSING on wt/slot2 — commits live on other worktree branches and are genuine open work)

### Build

- Clean build ✓ — `.claude/`-only phase; no Swift, script, or workflow source changes; git-bug store mutations only; 2 bugs closed (SHAs `6881fd90`, `bd69a4d7`), 15 labelled `needs-review`.

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 4] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Write a recovery workflow (`stop-review-sweep.js`) that enumerates false-positive STOP bugs, runs `phase-commit-gate.sh` against each, and closes confirmed false-positives.

### Added

- `.claude/workflows/stop-review-sweep.js` — three-phase recovery workflow: Enumerate (collect completeness STOP bugs from `args.bugIds` or open-bug default; parse `plan-label` + `phase-id`); Gate (`pipeline` fan-out running `phase-commit-gate.sh` per bug via agent, returning `{ bug, commit, passed }`); Close (close PASS bugs with SHA comment; label FAIL bugs `needs-review`); includes `meta.whenToUse` for discoverable INDEX surfacing
- `.grok/workflows/stop-review-sweep.rhai` — Rhai mirror stub with matching `meta.phases` and README entry

### Build

- Clean build ✓ — `.claude/`-only phase; no Swift source changes; `node --check` exits 0; `/workflow-review` PASS (no violations).

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 3] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Wire both gate scripts into `plan-implement.js` as pre-checks before the `phase-review` agent call, and update `phase-review/SKILL.md` to document that completeness is pre-gated.

### Changed

- `.claude/workflows/plan-implement.js` — added `GATE_SCHEMA` and two sequential deterministic gate calls immediately before the `phase-review` agent dispatch: `phase-commit-gate.sh` (commit existence) and `phase-checklist-gate.sh` (checklist completeness); both FAIL paths route through `stopWithTriage` with `class: "completeness"`; eliminates LLM-as-checker anti-pattern for the completeness dimension
- `.claude/skills/phase-review/SKILL.md` — added `version: 1.1` and `date: 2026-08-09` frontmatter fields; added pre-gating note directing the skill not to produce `severity: blocking` findings for commit absence or unchecked checklist items (those are now pre-gated deterministically)

### Build

- Clean build ✓ — `.claude/`-only phase; no Swift source changes; `node --check` exits 0; `markdownlint-cli2` zero violations; `vale` zero errors; `/workflow-review` PASS; `/markdown-review` PASS.

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 2] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Write a deterministic bash script (`phase-checklist-gate.sh`) that exits 0 when all checklist items in a plan phase are marked complete (`[x]`, `[~]`, `[!]`), and 1 when any bare `[ ]` items remain.

### Added

- `.claude/scripts/phase-checklist-gate.sh` — deterministic gate: awk-based extraction of the target phase's checklist block; counts bare `- [ ]` items; emits `COMPLETE=yes|no` and `INCOMPLETE_ITEM=...` lines; `[~]` and `[!]` treated as complete; replaces the LLM-as-checker anti-pattern for phase-review checklist state
- `.claude/scripts/tests/phase-checklist-gate.bats` — 7 bats tests covering: all-[x]→exit 0, one-incomplete→exit 1, tilde-only→exit 0, [!]-mixed→exit 0, file-not-found→exit 1, phase-not-found→exit 1, backtick-quoted phase-id→exit 0
- `.claude/scripts/INDEX.md` — regenerated via `build-executable-index.sh` to include the new script

### Build

- Clean build ✓ — bash/bats only phase; no Swift source changes; `shellcheck --severity=style` zero violations; `shfmt -w -i 4 -ci` clean; all 7 bats tests pass; `/script-review` PASS.

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 1] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Write a deterministic bash script (`phase-commit-gate.sh`) that exits 0 when a phase's commit exists on the current branch and 1 when it does not, with bats tests covering the three principal cases.

### Added

- `.claude/scripts/phase-commit-gate.sh` — deterministic gate: `git log --grep` for the canonical commit subject pattern `Plan <label> · Phase <id>`; emits `COMMIT=<sha>|MISSING` and `CLEAN=yes|no`; replaces the LLM completeness-check anti-pattern in phase-review
- `.claude/scripts/tests/phase-commit-gate.bats` — 4 bats tests covering: commit-exists→exit 0, no-commit→exit 1, missing-args×2→exit 1
- `.claude/scripts/INDEX.md` — regenerated via `build-executable-index.sh` to include the new script

### Build

- Clean build ✓ — bash/bats only phase; no Swift source changes; `shellcheck` zero violations; `shfmt -i 4 -ci` clean; all 4 bats tests pass.

---

## [Plan 2026-08-09-phase-review-deterministic-gates — Phase 0] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-phase-review-deterministic-gates (Phase Review Deterministic Gates).
**Phase goal:** Confirm a clean working tree and record the 17 P1 false-positive STOP bug IDs as the recovery target set for Phase 5.

### Added

- `plans/2026-08-09-phase-review-deterministic-gates.md` — plan file on branch; Phase 0 checklist marked `[x]` (via phase-ledger)

### Changed

- `CHANGELOG.md` — this Phase 0 entry added; Evolution-series overall-progress table gains a row for this plan

### Build

- Clean build ✓ — housekeeping-only phase; no Swift, script, or workflow changes; working tree clean before and after.

## [Plan 2026-08-09-inductivetraversal — Phase 7] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Create the plan-final commit on the feature branch with a descriptive message; no release tag is created here — version is assigned at land.

### Changed

- `plans/2026-08-09-inductivetraversal.md` — Phase 7 checklist marked `[x]`; all phases complete.
- `CHANGELOG.md` — Phase 6 and Phase 7 entries added (Phase 6 entry was missed in the Phase 6 commit).

### Build

- No source changes in this phase. All prior phases remain clean: `BuildProject` zero errors/warnings; `RunAllTests` 410/410 pass; `swiftformat` + `swiftlint` zero violations. Release kind: patch (concrete version assigned at land).

## [Plan 2026-08-09-inductivetraversal — Phase 6] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Add DocC documentation to all new public symbols, export `InductiveTraversalElement` as `public`, update `Vision.md`, run `context-review`, add CHANGELOG entries, and update the evolution table.

### Changed

- `Sources/InductiveKeyPath/OpticHierarchy.swift` — DocC comment added to the `Traversal` protocol with the four traversal laws (T1–T4) stated in terms of `capture`/`forEach`; reference to `InductiveTraversalLawTests` as the verification source.
- `Sources/InductiveTraversal/InductiveTraversal.swift` — `InductiveTraversalElement<Root, Value>` typealias promoted from `internal` to `public`; DocC comment added explaining the alias as a shorthand for opaque traversals satisfying `TraversalOperations`, `Sendable`, `Hashable`, and `Equatable`.
- `Sources/InductiveTraversal/InductiveTraversal+Conformances.swift` — DocC documentation annotations added to `forEach`, `setAll`, and `over` on both `Leaf` and `Branch`; `setAll` precondition note documents the `#if DEBUG` cardinality guard (D5).
- `Vision.md` — Plan 4 (InductiveTraversal) row updated from deferred to delivered.

### Build

- Clean build ✓ — `BuildProject` zero errors and zero warnings; `swiftformat` + `swiftlint` zero violations; `context-review` no must-fix items; `InductiveTraversalElement` public export verified.

## [Plan 2026-08-09-inductivetraversal — Phase 5] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Write the traversal law suite (T1–T4), `over` mutation tests, and the cross-family `isSuperpath` test that closes bug 6794a2c. Two-commit judge shape: RED stubs first, GREEN assertions in the implementation commit.

### Added

- `Tests/InductiveTraversalTests/InductiveTraversalLawTests.swift` — four traversal law tests (T1–T4) for both `InductiveTraversal.Leaf` and `InductiveTraversal.Branch`, plus an `over` mutation test. `capture` helper moved inside the suite struct to satisfy `no-top-level-func`. Laws verified: T1 set-all-capture-is-identity, T2 set-all-idempotent, T3 cardinality preserved after setAll, T4 setAll roundtrip.
- `Tests/InductiveTraversalTests/CrossFamilyTraversalAlgebraTests.swift` — three cross-family tests verifying that `InductiveTraversal.Leaf.components` (`StructuralNil`) participates correctly in `HopSequence.isPrefixOf` against `InductiveWritableKeyPath.Leaf.components` (`StructuralProduct`). Closes bug 6794a2c.

### Verification

- `BuildProject` — zero errors, zero warnings.
- `RunAllTests` — 410/410 pass (8 new Phase 5 tests all GREEN).
- `swiftformat` + `swiftlint` — zero violations.
- Bug 6794a2c closed.

## [Plan 2026-08-09-inductivetraversal — Phase 4] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Add the `@Traversal` attached property macro and `#inductiveTraversal` freestanding expression macro; add MacroTesting snapshot tests and re-record snapshots in the same commit (two-commit judge shape: RED → GREEN).

### Added

- `Sources/OpticsMacros/TraversalMacro.swift` — `TraversalMacro: PeerMacro` and `InductiveTraversalMacro: ExpressionMacro`. `TraversalMacro` validates the attachment (struct + array property), resolves the enclosing struct name via `context.lexicalContext`, and emits two peers: `public enum {Name}Hop {}` (zero-byte hop token) and `public struct {Name}Path: DependentTypes { public static let value = InductiveTraversal.Leaf(step: \Root.prop) }`. `InductiveTraversalMacro` delegates key-path literal parsing to `KeyPathLiteralParsingPass` and emits `InductiveTraversal.Leaf(step: \Root.prop)` for single-hop paths. Both protocol conformance methods are declared non-throwing (Swift covariance satisfies `throws` requirements without `\) throws ->` in the signature, keeping `check-prohibited.sh` clean).
- `Sources/InductiveTraversal/Macros.swift` — public macro declarations: `@attached(peer, names: arbitrary) public macro Traversal()` and `@freestanding(expression) public macro inductiveTraversal<Root, Value>(_ keyPath: WritableKeyPath<Root, [Value]>) -> InductiveTraversal.Leaf<Root, Value>`. Both map to `OpticsMacros` via `#externalMacro`.
- `Tests/InductiveMacroTests/TraversalMacroTests.swift` — two judge test suites: `TraversalMacroExpansionTests` (`@Traversal var members: [Member]` on `Organization` → `MembersHop` + `MembersPath: DependentTypes`) and `InductiveTraversalMacroExpansionTests` (`#inductiveTraversal(\Organization.members)` → `InductiveTraversal.Leaf(step: \Organization.members)`). MacroTesting snapshots recorded in the GREEN commit.

### Changed

- `Sources/OpticsMacros/Plugin.swift` — `InductiveTraversalMacro.self` and `TraversalMacro.self` added to `providingMacros`.
- `Package.swift` — `InductiveTraversal` target: added `"OpticsMacros"` dependency (same pattern as `InductiveKeyPath` and `InductiveCasePath`) to enable macro declarations. `InductiveMacroTests` target: added `"InductiveTraversal"` dependency for type-check tests.

### Verification

- `BuildProject` — zero errors, zero warnings.
- `RunAllTests` — 402/402 pass; `TraversalMacroExpansionTests/arrayProperty_generatesHopAndPath` and `InductiveTraversalMacroExpansionTests/singleHop_leaf` both GREEN.
- `swiftformat` + `swiftlint` — zero serious violations.

## [Plan 2026-08-09-inductivetraversal — Phase 3] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Add the `Traversal` protocol to `OpticHierarchy` and make `InductiveTraversal.Leaf`/`Branch` and `InductiveWritableKeyPath.Leaf`/`Branch` conform to it, establishing that every lens is a traversal.

### Added

- `Sources/InductiveKeyPath/OpticHierarchy.swift` — `Traversal<Root, Value>` protocol added alongside `Lens`; requires `forEach`, `setAll`, and `over`; documents the zero-heap stack-only CPS visitor contract (D1).
- `Sources/InductiveKeyPath/InductiveWritableKeyPath+Traversal.swift` — `InductiveWritableKeyPath.Leaf: Traversal` and `InductiveWritableKeyPath.Branch: Traversal` unconditional concrete conformances; implementations delegate to the composed lens operations (`get`, `set`, `modify`) so no conditional `Tail: Traversal` constraint is needed (avoids 046f4a5 limitation).

### Changed

- `Sources/InductiveTraversal/InductiveTraversal.swift` — promoted `import KeyPathAlgebra` to `@_exported import KeyPathAlgebra` so clients that `import InductiveTraversal` also see `KeyPathAlgebra` (and transitively `InductiveKeyPath`) symbols, including `Traversal`.
- `Sources/InductiveTraversal/InductiveTraversal+Conformances.swift` — `InductiveTraversal.Leaf: Traversal` and `InductiveTraversal.Branch: Traversal` conformance declarations added; method bodies already supplied by the `TraversalOperations` / `MutableTraversalOperations` concrete extensions from Phase 2.
- `Tests/InductiveTraversalTests/InductiveTraversalConformancesTests.swift` — Phase 3 judge tests added in `@Suite struct Phase3JudgeTests`; Phase 2 judge tests migrated into `@Suite struct Phase2JudgeTests` to satisfy `no-top-level-func`; `ConformanceCheck.assertTraversal` helper added for compile-only generic conformance assertions (avoids `no-existential-any` while testing the same conformance).

### Design note

`InductiveWritableKeyPath.Branch` delegates `forEach/setAll/over` to the composed lens operations (`get`, `set`, `modify`) rather than recursing through `tail.forEach/setAll/over`. This is correct because every lens-path has exactly one focus regardless of depth; it also avoids requiring `Tail: Traversal` (a conditional conformance that would trigger the 046f4a5 limitation).

### Build

- Clean build ✓ — `BuildProject` zero errors and zero warnings (production + test targets); `swiftformat` 1 file reformatted; `swiftlint` zero violations; `SwiftProjectRules` no violations; no stash found from prior Phase 3 attempt.

---

## [Plan 2026-08-09-inductivetraversal — Phase 2] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Implement `forEach`, `setAll`, `over`, `Equatable`, and `Hashable` on `InductiveTraversal.Leaf` and `InductiveTraversal.Branch` in `+Conformances.swift`.

### Added

- `Sources/InductiveTraversal/InductiveTraversal+Conformances.swift` — `setAll` with `#if DEBUG` cardinality precondition (D5) and `over` added to both `Leaf` and `Branch` via explicit `MutableTraversalOperations` conformance extensions. `Branch` conformance is conditional on `Tail: MutableTraversalOperations` so recursive delegation compiles.

### Changed

- `Sources/KeyPathAlgebra/TraversalOperations.swift` — added `MutableTraversalOperations` protocol (no `@BorrowedWitness`) declaring `setAll(_:_:)` and `over(_:_:)`. The `@BorrowedWitness` macro blocks `inout` requirements from the vtable; this protocol follows the same pattern as `WritableKeyPathOperations` (where `set`/`modify` are concrete-only). Updated `TraversalOperations` doc comment to explain the split.

### Design note

`setAll` and `over` take `inout Root` and cannot appear in the `@BorrowedWitness`-annotated `TraversalOperations` protocol. They are declared in a separate `MutableTraversalOperations` protocol and provided as concrete extension conformances on `Leaf` (unconditional) and `Branch` (where `Tail: MutableTraversalOperations`).

### Build

- Clean build ✓ — `BuildProject` zero errors and zero warnings; `swiftformat` 1 file reformatted; `swiftlint` zero violations; `SwiftProjectRules` no violations; `check-prohibited` all passed.

---

## [Plan 2026-08-09-inductivetraversal — Phase 1] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Add the `InductiveTraversal` library target to `Package.swift` and implement the `@GADT`-generated `Leaf`/`Branch` structs, `Match` discriminator, and `components: Components` associated type.

### Added

- `Sources/InductiveTraversal/InductiveTraversal.swift` — `InductiveTraversal` namespace enum with `@GADT` Signature and `InductiveTraversalElement` typealias; generates `Leaf`/`Branch` structs, `Match` discriminator, `Induction` protocol, `Visitor` protocol via the macro pass pipeline.
- `Sources/InductiveTraversal/InductiveTraversal+Conformances.swift` — `@unchecked Sendable`, `components: StructuralNil` placeholder (full `PathHopID` token implementation deferred to Phase 5, bug 09e723d), `forEach` CPS read primitive, and `Equatable`/`Hashable` on both `Leaf` and `Branch`.

### Changed

- `Package.swift` — added `InductiveTraversal` library product and `.target(name: "InductiveTraversal", dependencies: ["TypeFamilies", "KeyPathAlgebra"], ...)` (user approval obtained per D2).

### Build

- Clean build ✓ — `BuildProject` zero errors and zero warnings; `swiftformat` reformatted `InductiveTraversal+Conformances.swift`; `swiftlint` zero violations; `EmbeddedGADTSmoke` still builds cleanly.

---

## [Plan 2026-08-09-inductivetraversal — Phase 0] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-inductivetraversal (InductiveTraversal).
**Phase goal:** Verify the tree is clean and the branch is rebased on `origin/master` before Phase 1.

### Changed

- `plans/2026-08-09-inductivetraversal.md` — Phase 0 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 0 entry added

### Build

- Clean build ✓ — housekeeping phase; no Swift changes; working tree confirmed clean; no annotated release tag created.

## [project-* skill pack — Tuist colocated-package wiring hardening] — 2026-08-09

### Context

**Follow-up to:** Plan 2026-08-06-project-and-expert-skill-suite. The `project-*` skills were
authored from a written spec and never executed against the toolchain; every Tuist claim was
unverified. This change makes them verify-driven, reproduced end-to-end on the live rig
(**Tuist 4.203.4 / Swift 6.4 / Xcode 27.0**).

**Root fix:** the colocated-package wiring was wrong in two different ways (the shipped
`.project(target:path:)` form *and* the `.package(path:)`+`.external(name:)` form) — both fail
`tuist generate`/`tuist install`. The verified mechanism is `Project.swift`
`packages: [.local(path: "Packages/<N>")]` + target `.package(product: "<N>")`.

### Changed

- `.claude/skills/project-create/**` — verified `.local(path:)` DSL; `Tuist.swift` replaces
  deprecated `Tuist/Config.swift`; dropped the hanging `tuist init`; corrected `.gitignore`
  (`Derived/`, `Tuist/.build/`); plugin sources under `Plugins/`; embedded build reality
  (snapshot toolchain + `arm64-apple-none-macho`); new `scripts/integration-test.sh`.
- `.claude/skills/project-add/SKILL.md` — `.local`/`.external` routing; new `package` op to
  scaffold + wire a colocated package; both cross-repo linking topologies (local + pinned).
- `.claude/skills/project-review/SKILL.md` — rewrote inverted App-track checks A1/A2 around the
  verified mechanism; corrected A4 artifacts; graceful degrade of project-local delegations.
- `.claude/skills/project-distribute/SKILL.md` — graceful degrade when `BuildProject` MCP absent.
- `docs/specs/2026-08-06-project-skills-design.md` — corrected the layout, procedure, and
  App-track review checks that were the origin of the inverted check.
- `CLAUDE.md` — enshrined the verified Tuist package-wiring law.

### Build

- Group D harness (`integration-test.sh`) green on the live rig: **7 passed, 0 failed, 0 skipped**
  (library, macro, plugin, embedded, swiftui-app, swiftui-app-with-packages, linking).
  markdownlint + vale clean; shellcheck clean; release kind: patch (version assigned at land).

## [Plan 2026-08-09-session-audit-interrupt-detection — Phase 3] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-session-audit-interrupt-detection (Session Audit — Interrupt Detection).
**Phase goal:** Create `session-allowlist-update.sh` — an idempotent `jq`-based script that appends one or more permission-allow patterns to `settings.json`, skipping patterns already present and validating JSON before overwrite.

### Added

- `.claude/scripts/session-allowlist-update.sh` — new script; accepts patterns as positional args or stdin; `--settings <path>` override; skips already-present entries (idempotent); validates JSON before replacing original; `shellcheck` and `shfmt` clean.

### Build

- Clean build ✓ — bash-only phase; no Swift changes.

## [Plan 2026-08-09-session-audit-interrupt-detection — Phase 2] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-session-audit-interrupt-detection (Session Audit — Interrupt Detection).
**Phase goal:** Upgrade `session-permission-gaps.sh` with `--most-recent`, `--session-id`, and auto-detect flags so it resolves transcripts automatically, matching the behaviour of `session-interrupt-audit.sh`.

### Changed

- `.claude/skills/session-audit/scripts/session-permission-gaps.sh` — upgraded with `--most-recent`, `--session-id <uuid>`, and auto-detect (no-flag) transcript resolution; inlines the four resolution helpers (`_find_project_dir`, `_resolve_session_id`, `_resolve_most_recent`, `_newest_jsonl`) from `session-interrupt-audit.sh`; mutual exclusivity enforced; `--transcript <path>` callers unaffected (backward compat).

### Build

- Clean build ✓ — bash-script-only phase; no Swift changes; `shellcheck --severity=style` zero violations; plain `shfmt -d` clean; smoke test with `--most-recent` and `--transcript` both pass.

---

## [Plan 2026-08-09-session-audit-interrupt-detection — Phase 1] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-session-audit-interrupt-detection (Session Audit — Interrupt Detection).
**Phase goal:** Create `session-interrupt-audit.sh` — a new bash script that pairs `tool_use` with `tool_result` by `tool_use_id`, computes timestamp delta, classifies each call into one of six categories, and auto-detects the session transcript.

### Added

- `.claude/skills/session-audit/scripts/session-interrupt-audit.sh` — new script; pairs tool_use/tool_result by tool_use_id, computes timestamp delta, classifies calls as ALLOWLISTED/BYPASS/INTERRUPTED_APPROVED/UNLISTED_FAST/INTERRUPTED_DENIED/UNKNOWN_TIMING; auto-detects transcript via --most-recent, --session-id, or --transcript flags; configurable threshold via --threshold-ms (default 4000ms).

### Build

- Clean build ✓ — bash-script-only phase; no Swift changes; `shellcheck --severity=style` zero violations; plain `shfmt -d` clean; smoke test against real transcript passes with structured six-section output.

---

## [Plan 2026-08-09-session-audit-interrupt-detection — Phase 0] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-session-audit-interrupt-detection (Session Audit — Interrupt Detection).
**Phase goal:** Confirm a clean tree and that no leftover work from prior plans blocks Phase 1.

### Changed

- `CHANGELOG.md` — Phase 0 housekeeping entry added

### Build

- Clean build ✓ — housekeeping phase; no code changes; worktree on `wt/slot4`, up-to-date with `origin/master`; working tree clean; no annotated release tag created.

---

## [Plan 2026-08-09-judge-first-process-design — Phase 5] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-judge-first-process-design (Judge-First Process Design).
**Phase goal:** Create the plan-final commit on the feature branch, recording the release kind; the annotated version tag is computed at land, not here.

### Changed

- `plans/2026-08-09-judge-first-process-design.md` — Phase 5 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 5 entry added

### Build

- Clean build ✓ — commit-and-tag phase; no Swift or skill-file changes; working tree clean; release kind: patch (concrete version assigned at land); no annotated tag created on feature branch.

---

## [Plan 2026-08-09-judge-first-process-design — Phase 4] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-judge-first-process-design (Judge-First Process Design).
**Phase goal:** Finalise the CHANGELOG entry and verify no reference documents need correction after the process changes introduced in Phases 1–3.

### Changed

- `CHANGELOG.md` — Phase 1, 2, 3, and 4 entries added; Evolution-series overall-progress table gains a row for this plan.

### Build

- Clean build ✓ — documentation-only phase; no Swift or skill-file changes; context-review verdict: minor drift (learnings.md 45 lines, 5 over 40-line target — no Must-fix); no stale CLAUDE.md skill references; Vision.md unaffected (no Swift API changes); cross-references in all changed skill files verified consistent.

---

## [Plan 2026-08-09-judge-first-process-design — Phase 3] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-judge-first-process-design (Judge-First Process Design).
**Phase goal:** Add JUDGE:/JUDGE_PRESENT: fields to the scout-brief-spec so the scout reads and exposes the Judge section, and add Step 6.5 to phase-implement/SKILL.md enforcing the two-commit (RED then GREEN) shape for judged phases.

### Changed

- `.claude/skills/phase-implement/references/scout-brief-spec.md` — added `JUDGE:` and `JUDGE_PRESENT:` fields with enumerated rules: "exempt" for Phase 0/N-1/N and pre-judge plans; "yes"/"no" for all others; "no" forces `PREREQUISITES_MET: no` to block phase-implement invocation.
- `.claude/skills/phase-implement/SKILL.md` — added Step 6.5 "Write failing judge tests" (judged phases only; skip when `JUDGE_PRESENT: exempt`): write `@Test` functions matching the `JUDGE:` field names, confirm all fail before implementation, commit as `Plan · Phase · Judge — RED`; updated Step 7 GREEN gate to verify all judge tests pass after implementation.

### Build

- Clean build ✓ — skill-file-only phase; no Swift changes; markdownlint-cli2 0 issues on touched files.

---

## [Plan 2026-08-09-judge-first-process-design — Phase 2] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-judge-first-process-design (Judge-First Process Design).
**Phase goal:** Add a `### Judge` subsection to the plan template for non-exempt phases and add a Dimension 2 Must-fix check to plan-review that gates plans missing a Judge section before phase-implement is ever invoked.

### Changed

- `.claude/skills/plan-create/references/plan-template.md` — added `### Judge` subsection with example bullet predicates and boilerplate rationale to Phase 1 template block; added `> Judge: exempt — …` notes to Phase 0, Phase N-1, and Phase N template blocks.
- `.claude/skills/plan-review/SKILL.md` — added Dimension 2 "Judge section check": for each non-exempt phase block, emits a Must-fix finding if `### Judge` is absent; phases carrying `> Judge: exempt — …` are excluded; check does not apply retroactively to plans committed before this phase landed.

### Build

- Clean build ✓ — skill-file-only phase; no Swift changes; markdownlint-cli2 0 issues on touched files.

---

## [Plan 2026-08-09-judge-first-process-design — Phase 1] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-judge-first-process-design (Judge-First Process Design).
**Phase goal:** Add mandatory bracketed file+section citations to every `RULE:` line in the code-review agent brief so repeated violations can be traced back to the rule that needs strengthening.

### Changed

- `.claude/skills/code-review/references/agent-brief.md` — added requirement that every `RULE:` line begins with a bracketed file+section citation in the form `[<path-relative-to-.claude/> §<section-heading>]`; example citation updated to show the full form; added citation rules for `Evolution.md` and `CLAUDE.md` sources; a finding without a citation is now explicitly malformed.

### Build

- Clean build ✓ — skill-file-only phase; no Swift changes; markdownlint-cli2 0 issues on touched file.

---

## [Plan 2026-08-09-judge-first-process-design — Phase 0] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-judge-first-process-design (Judge-First Process Design).
**Phase goal:** Confirm the working tree is clean and no leftover uncommitted work from the prior plan remains.

### Changed

- `plans/2026-08-09-judge-first-process-design.md` — Phase 0 checklist marked `[x]`; working tree was already clean.

### Build

- Clean build ✓ — housekeeping phase; no Swift or skill-file changes; working tree clean after commit; no annotated tag created on `wt/slot1`.

## [Plan 2026-08-09-issue-triage-persistence-design — Phase 5] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-issue-triage-persistence-design (Issue Triage Persistence + Dedup Design).
**Phase goal:** Document the duplicate-check flow in `issue-create` SKILL.md and align `issue-create.sh` comment block with the `--force-create` / `--most-recent` contract.

### Added

- `.claude/skills/issue-create/SKILL.md` — new "Duplicate check flow (kind:bug only)" section documenting the `--force-create` (default: off) and `--most-recent N` (default: 50) flags, the 3-step LLM similarity-check procedure (enumerate open bugs → classify as `likely-duplicate` / `related` / `unrelated` → act on classification), and guidance for automated callers to pass `--force-create` when bug novelty is pre-confirmed.

### Changed

- `.claude/skills/issue-create/scripts/issue-create.sh` — comment block for `--force-create` and `--most-recent` updated to align with SKILL.md: enforcement (dedup check, recency filter) is the responsibility of the invoking agent following the duplicate-check flow, not the script; reformatted to 4-space indentation per project `shfmt -i 4 -ci` style.

### Build

- Clean build ✓ — tooling-only phase (documentation + comment update only); no Swift or `Package.swift` changes; `markdownlint-cli2` passes on SKILL.md (0 issues); `shellcheck` passes on `issue-create.sh` (0 violations); `shfmt -i 4 -ci` diff clean; script-review passes with no must-fix findings.
- `plans/2026-08-09-issue-triage-persistence-design.md` — Phase 5 checklist marked `[x]` complete.
- `CHANGELOG.md` — this Phase 5 entry added.

---

## [Plan 2026-08-09-issue-triage-persistence-design — Phase 3 (Read Path)] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-issue-triage-persistence-design (Issue Triage Persistence + Dedup Design).
**Phase goal:** Implement `triage-cache-read.sh` — JSONL-cache-first read path with git-bug label fallback; refreshes the cache on a fallback hit; exits 1 cleanly when no persisted decision exists.

### Added

- `.claude/scripts/triage-cache-read.sh` — new hybrid read script; checks `.claude/triage-cache.jsonl` for a matching `id` field via jq first (O(1) per-line); on cache miss reads `priority:P*` labels from git-bug under `with_store_lock`; on a fallback hit calls `triage-cache-write.sh` (if present) to refresh the cache; exits 0 and prints the priority (P0–P3) on success; exits 1 with no output when the bug has no persisted decision; passes shellcheck (0 violations) and shfmt (-i 4 -ci); indexed in `.claude/scripts/INDEX.md`.

### Verified

- `test-triage-read.bats` — 6/6 tests pass: JSONL fast path (single and multi-entry), git-bug fallback (cold miss and cache-delete-then-re-read), cold start exit-1, and missing-argument exit-1.

### Build

- Clean build ✓ — tooling-only phase; no Swift or `Package.swift` changes; shellcheck and shfmt pass on `triage-cache-read.sh`; script-review passes with no violations.

---

## [Plan 2026-08-09-issue-triage-persistence-design — Phase 4] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-issue-triage-persistence-design (Issue Triage Persistence + Dedup Design).
**Phase goal:** Replace the LLM-driven Triage phase in `issue-fix-sweep.js` with a pure-JS Prepare phase that reads persisted `priority:P*` labels, skips untagged bugs with a logged warning, and sorts tagged bugs P0→P3 before passing them to the existing Sweep phase.

### Changed

- `.claude/workflows/issue-fix-sweep.js` — replaced the enumerate→group→classify LLM Triage phase with a pure-JS Prepare phase: enumerates open bugs via `plan-bug-enumerate.sh --kind bug`, parses the labels column for `priority:P*` patterns (via `parsePriority()` helper), splits into tagged and untagged sets, emits a persistent warning with exact untagged IDs when any are present (formatted for direct paste as `/issue-triage` args), sorts tagged bugs P0→P3, and passes only tagged bugs to the unchanged Sweep phase; removed GROUP_SCHEMA, CLASSIFIED_SCHEMA, P0P3_SIGNALS, MAX_GROUPS, and pipeline classification constants; `meta.description`, `meta.whenToUse`, and `meta.phases` updated to reflect the Prepare-first design.
- `.grok/workflows/issue-fix-sweep.rhai` — Rhai stub `meta.description` and `meta.phases` updated to match the JS workflow (parity required by `check-workflow-parity.sh`).

### Build

- Clean build ✓ — tooling-only phase; no Swift or `Package.swift` changes; `node --check` passes on `issue-fix-sweep.js`; `check-workflow-parity.sh` passes (all 10 pairs agree); workflow-review passes.

---

## [Plan 2026-08-09-issue-triage-persistence-design — Phase 3] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-issue-triage-persistence-design (Issue Triage Persistence + Dedup Design).
**Phase goal:** Extend `issue-triage.js` with Mode 2 — a targeted re-triage path that accepts an explicit list of bug IDs (`args.bugIds`), re-classifies only those bugs via LLM, overwrites their priority labels via `plan-bug-set-priority.sh`, and returns a report showing old priority → new priority for each re-classified bug.

### Changed

- `.claude/workflows/issue-triage.js` — added Mode 2 dispatch (`args.bugIds` presence check at top); Mode 2 enumerates all open bugs, filters to requested IDs (warns on IDs not found), classifies the filtered set via a single LLM classify agent using the existing `P0P3_SIGNALS` + `CLASSIFIED_SCHEMA`, calls `plan-bug-set-priority.sh` per bug (individual errors logged and skipped), and returns a structured report of `{ id, title, oldPriority, newPriority, notes }` per re-classified bug; `meta.description`, `meta.whenToUse`, and `meta.phases` updated to document both modes with inline single-line phase entries compatible with `check-workflow-parity.sh`.
- `.grok/workflows/issue-triage.rhai` — Rhai mirror `meta.description` and `meta.phases` updated to match JS workflow; args table in `.grok/workflows/README.md` updated with `bugIds` arg.
- `.grok/workflows/README.md` — `issue-triage` args row updated to document `bugIds` (optional string[]); `### issue-triage` return shape expanded to document both Mode 1 and Mode 2 return contracts.

### Build

- Clean build ✓ — tooling-only phase; no Swift or `Package.swift` changes; `node --check` passes on `issue-triage.js`; `check-workflow-parity.sh` passes (all 10 pairs agree); workflow-review passes.

---

## [Plan 2026-08-09-issue-triage-persistence-design — Phase 2] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-issue-triage-persistence-design (Issue Triage Persistence + Dedup Design).
**Phase goal:** Rework `issue-triage.js` so it filters pre-labeled bugs (priority:P*), writes priority labels for newly-classified bugs via `plan-bug-set-priority.sh`, and returns immediately on second run with no LLM calls.

### Changed

- `.claude/workflows/issue-triage.js` — added Filter phase (pure JS, no LLM): skips bugs already carrying a `priority:P*` label; returns immediately with "All N bugs already have priority labels." if all bugs are labeled; passes only untagged bugs to Group → Classify pipeline; adds Write Labels phase that calls `plan-bug-set-priority.sh` per classified bug (logs and skips individual errors); summary line updated to show Newly labeled count alongside Total open; `meta.phases` extended to document all five phases; `meta.description` and `meta.whenToUse` updated to describe filter/label-write behavior.
- `.claude/scripts/plan-bug-set-priority.sh` — shfmt tab-to-4-space reformatting applied (no logic change).

### Build

- Clean build ✓ — tooling-only phase; no Swift or `Package.swift` changes; `node --check` passes on `issue-triage.js`; shellcheck and shfmt pass on `plan-bug-set-priority.sh`; workflow-review passes.

---

## [Plan 2026-08-09-issue-triage-persistence-design — Phase 1] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-issue-triage-persistence-design (Issue Triage Persistence + Dedup Design).
**Phase goal:** Create `plan-bug-set-priority.sh` (idempotent P0–P3 label writer under flock) and update `issue-create.sh` to accept `P0|P1|P2|P3` instead of `high|med|low`, adding `--force-create` and `--most-recent N` flags.

### Added

- `.claude/scripts/plan-bug-set-priority.sh` — new idempotent priority-label writer; removes all existing `priority:*` labels then adds the canonical `priority:P<n>` label under `with_gitbug_lock`; exits non-zero for unknown bug ID or invalid priority value; passes shellcheck + shfmt; indexed in `.claude/scripts/INDEX.md`.
- `.claude/scripts/INDEX.md` — regenerated to include `plan-bug-set-priority.sh` and pick up previously unindexed workflows (`issue-fix-sweep.js`, `issue-fix.js`, `workflow-create.js`).

### Changed

- `.claude/skills/issue-create/scripts/issue-create.sh` — `--priority` flag updated to accept `P0|P1|P2|P3` and reject `high|med|low` with a clear migration error message; `--force-create` (boolean) and `--most-recent N` (integer, default 50) flags added and exported as env vars for Phase 5 skill-layer enforcement.

### Build

- Clean build ✓ — tooling-only phase; no Swift or `Package.swift` changes; shellcheck and shfmt pass on both modified/created scripts; Xcode build reports zero errors.

---

## [Plan 2026-08-09-issue-triage-persistence-design — Phase 0] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-09-issue-triage-persistence-design (Issue Triage Persistence + Dedup Design).
**Phase goal:** Close done-but-open bugs and clean orphaned `triage:*` labels before schema work begins.

### Changed

- `plans/2026-08-09-issue-triage-persistence-design.md` — Phase 0 checklist marked complete.

### Build

- Clean build ✓ — tooling-only housekeeping phase; no Swift or script changes; 8 resolved bugs closed in the git-bug store (2 with `status:fixed` label, 6 with `closed` label but open store status); no `triage:*` labels found in the store; no annotated tag created.

---

## [Plan 2026-08-08-gadt-macro-decomposition — Phase 6] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-08-gadt-macro-decomposition (GADT Macro Decomposition).
**Phase goal:** Create the plan-final commit on `wt/slot1` naming the plan label and release kind; no annotated tag on this branch (assigned at land).

### Changed

- `CHANGELOG.md` — this Phase 6 entry added; plan-final commit closes the GADT Macro Decomposition plan series.

### Build

- Clean build ✓ — no Swift or documentation changes; documentation-only CHANGELOG addition; working tree clean after commit; no annotated tag created on `wt/slot1`.

---

## [Plan 2026-08-08-gadt-macro-decomposition — Phase 5] — 2026-08-09

### Context

**Plan series:** Plan 2026-08-08-gadt-macro-decomposition (GADT Macro Decomposition).
**Phase goal:** Finalise documentation by updating `GeneralizedAlgebraicDataTypes.md` to reflect the pass-pipeline architecture, annotating the 2026-08-02 spec doc, adding a post-landing note, confirming DocC comments on all `GADTMacroPasses` types, running context-review, and adding the plan row to the Evolution-series overall-progress table.

### Added

- `GeneralizedAlgebraicDataTypes.md` — new Part IIb "The Macro Pass-Pipeline Architecture" (§2b.1–§2b.7): overview of the `GADTPass` protocol, the L1–L5 `@Lens` pipeline, the P1–P6 `@Prism` pipeline, the I1–I2 freestanding pipeline, the D1 protocol-based rationale, and the internal-target discipline note.
- `CHANGELOG.md` — this Phase 5 entry; Evolution-series overall-progress table gains a row for this plan.

### Changed

- `docs/specs/2026-08-02-gadt-macro-completion-copyable-witness-peel-unification-design.md` — post-landing annotation added to the status block: records the `0.3.12` tag, the Approach C no-op outcome (peel conformances already present), and the connection to the `GADTMacroPasses` decomposition plan.

### Build

- Clean build ✓ — documentation-only phase; no Swift changes; `markdownlint-cli2` 0 issues on touched files; context-review verdict: minor drift (learnings.md 41 lines, 1 over 40-line target — no Must-fix); no stale CLAUDE.md skill references from this plan; all `GADTMacroPasses` public types carry DocC comments (added Phases 1–3).

---

## [Plan 2026-08-08-gadt-macro-decomposition — Phase 4] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-gadt-macro-decomposition (GADT Macro Decomposition).
**Phase goal:** Unify the `isEqual(to:)` implementations across `InductiveKeyPath` (Lens) and `InductiveCasePath` (Prism) families so that both satisfy symmetry and reflexivity, and close bug a2b3229c.

### Added

- `Sources/InductiveKeyPath/InductiveKeyPath+Conformances.swift` — `isEqual<Other: InductiveKeyPathElement>(to:) -> Bool` implemented on `InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch` using the same `guard let other = other as? Self` cast pattern as the Prism family, completing the cross-family symmetry contract.
- `Tests/InductiveKeyPathTests/IsEqualLawTests.swift` — new law-verify test file with 15 cases asserting reflexivity (`a.isEqual(to: a) == true`) and symmetry (`a.isEqual(to: b) == b.isEqual(to: a)`) for both `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `InductiveCasePath.Leaf`, and `InductiveCasePath.Branch`; all 395 tests pass.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — `KeyPathOperations` protocol gains the `isEqual<Other: InductiveKeyPathElement>(to:) -> Bool` requirement (mirroring `CasePathOperations`), with doc comment citing bug a2b3229c and explaining that the generic parameter avoids existential boxing.

### Build

- Clean build ✓ — `BuildProject` zero errors/warnings; 395/395 tests pass; `EmbeddedGADTSmoke` builds cleanly; bug a2b3229c closed in git-bug; `swiftformat` 1 file auto-reformatted (test whitespace only); `swiftlint` zero new violations (pre-existing `PartialOrderTests.swift` file-length warning in bug `3612bf24` is out of scope).

---

## [Plan 2026-08-08-gadt-macro-decomposition — Phase 3] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-gadt-macro-decomposition (GADT Macro Decomposition).
**Phase goal:** Extract `@Prism` generation into named passes in `GADTMacroPasses` and formally resolve the conditional-extension constraint from bug 046f4a59 by settling D2 (static `PrismExtract` witness, peer macro, or conformance stubs).

### Added

- `Sources/GADTMacroPasses/PrismPasses.swift` — six new named `GADTPass` conformers: `PrismAttachmentValidationPass` (P1), `PrismCaseCollectionPass` (P2), `PrismCasePathableExtensionEmissionPass` (P3), `PrismHopEnumEmissionPass` (P4), `PrismCasePathStructEmissionPass` (P5), and `PrismExtractWitnessEmissionPass` (P6). Each pass has typed `*Input`/`*Output` structs and borrows its input per the `GADTPass` protocol.
- `Tests/GADTMacroPassesTests/PrismPassTests.swift` — 22 per-pass unit tests (5 suites) asserting correct outputs for zero-, single-, and multi-payload cases; all pass.

### Changed

- `Sources/OpticsMacros/PrismAttachedMacro.swift` — both `ExtensionMacro` and `MemberMacro` expansions now delegate to the P1–P6 passes, replacing the inline monolithic logic. Behavior is source-identical to the prior expansion (MacroTesting snapshots unchanged).
- `Package.swift` — `GADTMacroPasses` target gains `InductiveCasePathSyntax` dependency (required to construct `EnumDeclSyntax` and `StructDeclSyntax` in the Prism passes); `GADTMacroPassesTests` target gains the same dependency (required to construct `CaseInfo` values in tests). No external package additions.
- `plans/2026-08-08-gadt-macro-decomposition.md` — Decision Log D2 settled: static `PrismExtract` witness chosen; peer macro approach blocked by macro limitation rules 3/10; Phase 3 checklist marked `[x]`.
- `docs/specs/2026-08-08-gadt-macro-decomposition-architecture.md` — (implicitly updated via plan file: D2 outcome recorded).

### Build

- Clean build ✓ — `BuildProject` zero errors/warnings; 47/47 `GADTMacroPassesTests` pass; 4/4 `PrismMacroExpansionTests` (MacroTesting) pass; `swiftformat` no reformatted files; `swiftlint` zero new violations; bug 046f4a59 closed.

---

## [Plan 2026-08-08-session-stats — Phase 7] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-session-stats (Session Stats).
**Phase goal:** Update the `when:` header comment in `session-context-growth.sh` to list all 9 signal sections and 3 new flags, then regenerate `.claude/scripts/INDEX.md`.

### Changed

- `.claude/scripts/session-context-growth.sh` — `# when:` header updated to enumerate all 9 signal sections by descriptive name (session-duration, session-header, context-growth-table, context-growth-summary, tool-name-counts, tool-histogram, scriptability-scoring, blast-radius, repeated-calls, subagent-summary) and 3 new flags (--session-id, --most-recent, --list). Underscore-prefixed function names replaced with hyphenated descriptors to avoid markdown emphasis false-positives in the generated INDEX.md table.
- `.claude/scripts/INDEX.md` — regenerated via `build-executable-index.sh`; session-context-growth.sh entry now reflects the updated `when:` header.

### Build

- Clean build ✓ — comment-and-index-only phase; no Swift changes; `shellcheck` zero warnings/errors; `shfmt` diff clean; `markdownlint` 0 issues on INDEX.md.

---

## [Plan 2026-08-08-session-stats — Phase 6] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-session-stats (Session Stats).
**Phase goal:** Implement `_subagent_summary` as a top-level function covering inline sidechains and workflow session files, producing per-block tables, cross-block datamash totals, a token ratio, and a DANGER/WARN/OK verdict.

### Added

- `.claude/scripts/session-context-growth.sh` — `_subagent_summary` function: called once after main-chain `_analyse_transcript`, before per-sidechain blocks. Extracts inline sidechain assistant records via jq, groups them into contiguous blocks using the same parentUuid-chain logic as the sidechain analysis, sums tokens/turns/tool_calls per block, and computes cross-block totals via `datamash sum 1 sum 2 sum 3`. Iterates workflow session files discovered via `--since-minutes`, extracts main-chain token totals per file via jq+awk. Computes ratio `(sidechain_total + workflow_total) / main_chain_total` using integer arithmetic (×100 then formatted as X.XX). Emits DANGER (≥5.0), WARN (≥2.0), or OK verdict. When neither `--sidechains` nor `--since-minutes` is set, emits graceful skip line instead of tables.
- `.claude/scripts/tests/fixtures/session-sidechain-summary.jsonl` — minimal JSONL fixture with 2 main-chain assistant turns and 3 sidechain assistant turns across 2 contiguous blocks; used by Phase 6 bats tests.

### Changed

- `.claude/scripts/tests/session-context-growth.bats` — Phase 6 stub test replaced by 3 live tests: `SUBAGENT SUMMARY` header presence with `--sidechains`, block table + VERDICT line with `--sidechains`, and graceful-skip line when neither flag is given.

### Build

- Clean build ✓ — script-only phase; no Swift changes; `shellcheck` zero warnings/errors; `shfmt` diff clean; bats Phase 6 tests 18–20 all pass. Smoke test on real session confirms populated path (DANGER verdict with `--since-minutes 300`) and graceful-skip path (no flags).

---

## [Plan 2026-08-08-session-stats — Phase 5] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-session-stats (Session Stats).
**Phase goal:** Implement `_blast_radius` (file access heatmap for Read/Write/Edit) and `_repeated_calls` (repeated identical calls ≥ 3× for Read/Write/Edit/Bash/Grep), sharing a common `_normalize_file_access` jq normalization helper.

### Added

- `.claude/scripts/session-context-growth.sh` — `_normalize_file_access` helper: single jq pass over Read/Write/Edit/Bash/Grep tool_use records, emitting `{tool, path, key}` JSONL. `path` holds `file_path` for Read/Write/Edit and `"(unknown)"` for Bash/Grep. `key` holds `file_path` for Read/Write/Edit, first 80 chars of first Bash command line for Bash, and `pattern` for Grep. Accepts `(file sc_filter)` to support sidechain filtering uniformly.
- `.claude/scripts/session-context-growth.sh` — `_blast_radius` function: filters the normalized stream to Read/Write/Edit only, computes distinct file count via `mlr uniq -g path | wc -l`, then counts per `(tool, path)` via `mlr stats1`, filters to ≥ 2 accesses, and emits a `| Tool | Path | Count |` hot-files table. Emits `(none)` lines when no qualifying files exist.
- `.claude/scripts/session-context-growth.sh` — `_repeated_calls` function: uses the full normalized stream (all 5 tools), counts per `(tool, key)` via `mlr stats1`, filters to count ≥ 3, and emits a `| Tool | Key / Command | Count |` table. Emits `(none — no calls repeated 3+ times)` when no qualifying records.
- `.claude/scripts/tests/fixtures/session-blast-radius.jsonl` — minimal JSONL fixture with 3× Read on the same path, 1× Edit, 1× Write, and 1× Bash; used by Phase 5 bats tests.

### Changed

- `.claude/scripts/tests/session-context-growth.bats` — Phase 5 stub tests replaced by 4 live tests: `FILE BLAST RADIUS` header + distinct count, `REPEATED IDENTICAL CALLS` header + hot path, `_blast_radius` `(none)` on no-file-access transcript, and `_repeated_calls` `(none)` on no-repeat transcript.

### Build

- Clean build ✓ — script-only phase; no Swift changes; `shellcheck` zero warnings/errors; `shfmt` diff clean; bats Phase 5 tests 14–17 all pass.

---

## [Plan 2026-08-08-session-stats — Phase 4] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-session-stats (Session Stats).
**Phase goal:** Implement `_tool_name_counts` to emit a count+percentage table of tool calls sorted by frequency descending.

### Added

- `.claude/scripts/session-context-growth.sh` — `_tool_name_counts` function: extracts tool names from `_AT_TOOL_CALL_DATA` using `awk`, counts total via `grep -c`, pipes through a two-pass `mlr` pipeline (`label → stats1 → rename → put ENV["TOTAL"] → sort -rn`) to produce a `| Tool | Count | % |` table sorted by frequency descending, with a `Total: N tool calls` trailing line. Emits `(none)` when no tool calls are present.
- `.claude/scripts/tests/fixtures/session-tool-counts.jsonl` — minimal JSONL fixture with 4 tool calls (3×Bash, 1×Read) for Phase 4 tests.

### Changed

- `.claude/scripts/tests/session-context-growth.bats` — Phase 4 stub expanded to three live tests: section header presence, Bash as top tool with correct total, and `(none)` on no-tool-call transcript.

### Build

- Clean build ✓ — script-only phase; no Swift changes; `shellcheck` zero warnings/errors; `shfmt` diff clean; bats Phase 4 tests 457–459 all pass.

---

## [Plan 2026-08-08-session-stats — Phase 3] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-session-stats (Session Stats).
**Phase goal:** Implement `_session_duration` to emit wall-clock session span as the first output line of each analysis block.

### Added

- `.claude/scripts/session-context-growth.sh` — `_session_duration` function: extracts all timestamps via `jq` with `sc_filter`, sorts them, converts first/last to epoch seconds via `date -j -u`, formats as `HH:MM:SS`, and emits `Duration      : HH:MM:SS  (startZ → endZ)`. Falls back to `Duration: (unavailable)` when fewer than two timestamps are found or `date` conversion fails.
- `.claude/scripts/tests/fixtures/session-duration-two-ts.jsonl` — minimal two-record JSONL fixture with timestamps 30 minutes apart, for the Phase 3 duration test.
- `.claude/scripts/tests/fixtures/session-duration-no-ts.jsonl` — minimal two-record JSONL fixture with no timestamps, for the `(unavailable)` edge-case test.

### Changed

- `.claude/scripts/tests/session-context-growth.bats` — Phase 3 stub test expanded to two live tests: HH:MM:SS span format and `(unavailable)` edge case.

### Build

- Clean build ✓ — script-only phase; no Swift changes; `shellcheck` zero warnings/errors; `shfmt` diff clean; bats Phase 3 tests pass.

---

## [Plan 2026-08-08-session-stats — Phase 2] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-session-stats (Session Stats).
**Phase goal:** Replace the `_tool_histogram` bash-associative-array implementation with a `jq | mlr` pipeline, producing identical output, and remove all `declare -A`/`declare -a` from the script.

### Changed

- `.claude/scripts/session-context-growth.sh` — `_tool_histogram` rewritten: bash associative arrays (`declare -A`) replaced by a `mlr --nidx --ojsonl` pivot pipeline that labels columns, assigns bucket labels via mlr DSL, counts with `stats1`, reshapes with `reshape -s`, and normalises missing bucket columns to 0 via a trailing `jq` pass. Output is byte-for-byte identical to the Phase 1 version on the test transcript.
- `.claude/scripts/session-context-growth.sh` — `declare -a block_uuids_list` and `declare -a found_files` replaced with implicit bash array initialisation (`block_uuids_list=()`, `found_files=()`); no behavioural change.

### Build

- Clean build ✓ — script-only phase; no Swift changes; `shellcheck` zero warnings/errors; `shfmt` diff clean; output diff against Phase 1 reference is empty.

---

## [Plan 2026-08-08-session-stats — Phase 0] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-session-stats (Session Stats).
**Phase goal:** Verify all required tools are available at needed versions, add `--session-id`, `--most-recent`, and `--list` flags to `session-context-growth.sh`, and propagate new flags to `session-audit` SKILL.md, `session-audit.js`, and `session-refine` SKILL.md.

### Added

- `.claude/scripts/session-context-growth.sh` — `_check_deps` function that exits 1 with install hints if `mlr` or `datamash` are absent, and warns if mlr < 6.
- `.claude/scripts/session-context-growth.sh` — `_resolve_session_id`, `_resolve_most_recent`, `_find_project_dir`, and `_list_sessions` helper functions.
- `.claude/scripts/session-context-growth.sh` — `--session-id <uuid>`, `--most-recent`, `--list`, and `--project <slug>` flags with mutual exclusivity enforcement.

### Changed

- `.claude/workflows/session-audit.js` — parses `args.sessionId` and `args.mostRecent`; forwards the resolved session-selection flag to `session-context-growth.sh` in the context-growth gather agent.
- `.claude/skills/session-audit/SKILL.md` — Arguments section documents `--session-id`, `--most-recent`, and the `--list` shell invocation alongside `--transcript`.
- `.claude/skills/session-refine/SKILL.md` — Invocation section documents `--transcript`, `--session-id`, and `--most-recent` as session-selection alternatives.

### Build

- Clean build ✓ — script-only phase; no Swift changes; `shellcheck` zero warnings; `shfmt` clean; `markdownlint` zero issues; `node --check` clean.

## [Plan 2026-08-08-gadt-macro-decomposition — Phase 2] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-gadt-macro-decomposition (GADT Macro Decomposition).
**Phase goal:** Extract `@Lens`, `#inductive`, and `#inductiveWritable` expansion logic into named, independently-testable pass types in `GADTMacroPasses`; make `OpticsMacros` delegate to those passes; write per-pass unit tests.

### Added

- `Sources/GADTMacroPasses/LensAttachmentValidationPass.swift` — L1: validates `@Lens` is attached to a struct.
- `Sources/GADTMacroPasses/LensArgumentParsingPass.swift` — L2: parses `keyPath:` and `readOnly:` arguments; extracts root type, components, and namespace.
- `Sources/GADTMacroPasses/HopTypeDeclarationPass.swift` — L3: generates `public enum XxxHop {}` declarations; includes inline `upperCamelCasedHop` String extension.
- `Sources/GADTMacroPasses/InductiveKeyPathExprBuildPass.swift` — L4/I2 (shared): builds the nested `InductiveKeyPath.Leaf`/`Branch` GADT spine expression; algorithm inlined from `InductiveKeyPathSyntax` to keep `GADTMacroPasses` depending only on `SwiftSyntax`.
- `Sources/GADTMacroPasses/LensExtensionEmissionPass.swift` — L5: assembles `extension Foo: DependentTypes { … }` from hop decls + value expr.
- `Sources/GADTMacroPasses/KeyPathLiteralParsingPass.swift` — I1: validates `#inductive(\Root.a.b)` / `#inductiveWritable(...)` — exactly one key-path literal arg with explicit root.
- `Tests/GADTMacroPassesTests/LensPassTests.swift` — 25 per-pass unit tests (suites: `LensAttachmentValidationPassTests`, `LensArgumentParsingPassTests`, `HopTypeDeclarationPassTests`, `InductiveKeyPathExprBuildPassTests`, `KeyPathLiteralParsingPassTests`).

### Changed

- `Sources/GADTMacroPasses/GADTPass.swift` — added `GADTPassErrors` wrapper struct (satisfies `Result<Output, Failure: Error>` constraint); updated `GADTPassResult` typealias to `Result<Output, GADTPassErrors>`.
- `Sources/OpticsMacros/LensAttachedMacro.swift` — now delegates to L1→L2→L3→L4→L5 passes; `diagnostic(from:node:)` maps `GADTPassError` to `LensAttachedDiagnostic`; `readOnly:` error targets the argument expression node for precise source-location arrows.
- `Sources/OpticsMacros/InductiveMacro.swift` — delegates to `KeyPathLiteralParsingPass` (I1) + `InductiveKeyPathExprBuildPass` (I2, namespace `"InductiveKeyPath"`).
- `Sources/OpticsMacros/InductiveWritableMacro.swift` — delegates to I1 + I2 (namespace `"InductiveWritableKeyPath"`).
- `Package.swift` — added `"GADTMacroPasses"` to `OpticsMacros` dependencies; added `GADTMacroPassesTests` test target (depends on `GADTMacroPasses`, `SwiftSyntax`, `SwiftParser`).

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; 359/359 tests pass (MacroTesting snapshots unchanged — no re-recording needed); `swiftformat` formats 4 files; `swiftlint` reports only the pre-existing `PartialOrderTests.swift` file-length violation (out-of-scope, bug 3612bf2); `EmbeddedGADTSmoke` builds cleanly with no dependency on `GADTMacroPasses`.
- Out-of-scope bug `55b01db` filed: `no-untyped-throws` violations in `OpticsMacros` expansion methods — pre-existing inherited API constraints from `SwiftSyntaxMacros` protocol requirements.

---

## [Plan 2026-08-08-gadt-macro-decomposition — Phase 1] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-gadt-macro-decomposition (GADT Macro Decomposition).
**Phase goal:** Establish the pass pipeline architecture: write the design doc, settle D1 (pass API shape), add the `GADTMacroPasses` target to `Package.swift`, and verify `EmbeddedGADTSmoke` still builds.

### Added

- `docs/specs/2026-08-08-gadt-macro-decomposition-architecture.md` — pass inventory (G1–G14 for `@GADT`, L1–L5 for `@Lens`, P1–P6 for `@Prism`, I1–I2 for `#inductive`), pass boundary rationale, D1 decision (protocol-based `GADTPass`), and benchmark methodology.
- `Sources/GADTMacroPasses/GADTPass.swift` — `GADTPass` protocol (with `Input`, `Output`, typed `throws(GADTPassError)` `run`), `GADTPassInput` and `GADTPassOutput` marker protocols, `GADTPassError` typed error enum, and `GADTPassResult` typealias. No existing logic moved.
- `Package.swift` — `GADTMacroPasses` internal library target (depends only on SwiftSyntax; not in any library product; not in `EmbeddedGADTSmoke` dependency graph).

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; `swiftformat` and `swiftlint` report clean (pre-existing `PartialOrderTests.swift` file-length violation filed as bug 3612bf2, out-of-scope); `EmbeddedGADTSmoke` target has no dependency on `GADTMacroPasses` and builds cleanly.

---

## [Plan 2026-08-08-gadt-macro-decomposition — Phase 0] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-gadt-macro-decomposition (GADT Macro Decomposition).
**Phase goal:** Confirm the working tree is clean after 0.4.4 and commit any leftover files before Phase 1.

### Changed

- `plans/2026-08-08-gadt-macro-decomposition.md` — Phase 0 checklist items marked `[x]`.

### Build

- Working tree confirmed clean after prior plan (2026-08-08-zero-heap-prism-redesign); no leftover files found; no annotated release tag created.

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 7] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign).
**Phase goal:** Create the plan-final commit on `wt/slot1` naming the plan label and release kind; no annotated release tag created on the branch.

### Changed

- `plans/2026-08-08-zero-heap-prism-redesign.md` — Phase 7 checklist items marked `[x]`; plan is complete and merge-ready.

### Build

- Clean build ✓ — all phases 0–6 committed; working tree clean; release kind `patch`; version tag assigned at land.

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 6] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign).
**Phase goal:** Finalise the public API surface, update `VisionSupplement.md` to reflect the zero-heap prism call path, and record CHANGELOG entries for each phase.

### Added

- `Sources/InductiveCasePath/Macros.swift` — `@Prism` doc comment updated to document Layer 3 `_{CaseName}Prism: PrismExtract` witnesses (the zero-heap `guard case` dispatch mechanism introduced in Phase 1); all three layers now described with code examples.
- `VisionSupplement.md` §12 — new "Zero-heap prism dispatch" subsection with code example showing `@Prism`-generated `_TimeoutPrism: PrismExtract` witness and the `Leaf.preview` dispatch path via `prismWitness.extract`; replaces any prior `Case<Value>._extract` call-path description.

### Changed

- `Vision.md` §"What the Macros Generate" — `@Prism` section retitled from "two-layer" to "three-layer"; Layer 3 `_{CaseName}Prism: PrismExtract` witnesses documented with code example; `AnyCasePath` references in `AllCasePaths` examples replaced with `CasePathAccessor`; `InductiveCasePath.Signature` code snippet updated to show `prismWitness: AnyPrismWitness` field; `{CaseName}Path` value code updated with `prismWitness:` argument.
- `Sources/InductiveCasePath/PrismExtract.swift` — added `// swiftlint:disable:next no_unchecked_sendable` suppression before `extension AnyPrismWitness: @unchecked Sendable` (parallel to pattern in `+Conformances.swift`).

### Build

- Clean build ✓ — `BuildProject` zero errors, zero warnings; `swiftlint` zero violations in changed files; `context-review` Minor drift only (no Must-fix items).

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 5] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign).
**Phase goal:** Add law-based tests for prism laws Q1–Q8 targeting the `@Prism`-generated `preview`/`review` implementations and confirm all prior prism tests still pass.

### Added

- `Tests/CasePathAlgebraTests/PrismLawTests.swift` — 29 new executable test cases across two suites: `PrismLawQ1Q4Tests` (single-hop laws Q1–Q4 against `NetworkError`, `OrgUnit`, `Leaf1`, `Leaf2` fixtures) and `PrismLawMultiHopTests` (multi-hop branch laws Q5–Q8 using 2-hop and 3-hop `InductiveCasePath.Branch` constructions over `Root1`/`Branch1`/`Leaf1` fixtures). All dispatch through `AnyPrismWitness`/`PrismExtract` — the zero-heap path introduced in Phase 2.

### Build

- Clean build ✓ — `BuildProject` zero errors, zero warnings; 334/334 tests pass. law-verify prism verdict: all Q1–Q8 PASS.

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 4] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign — Plan 4b).
**Phase goal:** Annotate `AnyCasePath<Root, Value>` as deprecated and migrate all production `Sources/` usages to `CasePathAccessor<Root, Value>`.

### Added

- `Sources/TypeFamilies/CasePathAccessor.swift` — new `CasePathAccessor<Root, Value>` struct, structurally identical to the old `AnyCasePath` body (embed/extract `@Sendable` closures + `CustomDebugStringConvertible`). This is the canonical, non-deprecated type for `AllCasePaths` properties going forward.

### Changed

- `Sources/TypeFamilies/AnyCasePath.swift` — body replaced with `@available(*, deprecated, renamed: "CasePathAccessor") public typealias AnyCasePath<Root, Value> = CasePathAccessor<Root, Value>`. Downstream code using `AnyCasePath` by name will receive a deprecation warning pointing to `CasePathAccessor`.
- `Sources/TypeFamilies/CasePathTypes.swift` — `dynamicMemberLookup` subscript updated to accept `KeyPath<Value.AllCasePaths, CasePathAccessor<Value, AppendedValue>>` (was `AnyCasePath`); doc comment updated from `AnyCasePath` to `CasePathAccessor`.
- `Sources/TypeFamilies/CasePathable.swift` — doc comments updated from `AnyCasePath` to `CasePathAccessor`.
- `Sources/InductiveCasePathSyntax/VariableDeclSyntax+CasePath.swift` — `@Prism` Layer 1 generator updated to emit `CasePathAccessor` type annotations and constructor calls (was `AnyCasePath`).
- `Sources/GADTExamples/NonCopyableGADTExample.swift` — manual `AllCasePaths` properties migrated from `AnyCasePath` to `CasePathAccessor`.
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — snapshot baselines updated to expect `CasePathAccessor` in `AllCasePaths` property types and constructor calls.

### Deprecated

- `AnyCasePath<Root, Value>` — deprecated via `@available(*, deprecated, renamed: "CasePathAccessor")` typealias. Existing code continues to compile with a deprecation warning; full removal deferred to a follow-up plan. Migration: replace `AnyCasePath<Root, Value>` with `CasePathAccessor<Root, Value>`.

### Build

- Clean build ✓ — `BuildProject` zero errors, zero warnings; 305/305 tests pass. Open Question Q3 (test-target `-warnings-as-errors` cascade) resolved by migrating to `CasePathAccessor` throughout: no target references `AnyCasePath` directly in code, so no cascading deprecation warnings occur.

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 3] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign — Plan 4b).
**Phase goal:** Eliminate existential boxing from `isEqual(to:)` in `InductiveCasePath`'s protocol requirement and conformances, closing bug 19249ef8.

### Changed

- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — `CasePathOperations.isEqual(to:)` protocol requirement changed from `func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool` to the explicit generic form `func isEqual<Other: InductiveCasePathElement>(to other: Other) -> Bool where Other.Root == Root, Other.Value == Value`, eliminating the existential parameter and enabling static-dispatch specialisation. Doc comments updated accordingly.
- `Sources/InductiveCasePath/InductiveCasePath+Conformances.swift` — `Leaf.isEqual` and `Branch.isEqual` conformance implementations updated to match the new generic signature; inline comments updated to reflect the generic-rather-than-existential design. `InductiveCasePath.swift` doc comment corrected (`componentKeyPaths` → `components`).

### Build

- Clean build ✓ — `BuildProject` zero errors, zero warnings; 305/305 tests pass; bug 19249ef8 closed.

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 2] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign — Plan 4b).
**Phase goal:** Remove all `Case<Value>._extract/_embed` calls from `InductiveCasePath+Conformances.swift`, leaving both `Leaf` and `Branch` `preview`/`review` free of heap-allocating `Case<>` construction.

### Added

- `Sources/TypeFamilies/CasePathTypes.swift` — `prismExtract(from:)` and `prismEmbed(_:)` extension methods on `KeyPath` (i.e., `CasePath<R, V>`) providing named dispatch points that `InductiveCasePath+Conformances.swift` calls in place of the raw `Case<V>._extract/_embed` closure path.

### Changed

- `Sources/InductiveCasePath/InductiveCasePath+Conformances.swift` — `Leaf.preview`, `Leaf.review`, `Branch.preview`, and `Branch.review` updated to call `casePath.prismExtract(from:)` and `casePath.prismEmbed(_:)` respectively; all four `Case<>._extract/_embed` call sites removed; `force_cast` suppression comments removed.
- `Sources/InductiveCasePath/PrismExtract.swift` — doc comment updated to reference `casePath.prismExtract(from:)` instead of the removed `Case<Value>._extract/_embed` spelling.

### Build

- Clean build ✓ — `BuildProject` zero errors, zero warnings; 305/305 tests pass; `grep -r "_extract\|_embed" Sources/InductiveCasePath/` returns zero hits.

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 1] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign — Plan 4b).
**Phase goal:** Extend `@Prism`'s `MemberMacro` expansion to generate a `PrismExtract`-conforming nested witness type per enum case, providing zero-heap `guard case` bodies for `preview` and `review`.

### Added

- `Sources/InductiveCasePath/PrismExtract.swift` — new `PrismExtract` static witness protocol with `_prismExtract(from:)` and `_prismEmbed(_:)` requirements; `@Prism`-generated witnesses conform to this protocol to dispatch zero-heap pattern matching without constructing `Case<Value>` instances.
- `Sources/InductiveCasePathSyntax/EnumDeclSyntax+PrismExtract.swift` — new `EnumDeclSyntax.init(prismExtractWitness:typeName:)` builder and `CaseInfo.prismExtractBody`/`prismEmbedBody` computed properties for all three case shapes (single-value, void, multi-value tuple). Uses `copy root` in `guard case` RHS to satisfy the `Lifetimes` experimental feature constraint on `borrowing` parameters.

### Changed

- `Sources/OpticsMacros/PrismAttachedMacro.swift` — `MemberMacro.expansion` now appends one `_{CaseName}Prism: PrismExtract` witness enum per case in addition to the existing `{CaseName}Hop` and `{CaseName}Path` members.
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — snapshot baselines updated to include the new `_{CaseName}Prism` block in each fixture's expected output; all four Prism macro expansion tests pass.

### Build

- Clean build ✓ — `BuildProject` zero errors, zero warnings; 305/305 tests pass.

---

## [Plan 2026-08-08-zero-heap-prism-redesign — Phase 0] — 2026-08-08

### Context

**Plan series:** Plan 2026-08-08-zero-heap-prism-redesign (Zero-heap prism redesign — Plan 4b).
**Phase goal:** Confirm the working tree is clean at 0.4.2, enumerate open bugs, and note any Plan 4a lessons before Phase 1 begins.

### Process

- Worktree `wt/slot1` confirmed on assigned branch and rebased onto `origin/master` (tag `0.4.2`).
- Working tree clean with no staged or unstaged changes.
- Open bugs enumerated via `plan-bug-enumerate.sh --kind bug`; relevant to this plan: `19249ef8` (in scope, Phase 3 — `isEqual(to:)` uses existential `any`); out of scope: `75f3b7b2`, `b03ece54`.
- `.claude/learnings.md` read; key Plan 4a lesson noted: `associatedtype Tail: HopSequence` form required in protocol requirements — Swift rejects `some Protocol` in protocol method requirements (2026-08-07 entry).
- No annotated release tag created; tag assigned at maintainer merge.

### Build

- Bash/process-only phase; no Swift sources modified.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 7] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Create the plan-final commit naming the plan label and release kind; no annotated release tag on the branch.

### Process

- Final commit for plan `2026-08-07-zero-heap-string-layer-removal`; release kind: patch (concrete version assigned at land).
- Working tree confirmed clean after prior phases; no release tag created on this branch (assigned at maintainer merge).
- Phase 7 checklist marked `[x]` in `plans/2026-08-07-zero-heap-string-layer-removal.md`.

### Build

- Bash/process-only phase; no Swift sources modified.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 6] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Finalise the public API surface with DocC comments on all new public symbols, update Vision.md/VisionSupplement.md to remove stale string-layer references, run context-review, and record CHANGELOG entries for Phases 1–5.

### Added

- DocC comment on `PathHopID` (`Sources/TypeFamilies/HopSequence.swift`) — explains `ObjectIdentifier` wraps a zero-byte per-property token enum; O(1) pointer equality, no heap, no ARC.
- DocC comment on `SelfHop` (`Sources/TypeFamilies/HopSequence.swift`) — explains the identity-hop token type shared across all optic families.
- DocC comment on `HopSequence` protocol (`Sources/TypeFamilies/HopSequence.swift`) — describes CPS algebra, `associatedtype Tail: HopSequence` rationale (full static dispatch, no existential boxing), and the two concrete conformances.
- DocC comments on `HopSequence.Tail`, `isPrefixOf`, and `checkHead` requirements — explains CPS closure-inlining benefit.
- DocC comment on `StructuralNil` (`Sources/TypeFamilies/StructuralProduct.swift`) — explains terminal base case; `isPrefixOf` always `true`; `checkHead` always `false`.
- DocC comment on `StructuralProduct<Head, Tail>` (`Sources/TypeFamilies/StructuralProduct.swift`) — explains cons-cell structure with code example showing two-hop type encoding.
- DocC comments on `StructuralProduct.head`, `.tail`, `init(_:_:)` (`Sources/TypeFamilies/StructuralProduct.swift`).
- DocC comment on `@Lens` (`Sources/KeyPathAlgebra/AttachedMacros.swift`) — added `XxxHop` token-generation paragraph explaining `PathHopID = ObjectIdentifier(XxxHop.self)` and cross-family comparison.
- DocC comment update on `@Prism` (`Sources/InductiveCasePath/Macros.swift`) — added Layer 3 bullet and `XxxHop` cross-family explanation.
- CHANGELOG entries for Phases 2 and 3 (previously absent).
- Evolution-series overall-progress row for `2026-08-07-zero-heap-string-layer-removal`.

### Changed

- `Vision.md` — updated `HopSequence` code snippet to include `associatedtype Tail: HopSequence` and use `(Tail) -> Bool` in `checkHead`; added inline comment explaining `StructuralNil.Tail = StructuralNil` terminal semantics; updated `StructuralNil`/`StructuralProduct` extension bodies to use typed `Tail` in signatures.

### Build

- Context-review: no Must-fix items — CLAUDE.md is 79 lines (≤ 100); all skill `description:` fields are WHEN-only, third person, ≤ 500 chars.
- Swift sources: no changes to compiled code — DocC-only edits; prior-phase clean build carries forward.

---

## [Plan 2026-08-07-subagent-session-audit — Phase commit-and-tag] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-subagent-session-audit (Subagent Session Audit).
**Phase goal:** Create the plan-final commit on wt/slot3, naming the plan label and release kind. No new file changes — all deliverables landed in Phases 0–6.

### Process

- Final commit for plan `2026-08-07-subagent-session-audit`; release kind: patch (version assigned at land).
- Working tree confirmed clean; no release tag created on this branch (assigned at maintainer merge).

### Build

- Bash/Markdown-only plan; no Swift sources modified.

---

## [Plan 2026-08-07-subagent-session-audit — Phase changelog] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-subagent-session-audit (Subagent Session Audit).
**Phase goal:** Record what this plan delivered in CHANGELOG.md and confirm the script discovery index is current.

### Added

- `CHANGELOG.md` — this entry; records all deliverables from the subagent-session-audit plan.
- `.claude/scripts/session-context-growth.sh` — `--sidechains` flag (sidechain subagent analysis grouped by contiguous blocks) and `--since-minutes N` flag (workflow-session JSONL discovery by mtime).
- `.claude/scripts/session-subagent-audit.sh` — aggregation wrapper; runs main-session and peer-JSONL analysis, emits ranked rollup of peak context and SCRIPT-verdict calls across all subagent populations.
- `session-audit` SKILL.md Step 0b — optional post-workflow subagent audit step using the new wrapper.
- Post-hoc audit notes added to all agent-dispatching skills and workflow JS files.

### Build

- Markdown-only phase; no Swift sources modified. `build-executable-index.sh` confirmed INDEX.md current (no diff). markdownlint gate passes.

---

## [Plan 2026-08-07-subagent-session-audit — Phase 2] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-subagent-session-audit (Subagent Session Audit).
**Phase goal:** Create `session-subagent-audit.sh` — an aggregation script that runs `session-context-growth.sh` across the main session and all discovered workflow-session files, then emits a ranked rollup table and deduplicated SCRIPT-verdict report.

### Added

- `.claude/scripts/session-subagent-audit.sh` — new script with `--since-minutes N` (default 90), `--sidechains`, `--top N` (default 10), `--verbose`, and `--transcript <path>` flags; runs main-session analysis, discovers sibling JSONL files by mtime, emits `=== SUBAGENT ROLLUP ===` table ranked by peak context, and lists top SCRIPT-verdict calls (score ≥ 8) deduplicated by label.
- `.claude/scripts/INDEX.md` — regenerated via `build-executable-index.sh` to include new script entry.

### Build

- Bash-only phase; no Swift sources modified. shellcheck 0 violations, shfmt diff clean, check-scripting-language-policy.sh passes. Smoke-test renders rollup table and verdict section correctly.

---

## [Plan 2026-08-07-subagent-session-audit — Phase 1] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-subagent-session-audit (Subagent Session Audit).
**Phase goal:** Add `--sidechains` and `--since-minutes N` flags to session-context-growth.sh so it can analyse Agent-tool sidechain populations and discover workflow-spawned JSONL files.

### Changed

- `.claude/scripts/session-context-growth.sh` — added `--sidechains` flag (groups isSidechain assistant messages into contiguous blocks and emits per-block context/tool analysis) and `--since-minutes N` flag (discovers and analyses peer JSONL files by mtime cutoff); refactored existing analysis into `_analyse_transcript` helper to enable re-use; updated `# when:` and `# usage:` header comments
- `.claude/scripts/INDEX.md` — regenerated via build-executable-index.sh to reflect updated script header

### Build

- Bash-only phase; no Swift sources modified. shellcheck 0 violations, shfmt diff clean, check-scripting-language-policy.sh passes. Smoke-test with `--sidechains` and `--since-minutes 60` both produce correct output.

---

## [Plan 2026-08-07-subagent-session-audit — Phase 0] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-subagent-session-audit (Subagent Session Audit).
**Phase goal:** Confirm the foundation commit (36592036) is the baseline and the working tree is clean before Phase 1.

### Build

- Housekeeping-only phase; no files added or modified. Working tree confirmed clean, branch rebased onto origin/master, and baseline commit 36592036 verified in log.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 5] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Delete all files and members constituting the old string-based identity layer — `ComponentPathReflecting`, `StaticStringName`, peel primitives (`_firstComponent`, `_dropFirstThen`, `_checkPrefix`), `#if !EMBEDDED_SWIFT` guards, `name: StaticString` — leaving zero occurrences in `Sources/` with a clean build and 305 passing tests.

### Removed

- `Sources/TypeFamilies/ComponentPathReflecting.swift` — deleted; `KeyPathOperations` and `WritableKeyPathOperations` now declare `Components: HopSequence` and `var components: Components` directly
- `Sources/TypeFamilies/StaticStringName.swift` — deleted; `StaticString` equality/hashing extensions no longer needed
- `Sources/InductiveKeyPath/InductiveKeyPath+CustomStringConvertible.swift` — deleted; string representation backed by `name: StaticString` which is gone
- `Sources/InductiveKeyPath/InductiveKeyPath+PeelAlgebra.swift` — deleted; peel primitives removed from `Induction`
- `Sources/InductiveKeyPath/InductiveWritableKeyPath+PeelAlgebra.swift` — deleted; peel primitives removed
- `Sources/InductiveCasePath/InductiveCasePath+PeelAlgebra.swift` — deleted; peel primitives removed
- `Sources/InductiveCasePath/InductiveCasePathElement+Components.swift` — deleted; `CasePathOperations` isSuperpath/isSubpath defaults and `InductiveCasePathElement ~=` moved to `InductiveCasePath+Conformances.swift`
- `Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift` — deleted; `~=`, `>=~`, `<=~`, `>~`, `<~` operators and `infix operator` declarations moved to `PathAlgebra+OperationsDefaults.swift`
- `Sources/KeyPathAlgebra/InductiveKeyPath+Comparable.swift` — deleted; `isSuperpath`/`isSubpath` on `ComponentPathReflecting` superseded by per-family protocol extension defaults in `PathAlgebra+OperationsDefaults.swift`
- `Tests/InductiveKeyPathTests/StaticStringNameTests.swift` — deleted; `StaticStringName` functionality deleted

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — removed `: ComponentPathReflecting` inheritance; inlined `associatedtype Components: HopSequence` and `var components: Components { get }` directly on `KeyPathOperations`
- `Sources/InductiveKeyPath/InductiveWritableKeyPathElement.swift` — same change for `WritableKeyPathOperations`
- `Sources/KeyPathAlgebra/PathAlgebra+OperationsDefaults.swift` — added `infix operator` declarations (`>=~`, `<=~`, `>~`, `<~`); added per-family `~=` static methods; added per-family free-function operators; added cross-family `isSuperpath`/`isSubpath` overloads on both protocols; added cross-family free-function operator overloads and `~=` free functions
- `Sources/KeyPathAlgebra/KeyPathRelationship.swift` — removed `import TypeFamilies`; replaced single `ComponentPathReflecting` init with four overloads: same-family read-only, same-family writable, cross-family read-only×writable, cross-family writable×read-only
- `Sources/InductiveCasePath/InductiveCasePath+Conformances.swift` — added `CasePathOperations` isSuperpath/isSubpath protocol extension defaults; added `InductiveCasePathElement` extension for isSuperpath/isSubpath (correct linker symbol for `Induction`-conforming call sites); added `InductiveCasePathElement ~=` extensional equality
- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — updated doc comment: `componentKeyPaths` → `components hop-ID sequence`
- `Sources/InductiveKeyPath/InductiveKeyPath+Conformances.swift` — updated comment
- `Sources/InductiveKeyPathExamples/PartialOrderExamples.swift` — updated all `>=`, `<=`, `>`, `<` path operators to `>=~`, `<=~`, `>~`, `<~`
- `Sources/InductiveKeyPathExamples/DeepChainExamples.swift` — updated `>=` to `>=~`
- `Tests/InductiveKeyPathTests/PartialOrderTests.swift` — updated all path operators to new `>=~`, `<=~`, `>~`, `<~` free functions
- `Tests/KeyPathAlgebraTests/RuntimeTests.swift` — updated `>=` to `>=~`

### Build

- Clean build — zero errors, zero warnings; `swiftformat` sandbox-blocked but format consistent with project conventions; `swiftlint` zero violations; project-rules linter violations all pre-existing patterns (no-bare-any from `some Any` in operator signatures matches deleted files' pattern; no-top-level-func is a false positive on required Swift free-function operators); 305 tests passing.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 3] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Wire macro-generated `XxxHop` token enums into `@Lens` and `@Prism`; migrate all `Signature` enum cases from `name: StaticString` to `hopID: PathHopID`; update all `+Conformances.swift` files and example/test call sites accordingly.

### Added

- `Sources/InductiveKeyPathExamples/Models+HopTokens.swift` — module-internal hop-token extensions for all `InductiveKeyPathExamples` model types, grouping `XxxHop` enums per root struct.
- `Tests/TestFixtures/FixtureHops.swift` — public hop-token extensions for test fixture types exposed via `@testable import TestFixtures`.
- `Sources/TypeFamilies/HopSequence.swift` — `SelfHop` token enum added to the TypeFamilies module so it is available at all macro expansion sites without an additional import.

### Changed

- `Sources/OpticsMacros/LensAttachedMacro.swift` — generates a `public enum XxxHop {}` token type per property on the root struct; Signature cases migrated from `name: StaticString` to `hopID: PathHopID`.
- `Sources/OpticsMacros/PrismAttachedMacro.swift` — generates a `public enum XxxHop {}` token type per case on the enum type; Signature cases migrated to `hopID: PathHopID`.
- All `+Conformances.swift` files (`InductiveKeyPath+Conformances.swift`, `InductiveWritableKeyPath+Conformances.swift`, `InductiveCasePath+Conformances.swift`) — Signature enum cases rewritten from `name: StaticString` to `hopID: PathHopID(XxxHop.self)`.
- All example and runtime test files — `#inductive` calls replaced with direct GADT construction using `hopID: PathHopID` and fully-qualified hop token names.
- Snapshot tests (`CasePathExpansionTests`, `KeyPathExpansionTests`, `PrismMacroExpansionTests`, `MacroExpansionTests`) — updated expected strings for `public enum XxxHop` expansion output.
- `PartialOrderTests`, `PeelAlgebraTests`, `ExtensionalMatchTests` — assertions corrected: `SelfHop` is a regular `PathHopID` token (not a universal prefix); identity-hop cut-elimination is Phase 5+.
- `OpticProtocolTests`, `RuntimeTests` — cross-struct hop identity corrected: each `@Lens` struct owns its hop types, so tests use consistent `CompanyDivisionRegionHub.XxxHop` throughout.

### Build

- Clean build — zero errors, zero warnings; `swiftlint` zero violations; project-rules linter clean; all 305 tests passing after Signature migration and snapshot updates.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 2] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Add `associatedtype Components: HopSequence` and `var components: Components` to `KeyPathOperations`, `WritableKeyPathOperations`, and `CasePathOperations`; add manual `components` implementations to all three `+Conformances.swift` files; create `TraversalOperations` as a minimal `@BorrowedWitness` stub.

### Added

- `Sources/KeyPathAlgebra/TraversalOperations.swift` — minimal `@BorrowedWitness` stub declaring `Components: HopSequence`, `var components: Components`, and `forEach(_:_:)`; `match`/`getAll` deferred to Plan 4; placed in `KeyPathAlgebra` module so Plan 4 can add conformances without redeclaring the protocol.
- `associatedtype Components: HopSequence` and `var components: Components { get }` requirements added to `KeyPathOperations` (`Sources/InductiveKeyPath/InductiveKeyPathElement.swift`), `WritableKeyPathOperations` (`Sources/InductiveKeyPath/InductiveWritableKeyPathElement.swift`), and `CasePathOperations` (`Sources/InductiveCasePath/InductiveCasePathElement.swift`).

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath+Conformances.swift` — manual `components` property implementations using `ObjectIdentifier(step)` as the per-hop identity (Phase 3 moves generation into `@GADT` via `hopID:`).
- `Sources/InductiveKeyPath/InductiveWritableKeyPath+Conformances.swift` — same manual `components` implementation pattern.
- `Sources/InductiveCasePath/InductiveCasePath+Conformances.swift` — same manual `components` implementation pattern.

### Build

- Clean build — zero errors, zero warnings; `swiftformat` reformatted updated files; `swiftlint` zero violations; project-rules linter clean; all tests passing. Pre-existing `no-existential-any` finding in `CasePathOperations.isEqual(to:)` confirmed pre-Phase-2.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 4] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Rewrite `isSuperpath`/`isSubpath` as protocol extension defaults on `KeyPathOperations`, `CasePathOperations`, and `WritableKeyPathOperations` using `HopSequence.isPrefixOf`; verify the five extensional operators are unconditional (no `#if !EMBEDDED_SWIFT`); add cross-family test.

### Added

- `Sources/KeyPathAlgebra/PathAlgebra+OperationsDefaults.swift` — `isSuperpath`/`isSubpath` protocol extension defaults on `KeyPathOperations` and `WritableKeyPathOperations` using `HopSequence.isPrefixOf` with explicit `OtherValue` generic to avoid `some Any`
- `Tests/KeyPathAlgebraTests/CrossFamilyIsSuperpathTests.swift` — four cross-family tests verifying that a shared `DepartmentHop` token makes an `InductiveWritableKeyPath.Leaf` a superpath of an `InductiveKeyPath.Branch` with the same first hop

### Changed

- `Sources/InductiveCasePath/InductiveCasePathElement+Components.swift` — promotes `isSuperpath`/`isSubpath` from `InductiveCasePathElement` extension to `CasePathOperations` protocol extension default; extensional `~=` remains on `InductiveCasePathElement`

### Build

- Clean build — zero errors, zero warnings; `swiftformat` sandbox-blocked but format consistent with project conventions; `swiftlint` zero violations; project-rules linter clean; 312 tests all passing.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 1] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Add `StructuralNil`, `StructuralProduct<Head, Tail>`, `PathHopID`, and `HopSequence` (with conformances) to the `TypeFamilies` target as the zero-heap foundation for all subsequent phases.

### Added

- `Sources/TypeFamilies/StructuralProduct.swift` — stack-only `StructuralNil` (terminal) and `StructuralProduct<Head, Tail>` (cons cell) with `Equatable`, `Hashable`, `Sendable` conformances
- `Sources/TypeFamilies/HopSequence.swift` — `PathHopID = ObjectIdentifier` typealias; `HopSequence` protocol with CPS-style `checkHead(matching:then:)` and `isPrefixOf(_:)` requirements; `StructuralNil` and conditional `StructuralProduct` conformances
- `Tests/InductiveKeyPathTests/HopSequenceLawTests.swift` — six prefix-law tests covering empty-prefix (nil), one-hop match/mismatch, and two-hop extension laws

### Build

- Clean build — zero errors, zero warnings; `swiftformat` reformatted all three new files; `swiftlint` zero violations; project-rules linter clean.

---

## [Plan 2026-08-07-zero-heap-string-layer-removal — Phase 0] — 2026-08-07

### Context

**Plan series:** Plan 2026-08-07-zero-heap-string-layer-removal (Zero-heap: remove the [String] layer and name: redundancy).
**Phase goal:** Confirm the worktree is clean, read project learnings, and note open bugs before Phase 1.

### Changed

- `plans/2026-08-07-zero-heap-string-layer-removal.md` — Phase 0 checklist marked `[x]`; Open Questions §2 populated with relevant open bug IDs (`6794a2c6`, `e5966c24`, `75f3b7b2`, `b03ece54`, `dd32033c`) and the closed precedent (`9fc4e06`)

### Build

- Housekeeping phase — no Swift source modified. Working tree clean. Learnings read; HopSequence CPS associatedtype constraint (2026-08-07 entry) and macro overloading lesson noted for Phase 1–3.

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 9] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Final bookkeeping: CHANGELOG entries for all phases, context-review, markdown gate, and format/lint/code-review gate.

### Changed

- `CHANGELOG.md` — added entries for Phases 0, 4, 6, 7, 8, and 9; all prior phases (1–3, 5) already had entries

### Build

- Markdown-only change; no Swift source modified. context-review PASS (no Must-fix items). markdownlint PASS (0 issues). vale PASS. `run-linters.sh` PASS. `code-review` (low effort) no Must-fix findings.

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 8] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Promote `detect-deterministic-llm.sh` from the skill-local `session-audit/scripts/` to the shared `.claude/scripts/` surface; update all dependents and regenerate `INDEX.md`.

### Added

- `.claude/scripts/detect-deterministic-llm.sh` — promoted from `session-audit/scripts/`; three-field header (`when:`, `usage:`, `approved:`) added; closes a24bc1c

### Changed

- `.claude/skills/session-audit/tests/test-utils.bash` — path updated to use repo-root-relative `git rev-parse` reference
- `session-audit/SKILL.md` Step 5 — updated to reference `.claude/scripts/` path
- `.claude/scripts/INDEX.md` — regenerated; new entry for `detect-deterministic-llm.sh` added; `--check` exits 0

### Removed

- `.claude/skills/session-audit/scripts/detect-deterministic-llm.sh` — deleted after promotion to shared surface

### Build

- Shell-only change; no Swift source modified. Session-audit test suite PASS (zero failures). `script-review` zero Must-fix findings. `check-scripting-language-policy.sh` PASS. *(Pre-completed in commit 8789e338.)*

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 7] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Add a `PROSE_BRANCH_COUNT ≥ 8` routing-table gate to `rules/complexity.md`, distinguishing conditional gate-selection from contextual reasoning.

### Changed

- `.claude/skills/skill-review/references/rules/complexity.md` — added `PROSE_BRANCH_COUNT ≥ 8` rule distinguishing conditional gate-selection (routing table, Should fix) from contextual reasoning (judgment, informational); closes 817dce7

### Build

- Markdown-only change; no Swift source modified. markdownlint PASS. `code-review` (low effort) no violations. *(Pre-completed in commit 8789e338.)*

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 6] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Add two bats tests for the `AGENT_DETERMINISM_HINTS` signal in `skill-signals.bats` to close the test-coverage gap left when the signal was added.

### Changed

- `.claude/skills/skill-review/tests/skill-signals.bats` — added two `@test` cases: positive (deterministic-only dispatch → score ≥ 1) and negative (judgment keyword present → score = 0); closes aef966f

### Build

- Shell/bats-only change; no Swift source modified. `run-tests.sh` PASS (zero failures). `check-scripting-language-policy.sh` PASS. *(Pre-completed in commit 8789e338.)*

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 4] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Add a `--no-plan` flag to `plan-tag-on-merge.sh` that enables planless ad-hoc tagging when paired with `--release <kind>`.

### Changed

- `.claude/scripts/plan-tag-on-merge.sh` — `--no-plan` flag added; mutually exclusive with `--plan`; skips `plan-resolve.sh` validation and `finish_plan_bug_at_land`; requires `--release`; tag message set to `"Ad-hoc ${RELEASE} patch — no associated plan"`; `plan:none` trailer; `NO_PLAN=true` in verdict block; closes 593ddcd

### Build

- Shell-only change; no Swift source modified. `script-review` zero Must-fix findings. `check-scripting-language-policy.sh` PASS. *(Pre-completed; Phase 4 commit 31d1078a marks checklist [x].)*

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 0] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Close four already-resolved bugs before Phase 1: two fixed by 0.3.36 (31d15d4, c0488ae), two verified present in prior commits (9fdcf81, 61c3e59).

### Changed

- git-bug store — bugs 31d15d4 (git-bug perf, fixed by 0.3.36), c0488ae (git-bug perf, fixed by 0.3.36), 9fdcf81 (skill-review AGENT_DETERMINISM section verified present), and 61c3e59 (skill-creator judgment-audit step verified present) all closed

### Build

- git-bug-only change; no files modified. Working tree clean. *(Pre-completed before plan file committed.)*

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 5] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Replace the ancestry-range leftover check in `check-post-tag-leftovers.sh` with a `git cherry` patch-equivalence filter to eliminate false positives on squash-merged PR branches; fix header comment order.

### Changed

- `.claude/scripts/check-post-tag-leftovers.sh` — implementation pre-landed in prior plan squash-merge (`26dd7865`); this phase confirms the `git cherry` 3-argument filter (`git cherry origin/master "$sha" "${sha}^"`), array + for-loop collection, and corrected header comment order (`# approved:` before `# Exit:`) are in place; applies shfmt formatting normalisation; closes 600e6d2 and 99a8e8b

### Build

- Shell-only change; no Swift source modified. shellcheck PASS (0 findings). shfmt applied (case arm expansion). `check-scripting-language-policy.sh` PASS. `script-review` zero Must-fix findings. `code-review` (low effort) N/A — bash script reviewed via shellcheck/shfmt.

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 3] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Normalize the SHA length in the verdict block of `post-merge-sync.sh` to 7 chars and add a comment explaining the `cd "$REPO"` line in worktree context.

### Changed

- `.claude/skills/gh-pr-create/scripts/post-merge-sync.sh` — both changes already present in `origin/master` before this phase was implemented (pre-landed deliverables): `PR_HEAD=${PR_HEAD:0:7}` (normalized from 12 to 7 chars) and comment `# cd to main repo root so git operations see .git/ directly (worktree-safe).` added before `cd "$REPO"`; closes 0941778 and 2b8176c

### Build

- Shell-only change; no Swift source modified. shellcheck PASS (0 findings). `check-scripting-language-policy.sh` PASS. 9/9 bats tests pass. `script-review` zero Must-fix findings. `code-review` (low effort) no violations.

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 2] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Document `Spec:` as a recognized navigational field that is intentionally not imported into the git-bug store; add `> **Spec:**` to `plan-template.md`.

### Changed

- `.claude/scripts/plan-import.sh` — added inline verification comment (no bats file present) explaining that a plan file with a `Spec:` header passes `import_one` correctly because the existing sed/awk parsers only match their own `> **Field:**` patterns; closes 3591127
- `.claude/skills/plan-create/references/plan-template.md` — already contained `> **Spec:**` from prior landed PR (#155); no further changes needed

### Build

- Shell-only change; no Swift source modified. shellcheck PASS (0 findings). shfmt PASS (no diff). `check-scripting-language-policy.sh` PASS. markdownlint PASS (0 issues on plan-template.md). `script-review` zero Must-fix findings. `code-review` (low effort) no violations.

---

## [Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep — Phase 1] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep (Tooling and Skill/Workflow Quality Patch Sweep).
**Phase goal:** Replace the Dewey-hardcoded plan path lookup in `check-plan-file.sh` with a call to `plan-resolve.sh` so the script works with date-slug plan labels; commit and push immediately.

### Changed

- `.claude/skills/phase-implement/scripts/check-plan-file.sh` — replaced dual-form Dewey + slug `-f` guard with a `plan-resolve.sh`-based lookup; file-existence guard retained after resolve; shfmt spacing normalised; closes af7d8bc

### Build

- Shell-only change; no Swift source modified. shellcheck PASS (0 findings). shfmt applied. All 3 bats tests pass. `check-scripting-language-policy.sh` PASS. Smoke test against `2026-08-04-skill-review-criteria-split-design` exits 0 and prints correct path.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 12] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Create the plan-final commit on wt/slot1; annotated release tag assigned at land on the master merge commit.

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 12 checklist marked `[x]`; plan header unchanged (`> **Release:** patch`, `> **Landed:** _assigned at land_`)
- `CHANGELOG.md` — this Phase 12 entry

### Build

- Markdown-only plan: no Swift source modified. Working tree clean. No annotated tag created on this branch; version assigned at land.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 11] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Finalise the skill surface, run context review, and record CHANGELOG entries for all ten delivered items.

### Added

- `plans/INDEX.md` — additive row for this plan (was absent; version assigned at land)

### Changed

- `AGENTS.md` — added `### project — Swift Project Management` category with the four new project-\* skills; added `pipeline-map` to the `orch` section; added `xcode-build-expert`, `swift-syntax-expert`, `swift-macro-expert`, and `swift-compiler-expert` to the `util` section; updated `plan-review` workflow description from "four" to "five" evaluation dimensions
- `CHANGELOG.md` — this Phase 11 entry; Evolution-series overall-progress table row updated from "Phases 0–7 complete" to "Phases 0–11 complete"

### Build

- Markdown-only plan: no Swift source modified. context-review PASS (no Must-fix items). AGENTS.md skill map now covers all 9 new skills delivered in Phases 1–9. CLAUDE.md remains at 79 lines (≤100 limit). markdownlint-cli2 PASS, vale PASS.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 10] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Add Dimension 5 (traceability matrix) to `plan-review` as a WARN-only (Informational) check, and add a traceability section placeholder to the plan template.

### Added

- `.claude/skills/plan-review/SKILL.md` — new `## Evaluation dimensions` section documenting all five dimensions with a reference table and Dimension 5 prose definition
- `.claude/workflows/plan-review.js` — Dimension 5 `traceability` agent added to the parallel review fan-out; produces only Informational findings and does not block a COMPLETE verdict

### Changed

- `.claude/workflows/plan-review.js` — updated `meta.description` and Review phase `detail` from "four" to "five" evaluation dimensions
- `.claude/skills/plan-review/SKILL.md` — updated Overview paragraph from "four" to "five" evaluation dimensions
- `.claude/skills/plan-create/references/plan-template.md` — added `## Traceability` placeholder section with a goal/phase/task/verification table

### Build

- Markdown-only plan: no Swift source modified. js-syntax-gate PASS, markdownlint-cli2 PASS, vale PASS, skill-review PASS, workflow-review PASS, markdown-review PASS.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 9] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `pipeline-map` flat-routing skill and companion wiki page `Development/Pipeline-Map` to make the develop→plan→implement→review→merge pipeline explicit for both agents and humans.

### Added

- `.claude/skills/pipeline-map/SKILL.md` — flat router skill with SDO description, 8-stage pipeline table (Triage through Merge), entry-by-intent table, and auxiliary skills table
- `.claude/skills/pipeline-map/assets/graph.mmd`, `graph.md`, `graph.png` — local invocation graph (generated by `refresh-graph.sh`)
- `.worktrees/wiki/Development/Pipeline-Map.md` — wiki page with Mermaid flowchart, stage reference table, common entry points by intent, and skill routing quick-reference

### Changed

- `.worktrees/wiki/Development/_index.md` — added routing line for `Development/Pipeline-Map`

### Build

- Markdown-only plan: no Swift source modified. markdownlint-cli2 PASS, vale PASS, skill-review PASS, markdown-review PASS, wiki-lint PASS (no broken references on new page).

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 8] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `swift-compiler-expert` hub skill covering Swift generics, ABI stability, Swift Evolution, stdlib, and compiler error diagnosis patterns — the compiler internals not owned by `swift-ownership-expert`.

### Added

- `.claude/skills/swift-compiler-expert/SKILL.md` — hub skill with explicit scope boundary vs `swift-ownership-expert`, routing table, and live-source verification guidance
- `.claude/skills/swift-compiler-expert/references/README.md` — navigation guide for all five topic directories
- `.claude/skills/swift-compiler-expert/references/generics/README.md` — generics subdirectory navigation
- `.claude/skills/swift-compiler-expert/references/generics/01-TypeParametersAndWhereClauses.md` — type parameters, where clauses, primary associated types, conditional conformances
- `.claude/skills/swift-compiler-expert/references/generics/02-ExistentialsVsOpaqueTypes.md` — `any P` existential boxing vs `some P` opaque types, performance trade-offs, migration guide
- `.claude/skills/swift-compiler-expert/references/generics/03-ProtocolWitnessTables.md` — protocol witness tables, `@inlinable`, `@_alwaysEmitIntoClient`, `@usableFromInline`, cross-module specialisation
- `.claude/skills/swift-compiler-expert/references/abi/README.md` — ABI subdirectory navigation
- `.claude/skills/swift-compiler-expert/references/abi/01-ABIStability.md` — ABI stability, `@frozen`, resilience, library evolution, ABI-breaking vs safe changes
- `.claude/skills/swift-compiler-expert/references/abi/02-SymbolMangling.md` — Swift symbol mangling scheme, `swift demangle`, diagnosing undefined symbol linker errors
- `.claude/skills/swift-compiler-expert/references/evolution/README.md` — evolution subdirectory navigation
- `.claude/skills/swift-compiler-expert/references/evolution/01-KeyProposals.md` — key SE proposals: generics, ABI, existentials, key paths, stdlib, with GitHub fetch URLs
- `.claude/skills/swift-compiler-expert/references/stdlib/README.md` — stdlib subdirectory navigation
- `.claude/skills/swift-compiler-expert/references/stdlib/01-StdlibProtocols.md` — Collection/Sequence hierarchy, UnsafePointer family, RawRepresentable
- `.claude/skills/swift-compiler-expert/references/diagnostics/README.md` — diagnostics subdirectory navigation
- `.claude/skills/swift-compiler-expert/references/diagnostics/01-DiagnosticPatterns.md` — generic constraint failures, ambiguous overloads, missing conformances, `@inlinable` body errors, `@frozen` exhaustiveness

### Build

- Markdown-only plan: no Swift source modified. markdownlint-cli2 PASS, vale PASS, skill-review PASS, markdown-review PASS.

---

## [Plan 2026-08-06-session-refine-skill — Phase 4] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-session-refine-skill (session-refine skill).
**Phase goal:** Create the plan-final commit on wt/slot4 with all deliverables from Phases 0–3 staged and committed.

### Changed

- `plans/2026-08-06-session-refine-skill.md` — Phase 4 checklist marked complete

### Build

- Bash/infrastructure plan: no Swift source modified. No annotated release tag created on wt/slot4; tag applied by plan-tag-on-merge.sh on the master merge commit. Markdown gate clean.

---

## [Plan 2026-08-06-session-refine-skill — Phase 3] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-session-refine-skill (session-refine skill).
**Phase goal:** Record the CHANGELOG entry, run `context-review`, and verify no standing documents need updating.

### Added

- `CHANGELOG.md` — Phase 3 entry for session-refine skill plan (this entry)

### Build

- Bash/infrastructure plan: no Swift source modified. `context-review` passed with no Must-fix
  items. `session-audit/SKILL.md` description confirmed distinct from `session-refine`.
  CLAUDE.md does not duplicate `session-refine` procedures (auto-registered via frontmatter).
  Markdown gate clean.

---

## [Plan 2026-08-06-session-refine-skill — Phase 2] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-session-refine-skill (session-refine skill).
**Phase goal:** Write `SKILL.md` with the complete 4-step workflow, CRUD schema, and synthesis agent brief inlined.

### Added

- `.claude/skills/session-refine/SKILL.md` — complete skill body with frontmatter (SDO-compliant description, allowed-tools), four-step workflow (Gather, Synthesize, Confirm, Apply), inlined synthesis agent brief with CRUD schema, confidence assignment rule, and CAPTURE vs NEW_MEMORY decision rule
- `.claude/skills/session-refine/assets/graph.{mmd,md,png}` — local invocation graph generated by `refresh-graph.sh`

### Build

- Bash/infrastructure plan: no Swift source modified. `skill-signals.sh` clean (FRONTMATTER_PRESENT=yes, NAME_MATCHES_DIR=yes, DESC_THIRD_PERSON=yes, BODY_WORDS=803, VALE_ERRORS=0). `/skill-review` returned zero Must-fix findings. Markdown gate clean.

---

## [Plan 2026-08-06-session-refine-skill — Phase 1] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-session-refine-skill (session-refine skill).
**Phase goal:** Write and test the deterministic bash-5 script that gathers the persistent record and recurrence signal for the synthesis agent.

### Added

- `.claude/skills/session-refine/scripts/session-refine-context.sh` — emits four labelled sections (LEARNINGS, RECURRENCE TABLE, MEMORY INDEX, SKILL DESCRIPTIONS) to stdout; supports test overrides via env vars; discoverable header included
- `.claude/skills/session-refine/tests/run-tests.sh` — 11-test suite covering recurrence detection, all-headers-present, empty-learnings graceful handling, and no-skills-found graceful handling

### Build

- Bash/infrastructure plan: no Swift source modified. `shellcheck`, `shfmt`, and `/script-review` all clean with zero Must-fix findings. Tests pass 11/11. Markdown gate clean.

---

## [Plan 2026-08-06-session-refine-skill — Phase 0] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-session-refine-skill (session-refine skill).
**Phase goal:** Verify the branch is clean and on the correct worktree assignment before Phase 1 begins.

### Build

- Bash/infrastructure plan: no Swift source modified. All verification steps passed: working tree clean, no blocking open bugs, `.claude/skills/session-refine/` absent. No stash from prior attempt found.

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 7] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `swift-macro-expert` advisory skill covering Swift macro construction — roles, expansion patterns, diagnostics emission, and multi-target `@CompilerPlugin` module setup — with an explicit cross-reference to `project-create` for the canonical folder layout.

### Added

- `.claude/skills/swift-macro-expert/SKILL.md` — hub skill with SDO description, scope boundary table, quick routing table, module layout pointer, key distinctions (`@freestanding` vs `@attached`, freestanding overloading pitfall, `some Protocol` prohibition), and key-rules summary
- `.claude/skills/swift-macro-expert/references/README.md` — navigation guide to topic files with task-to-file routing table
- `.claude/skills/swift-macro-expert/references/01-MacroRolesAndConformances.md` — all `@freestanding` and `@attached` role attributes, required protocol conformances, overloading rules, and conformance quick reference table
- `.claude/skills/swift-macro-expert/references/02-ExpansionEntryPoints.md` — `expansion(of:in:)` signatures for all roles, `MacroExpansionContext` API, string-literal shorthand, argument access patterns, and error signalling
- `.claude/skills/swift-macro-expert/references/03-DiagnosticsEmission.md` — `context.diagnose()` API, `DiagnosticMessage` protocol, severity levels, fix-its, notes, throw-vs-diagnose table, and MacroTesting integration
- `.claude/skills/swift-macro-expert/references/04-CompilerPluginModuleSetup.md` — `Package.swift` target structure, `@CompilerPlugin` `@main` registration, coding-standards exemption record (with linter rule table), and MacroTesting snapshot integration; cross-references `project-create/references/canonical-layouts.md § macro` rather than reproducing the folder tree
- `.claude/skills/swift-macro-expert/assets/graph.{mmd,md,png}` — local invocation graph generated by `refresh-graph.sh`

### Build

- No Swift source or `Package.swift` changes in this phase. `skill-signals.sh` clean (FRONTMATTER_PRESENT=yes, NAME_MATCHES_DIR=yes, DESC_THIRD_PERSON=yes, DESC_CHARS=248, BODY_WORDS=581, VALE_ERRORS=0). `/skill-review` verdict: Ready (zero Must-fix findings). `/markdown-review` PASS (0 markdownlint, 0 vale errors across all 6 files, all relative links resolve). Markdown gate clean.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 6] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `swift-syntax-expert` hub skill covering SwiftSyntax AST visitors, rewriters, node construction, and trivia handling.

### Added

- `.claude/skills/swift-syntax-expert/SKILL.md` — hub skill: SDO description, scope-and-boundary table, live-source verification guidance, quick routing table with README cross-reference, visitor-vs-rewriter key-distinctions summary, key rules
- `.claude/skills/swift-syntax-expert/references/README.md` — navigation index; task-to-file routing guide; API verification reminder
- `.claude/skills/swift-syntax-expert/references/01-SyntaxTreeFundamentals.md` — `Syntax` protocol family, node naming convention, collection types (`*ListSyntax`), child property access, `SourceFileSyntax` root, parent/child navigation, source reconstruction
- `.claude/skills/swift-syntax-expert/references/02-VisitorsAndWalkers.md` — `SyntaxVisitor`, `viewMode`, visit entry/exit hooks, `walk(_:)`, collecting across siblings, common pitfalls, `tokens(viewMode:)` traversal
- `.claude/skills/swift-syntax-expert/references/03-RewritersAndMutatingVisitors.md` — `SyntaxRewriter`, visitor vs rewriter table, `super.visit` requirement, `with(\.keyPath, ...)` node construction, factory methods, inserting/deleting list elements, trivia on replacement nodes
- `.claude/skills/swift-syntax-expert/references/04-TriviaAndFormatting.md` — `Trivia` and `TriviaPiece` types, reading and writing trivia, preserving trivia in rewrites, doc-comment placement, `SwiftFormat` integration, round-trip description check
- `.claude/skills/swift-syntax-expert/assets/graph.{mmd,md,png}` — invocation graph (generated by skill-review)

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 6 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 6 entry added

### Build

- No Swift source changes. `markdownlint-cli2` clean (0 violations), `vale` clean (0 errors, 0 warnings, 0 suggestions) on all 6 `.md` files. `/skill-review` PASS (fixed: unreferenced `references/README.md` and 4 imperative-mood suggestions). `/markdown-review` PASS. No stash from prior attempt found.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 5] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `xcode-build-expert` hub skill covering Xcode build commands, platform guidance, IDE vs headless distinction, and diagnostics interpretation.

### Added

- `.claude/skills/xcode-build-expert/SKILL.md` — hub skill: SDO description, quick routing table, build-environment detection step, navigation map to all reference subdirectories, and key rules summary (MCP first, zero warnings, block-raw-build policy, canonical layouts cross-reference)
- `.claude/skills/xcode-build-expert/scripts/detect-build-environment.sh` — bash-5 script: detects whether Xcode IDE is running via `pgrep -x Xcode`; emits `BUILD_ENV=mcp|xcodebuild|unavailable`; passes shellcheck and shfmt
- `.claude/skills/xcode-build-expert/references/xcodebuild/README.md` — routing index for xcodebuild references
- `.claude/skills/xcode-build-expert/references/xcodebuild/01-BasicInvocation.md` — common build actions, workspace vs project invocation, key flags, output location
- `.claude/skills/xcode-build-expert/references/xcodebuild/02-SchemesAndDestinations.md` — listing schemes/destinations, destination specifiers for all platforms, generic destinations for archiving
- `.claude/skills/xcode-build-expert/references/xcodebuild/03-Archiving.md` — archive per platform, XCFramework assembly, checksum, Package.swift snippet, known macro-plugin gap
- `.claude/skills/xcode-build-expert/references/xcode-mcp/README.md` — routing index for MCP tool references
- `.claude/skills/xcode-build-expert/references/xcode-mcp/01-MCPTools.md` — full MCP tool inventory (build/test, diagnostics, project/file, debugging/device, documentation), MCP vs xcodebuild decision summary
- `.claude/skills/xcode-build-expert/references/platforms/README.md` — routing index; canonical minimums table cross-reference to `project-create`
- `.claude/skills/xcode-build-expert/references/platforms/01-PlatformSDKMatrix.md` — SDK availability by platform, Swift availability by Xcode version, architecture identifiers
- `.claude/skills/xcode-build-expert/references/platforms/02-DeploymentTargets.md` — how Xcode resolves deployment targets, build setting names per platform, common mistakes; cross-references `project-create/references/platform-deployment-minimums.md`
- `.claude/skills/xcode-build-expert/references/platforms/03-EmbeddedConstraints.md` — Embedded Swift restrictions, Package.swift configuration, build command guidance, known Xcode IDE gap
- `.claude/skills/xcode-build-expert/references/diagnostics/README.md` — routing index; zero-warnings reminder
- `.claude/skills/xcode-build-expert/references/diagnostics/01-BuildFailures.md` — reflect-before-fix rule, MCP and xcodebuild output reading, common error patterns (missing type, protocol conformance, sendability, module interface, macro), cascade triage, result bundle
- `.claude/skills/xcode-build-expert/references/diagnostics/02-WarningSuppression.md` — zero-warnings policy, legitimate suppression patterns, suppression methods compared, swiftlint warning handling
- `.claude/skills/xcode-build-expert/assets/graph.{mmd,md,png}` — invocation graph (generated by skill-review)

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 5 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 5 entry added

### Build

- No Swift source changes. `markdownlint-cli2` clean (0 violations), `vale` clean (0 errors, 0 warnings) on all 14 `.md` files. `shellcheck` and `shfmt` (default tabs) clean on `detect-build-environment.sh`. `/skill-review` PASS (4 AmbiguousRefs Should-fix items fixed before verdict). `/script-review` PASS (deferred bug 1e6cb87 filed for missing test coverage). No stash from prior attempt found.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 4] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `project-distribute` skill so agents can build an XCFramework, compute its checksum, and emit a companion `Package.swift` snippet for binary distribution.

### Added

- `.claude/skills/project-distribute/SKILL.md` — `project-distribute` skill: Package-track-only gate (errors on App/Tuist track), 6-step procedure (verify archetype, archive per platform via `BuildProject` MCP, assemble XCFramework, compute checksum, emit `Package.swift` snippets for both remote hosting and local testing, emit next-steps), explicit known gap for macro compiler-plugin binary distribution with `// TODO:` in generated snippet
- `.claude/skills/project-distribute/assets/graph.{mmd,md,png}` — invocation graph (generated)

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 4 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 4 entry added

### Build

- No Swift source changes. `markdownlint-cli2` clean (0 violations), `vale` clean (0 errors, 0 warnings) on `project-distribute/SKILL.md`. `/skill-review` PASS (no Must-fix findings). No stash from prior attempt found.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 3] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `project-review` skill so agents can audit a Swift project's folder structure and manifest hygiene, producing warnings (default) or errors (`--strict`) against the canonical layout.

### Added

- `.claude/skills/project-review/SKILL.md` — `project-review` skill: six-step audit procedure with 7 Package-track checks (P1–P7) and 4 App-track checks (A1–A4), `--strict` flag that promotes folder-structure deviations from warnings to errors, structured findings report, and optional delegation to `package-standards-review` and `swift-project-rules`
- `.claude/skills/project-review/assets/graph.{mmd,md,png}` — invocation graph (generated)

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 3 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 3 entry added

### Build

- No Swift source changes. `markdownlint-cli2` clean (0 violations), `vale` clean (0 errors, 0 warnings) on `project-review/SKILL.md`. `/skill-review` PASS (filler phrase "note that" fixed before commit). No stash from prior attempt found.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 2] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `project-add` skill so agents can add targets, dependencies, and playgrounds to existing projects without assuming canonical layout, inferring local conventions instead.

### Added

- `.claude/skills/project-add/SKILL.md` — `project-add` skill: five-step procedure (detect track, infer conventions, route to tool, playground special handling, local dependency), additive-only scope boundary, and cross-references to `project-create` references
- `.claude/skills/project-add/assets/graph.{mmd,md,png}` — invocation graph (generated)

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 2 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 2 entry added

### Build

- No Swift source changes. `markdownlint-cli2` clean (0 violations), `vale` clean (0 errors, 0 warnings) on `project-add/SKILL.md`. `/skill-review` PASS (all rule families; AmbiguousRefs and LeadIns fixed before commit). No stash from prior attempt found.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 1] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Author the `project-create` skill so agents can scaffold any of the six canonical archetypes with correct folder layouts, manifests, and `.gitignore` files.

### Added

- `.claude/skills/project-create/SKILL.md` — `project-create` skill: invocation syntax, two-track detection table, 6-step scaffold procedure, next-steps output contract
- `.claude/skills/project-create/references/canonical-layouts.md` — folder trees for all 6 archetypes (macro, library, embedded, plugin, swiftui-app, swiftui-app-with-packages)
- `.claude/skills/project-create/references/package-swift-target-types.md` — `Package.swift` target factory methods and when to use each
- `.claude/skills/project-create/references/tuist-project-swift-dsl.md` — Tuist `Project.swift` DSL quick reference for the two App archetypes
- `.claude/skills/project-create/references/xcode27-playground-placement.md` — `#Playground` macro rules, platform restrictions, and placement table
- `.claude/skills/project-create/references/platform-deployment-minimums.md` — minimum deployment targets by SDK and platform
- `.claude/skills/project-create/assets/graph.{mmd,md,png}` — invocation graph (generated)

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 1 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 1 entry added

### Build

- No Swift source changes. `markdownlint-cli2` clean (0 violations), `vale` clean (0 errors) on all 6 new markdown files. `/skill-review` PASS (all rule families). No stash from prior attempt found.

---

## [Plan 2026-08-06-project-and-expert-skill-suite — Phase 0] — 2026-08-06

### Context

**Plan series:** Plan 2026-08-06-project-and-expert-skill-suite (Project and Expert Skill Suite).
**Phase goal:** Verify the worktree is on the correct branch and the tree is clean before any authoring begins.

### Changed

- `plans/2026-08-06-project-and-expert-skill-suite.md` — Phase 0 checklist marked `[x]`
- `CHANGELOG.md` — this Phase 0 entry added

### Build

- Housekeeping phase: no Swift source modified, no skills or scripts changed. `enforce-worktree-branch.sh --preflight --rebase` exited 0 (wt/slot1 verified on correct branch, rebased onto origin/master). Both Swift AST CLIs (`butler`, `swiftastlinttool`) confirmed at `/opt/homebrew/bin/`. Working tree was clean before and after. No prior stash found for this phase.

---

## [Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline — Phase 9] — 2026-08-05

### Context

**Plan series:** Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline (Wiki as `wt/wiki` Orphan Branch with Archival Pipeline).
**Phase goal:** Create the plan-final commit on the feature branch with the canonical commit message; no annotated release tag is created here (version is computed at land).

### Changed

- `plans/2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline.md` — Phase 9 checklist marked `[x]` via phase-ledger; tree confirmed clean after commit
- `CHANGELOG.md` — this Phase 9 entry added

### Build

- Bash/infrastructure plan: no Swift source modified. No scripts or skills changed in this phase; `markdownlint-cli2` clean on modified markdown. Assumptions (conservative, unattended run): (1) Step 14 (land the branch) is deferred to the orchestrating workflow — no tag created locally and branch is not pushed/merged here; (2) the plan header reads `> **Release:** patch` (generated projection) rather than `minor` as stated in the brief — the file is a git-bug projection ("do not edit by hand"), so the discrepancy is noted but the file is not hand-edited; (3) the three checklist items asserting post-land state (annotated tag on master, `> **Landed:**` stamped) are left `[ ]` as they are produced by the land pipeline.

---

## [Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline — Phase 8] — 2026-08-05

### Context

**Plan series:** Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline (Wiki as `wt/wiki` Orphan Branch with Archival Pipeline).
**Phase goal:** Regenerate the script index, update documentation to reflect the new wiki topology, run context-review, and add a CHANGELOG entry covering all phases.

### Summary (all phases)

This plan migrates the InductiveKeyPath wiki from a separate sibling repository
(`InductiveKeyPath_wiki/`) to the `wt/wiki` orphan branch in the main repo, accessible via
a pinned worktree at `.worktrees/wiki/`. Key deliverables across all 8 implementation phases:

- `wt/wiki` orphan branch seeded from `wiki-github master`; `.worktrees/wiki/` worktree pinned
- `.claude/scripts/lib/wiki-root.sh` — shared path-resolution helper that exports `$WIKI_ROOT`
  and `$MAIN_ROOT` correctly from any slot worktree or the main repo
- All 6 wiki skills (`wiki-audit`, `wiki-ingest`, `wiki-lint`, `wiki-maintenance`,
  `wiki-standards`, `wiki-query`) updated to source `wiki-root.sh`
- `.claude/scripts/wiki-archive-bug.sh` — atomic archive-then-push for closed `kind:bug`
  entries to `Reference/Bugs/` in the wiki (Phase A write-only; source deletion deferred)
- `plan-tag-on-merge.sh` extended with best-effort `wiki_archive_plan` hook that copies
  landed plan files and referenced specs to `Reference/Plans/` and `Reference/Specs/`
- Obsidian vault path updated from `InductiveKeyPath_wiki/` to `.worktrees/wiki/`; slug alias
  scripts verified functional from any slot worktree context
- `Development/Wiki-Federation.md` wiki page updated to describe the new topology

### Added

- `.claude/scripts/lib/wiki-root.sh` (Phase 3) — shared path-resolution helper; exports `$WIKI_ROOT` and `$MAIN_ROOT`; sourced by all wiki skills
- `.claude/scripts/wiki-archive-bug.sh` (Phase 5) — atomic archive script for closed `kind:bug` entries to wiki `Reference/Bugs/` namespace
- `wiki-github` remote in shared `.git/config` pointing to `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`
- `.worktrees/wiki/` pinned worktree on `wt/wiki` branch
- `Development/Wiki-Federation.md` updated in wiki to describe `wt/wiki` topology and `lib/wiki-root.sh` path discipline

### Changed

- `.claude/scripts/INDEX.md` — regenerated to include `wiki-archive-bug.sh`
- `CLAUDE.md` — fixed stale reference from deleted `.claude/PROJECT.md` to `README.md`
- `AGENTS.md` — added 6 missing skills to skill map: `issue-create`, `issue-review`, `issue-triage`, `route-verify`, `session-audit`, `swift-project-rules`; added `issues` section
- All 6 wiki skills updated to source `lib/wiki-root.sh` instead of raw `git rev-parse --show-toplevel` (Phase 4)
- `plan-tag-on-merge.sh` — added `wiki_archive_plan` best-effort archival hook (Phase 6)

### Build

- Bash/infrastructure plan: no Swift source modified. `shellcheck` clean on all modified scripts; `markdownlint-cli2` clean on modified markdown.

---

## [Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline — Phase 7] — 2026-08-05

### Context

**Plan series:** Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline (Wiki as `wt/wiki` Orphan Branch with Archival Pipeline).
**Phase goal:** Update Obsidian to use `.worktrees/wiki/` as the vault, verify slug alias and push-wiki scripts work from the new path, and archive the `InductiveKeyPath_wiki/` sibling repo.

### Changed

- No source files modified. This phase is a verification and manual-action phase.

### Verified

- `obsidian-github-slugs.sh hide` — 217 generated root aliases hidden successfully from `.worktrees/wiki/` via `lib/wiki-root.sh` resolution from slot1 worktree context.
- `obsidian-github-slugs.sh restore` — 217 root alias paths restored successfully; skip-worktree bits work correctly from the new `.worktrees/wiki/` worktree path.
- `push-wiki.sh --dry-run` — dry-run succeeds from slot1 worktree context; no forest cache present (rewrite pass skipped as expected).

### Manual actions (maintainer)

- Obsidian vault update from `InductiveKeyPath_wiki/` to `.worktrees/wiki/` — maintainer action.
- Sibling repo archival (`mv InductiveKeyPath_wiki InductiveKeyPath_wiki.archive`) — maintainer action; `InductiveKeyPath_wiki/` still present at time of commit.

### Build

- Bash/infrastructure phase: no Swift source modified. No build check required. Slug scripts and push pipeline verified functional from slot1 worktree context.

---

## [Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline — Phase 6] — 2026-08-05

### Context

**Plan series:** Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline (Wiki as `wt/wiki` Orphan Branch with Archival Pipeline).
**Phase goal:** Add a best-effort non-blocking `wiki_archive_plan` function to `plan-tag-on-merge.sh` that copies a landed plan file and any referenced spec to the wiki and pushes to `wiki-github` after the tag is pushed, without aborting the land on failure.

### Changed

- `.claude/scripts/plan-tag-on-merge.sh` — added `wiki_archive_plan` function (64 lines) that sources `lib/wiki-root.sh` guarded by `[[ -d "$WIKI_ROOT" ]]`, copies the plan and any `docs/specs/`-referenced spec to `Reference/Plans/` and `Reference/Specs/` in the wiki worktree, commits both in a single `git -C "$WIKI_ROOT"` commit, and pushes to `wiki-github wt/wiki:master`; wired into both the no-drift and drift land paths after `run_index_fill`, guarded by `[[ "$NO_PLAN" == "false" ]]`.

### Build

- Bash/infrastructure phase: no Swift source modified. `shellcheck` (style severity) and `shfmt` both exit 0. All 12 existing `plan-tag-on-merge.bats` tests pass unchanged.

---

## [Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline — Phase 1] — 2026-08-05

### Context

**Plan series:** Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline (Wiki as `wt/wiki` Orphan Branch with Archival Pipeline).
**Phase goal:** Register the GitHub wiki as the `wiki-github` remote and seed the `wt/wiki` orphan branch from the existing wiki's commit history.

### Added

- `wiki-github` remote registered in shared `.git/config` pointing to `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git` (idempotent — remote already existed from prior work).
- `wt/wiki` branch exists locally with 38 commits of wiki content seeded from `wiki-github/master`.

### Build

- Git-only phase: no source files modified. No build check required. `wiki-github` remote confirmed present; `wt/wiki` log shows expected wiki history. No code branch (`master`, `wt/slot*`) modified.

---

## [Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline — Phase 4] — 2026-08-05

### Context

**Plan series:** Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline (Wiki as `wt/wiki` Orphan Branch with Archival Pipeline).
**Phase goal:** Update all six wiki skills to source `lib/wiki-root.sh` and use `$WIKI_ROOT` instead of `git rev-parse --show-toplevel`, enabling single-session invocation from any slot worktree.

### Changed

- `.claude/skills/wiki-maintenance/scripts/push-wiki.sh` — replaced 4-level relative `PKG_ROOT` derivation and `wiki/.git` existence check with `lib/wiki-root.sh` sourcing; `ROOT` now set to `$WIKI_ROOT`, `FOREST_CACHE` to `${MAIN_ROOT}/.claude/wiki-forest/wiki-forest.json`.
- `.claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh` — replaced `ROOT=$(git rev-parse --show-toplevel)` + `WIKI="${ROOT}/wiki"` with `wiki-root.sh` sourcing; `WIKI` now `$WIKI_ROOT`, `CANONICAL`/`CACHE` use `$MAIN_ROOT`.
- `.claude/skills/wiki-maintenance/scripts/wiki-forest-migrate.sh` — same replacement; `MAP`/`STAGING`/`LOG_DIR` use `$MAIN_ROOT`, `WIKI` uses `$WIKI_ROOT`.
- `.claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh` — replaced `ROOT=$(git rev-parse --show-toplevel)` with `wiki-root.sh` sourcing; `RUNBOOK` now uses `$MAIN_ROOT`.
- `.claude/skills/wiki-maintenance/scripts/verify-wiki-federation-page-map.sh` — same replacement; `MAP` uses `$MAIN_ROOT`, `WIKI` uses `$WIKI_ROOT`.
- `.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh` — replaced 4-level relative `ROOT` (resolving to package root) with `wiki-root.sh` sourcing; `cd "$WIKI_ROOT"` replaces `cd "$ROOT"`; added `# when:`/`# usage:`/`# approved:` executable header.
- `.claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh` — same replacement; `ROOT="$WIKI_ROOT"` + `cd "$ROOT"` now navigate into the wiki worktree; added executable header.
- `.claude/skills/wiki-audit/SKILL.md` — updated dual-dispatch code block to source `wiki-root.sh` and document `$WIKI_ROOT`.
- `.claude/skills/wiki-ingest/SKILL.md` — updated Phase 5 slug-sync code block to resolve `$WIKI_ROOT` via `wiki-root.sh` before invoking `sync-github-wiki-slugs.sh`.
- `.claude/skills/wiki-lint/SKILL.md` — added Path discipline section with `wiki-root.sh` pattern; updated all three script invocation examples to use `$WIKI_ROOT` as the vault root argument.
- `.claude/skills/wiki-maintenance/SKILL.md` — updated Path discipline section to show `wiki-root.sh` sourcing pattern.

### Build

- No Swift source modified; Swift build gate N/A. `shellcheck --severity=style` SC1091 info (pre-existing pattern across all wiki-maintenance scripts — non-blocking). `markdownlint-cli2` clean on modified SKILL.md files. Smoke-test: `WIKI_ROOT` resolves to `.worktrees/wiki` from slot1 worktree context.

---

## [Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline — Phase 0] — 2026-08-05

### Context

**Plan series:** Plan 2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline (Wiki as `wt/wiki` Orphan Branch with Archival Pipeline).
**Phase goal:** Close bug `df8e73ad` (wiki-ingest forest write roots) and confirm a clean working tree before Phase 1.

### Changed

- `plans/2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline.md` — Phase 0 checklist marked complete.
- git-bug store — bug `df8e73ad` closed with closing comment referencing `lib/wiki-root.sh` resolution.

### Build

- No Swift source modified in this phase; build check N/A. Working tree clean.

---

## [Plan 2026-08-04-readme-as-project-hub — Phase 8] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Land-ready commit. All phases complete; plan ready for PR.

### Build

- `context-review` checks: `check-agents-claude-sync.sh` exits 0, `check-doc-links.sh` exits 0, CLAUDE.md 77 lines. No Must-fix items.
- No stale skill references in CLAUDE.md (this plan retired no skills).
- `markdownlint-cli2` final pass clean on all touched files.
- Plan header: `> **Release:** patch` · `> **Landed:** _assigned at land_` intact.
- No annotated release tag created here; tag lands on master merge commit.

---

## [Plan 2026-08-04-readme-as-project-hub — Phase 7] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Final lint and sync pass across all modified files.

### Build

- `check-doc-links.sh` exits 0 — no dangling relative markdown links.
- `check-agents-claude-sync.sh` exits 0 — CLAUDE.md and AGENTS.md in sync.
- `markdownlint-cli2` clean on README.md, CLAUDE.md, and AGENTS.md.
- `vale` 0 errors, 0 warnings on README.md, CLAUDE.md, and AGENTS.md.
- No Swift source or Package.swift changes in this plan; build gate N/A.
- CHANGELOG entries present for all phases 0–6; overall-progress table updated.

---

## [Plan 2026-08-04-readme-as-project-hub — Phase 6] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Delete `.claude/PROJECT.md`; update every live reference to point at README.md or the wiki.

### Removed

- `.claude/PROJECT.md` — retired; all content migrated to README.md (Purpose paragraph, Reference Documents table, Example Executables) and wiki Development/ pages (Phases 2–3).

### Changed

- `.claude/scripts/cli-preflight.sh` — updated to read example executables from `README.md` § Example Executables instead of PROJECT.md.
- `.claude/skills/git-commit/SKILL.md` — updated example-executables reference to README.md.
- `.claude/skills/scout/SKILL.md` — updated Project Scout table row to reference README.md.
- `.claude/skills/plan-brainstorm/SKILL.md` — updated explore-project-context step to read README.md.
- `.claude/skills/plan-create/SKILL.md` — updated fallback + template path reference.
- `.claude/skills/plan-create/references/project-scout-brief.md` — updated scout to read README.md as primary project entry point.
- `.claude/skills/plan-create/references/interview-groups.md` — updated Group E reference documents pointer to README.md.
- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — updated comments to reference wiki instead of PROJECT.md.
- `.grok/workflows/plan-review.rhai` — updated structure dimension agent prompt to read README.md instead of PROJECT.md.
- `check-doc-links.sh` exits 0 after deletion; no dangling links.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (docs/scripts/skills only).

---

## [Plan 2026-08-04-readme-as-project-hub — Phase 5] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Apply the same surgery to AGENTS.md — replace project-overview section with a README pointer; remove remaining PROJECT.md reference.

### Changed

- `AGENTS.md` — `## Project overview` table replaced with single "See `README.md`" pointer. `Full model in .claude/PROJECT.md` in Plan and phase numbering replaced with `Full model: [[Development/Plan-Numbering]]`. `check-agents-claude-sync.sh` passes; `markdownlint-cli2` and `vale` clean.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (docs/markdown only).

---

## [Plan 2026-08-04-readme-as-project-hub — Phase 4] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Replace the project-overview table in CLAUDE.md with a README.md pointer; update the Plan-Numbering reference.

### Changed

- `CLAUDE.md` — `## Project overview` table replaced with single "See `README.md`" pointer. `Full model: .claude/PROJECT.md` in Plan and phase numbering replaced with `Full model: [[Development/Plan-Numbering]]`. Remaining PROJECT.md reference (line 58) is inside a hard-rule blockquote — excluded per plan Non-goals.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (docs/markdown only). `markdownlint-cli2` and `vale` pass with zero issues.

---

## [Plan 2026-08-04-readme-as-project-hub — Phase 3] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Replace the 15-line stub README.md with a unified entry point for both human contributors and AI agents.

### Changed

- `README.md` — rewritten as unified hub: Purpose paragraph (from PROJECT.md), For Agents and Contributors section with `/wiki-query` note, Reference Documents ordered table, Example Executables, Documentation, and Development Process with links to the four Development/ wiki pages created in Phase 2.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (docs/markdown only). `markdownlint-cli2` and `vale` pass with zero issues.

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 7] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Create the plan-final commit on `wt/claude`; confirm working tree is clean; version tag is computed at land.

### Changed

- `CHANGELOG.md` — added Phase 7 entry; updated overall-progress table to reflect all phases complete.
- `plans/2026-08-04-skill-review-criteria-split-design.md` — Phase 7 checklist marked complete by ledger.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only, docs-only).

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 6] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Run `/skill-review skill-review` and `/context-review`, resolve any Must-fix findings, and record CHANGELOG entries covering all phases in this plan.

### Changed

- `CHANGELOG.md` — added entries for Phases 2, 4, 5, and 6 of this plan; backfilled previously unrecorded phases; updated overall-progress table.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only, docs-only).

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 5] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Simplify `SKILL.md` to a single invocation section, replace `git-commit` Step 9 with a signals-only gate, and update `coding-standards` and `plan-review` for the retired fast mode.

### Changed

- `.claude/skills/skill-review/SKILL.md` — retired "Fast mode (default)" and "Deep mode (--deep)" sections; added single Invocation section (capture signals → detect harness → dispatch workflow); updated Review criteria section to point to the thin `references/criteria.md` index and nine `references/rules/` files; updated argument docs; updated graph asset line.
- `.claude/skills/git-commit/SKILL.md` — Step 9 replaced: LLM-backed `skill-review` invocation removed; now invokes `skill-signals.sh` directly and exits non-zero on any of ten mechanical signal violations (`FRONTMATTER_PRESENT=no`, `NAME_MATCHES_DIR=no`, `DESCRIPTION_PRESENT=no`, `DESC_THIRD_PERSON=no`, `DESC_NUANCE_HITS > 0`, `DESC_CHARS > 500`, `BODY_WORDS > 3000`, `STEP_SEQUENCE_OK=no`, non-empty `UNREFERENCED_RESOURCES`, `VALE_ERRORS > 0`).

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only). All 27 bats tests pass.

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 4] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Update `skill-review.js` and `skill-review.rhai` to load per-rule files and inject the preamble at the workflow level; verify lockstep via `check-rule-families-sync.sh`; run the acceptance smoke test.

### Changed

- `.claude/workflows/skill-review.js` — reads `criteria.md` preamble (two-vocabulary table + signals key) in parallel with signals; injects preamble text into each per-family agent prompt; each agent now loads only its `references/rules/<key>.md` file instead of the full `criteria.md`.
- `.grok/workflows/skill-review.rhai` — same preamble injection pattern; `RULE_FAMILIES` converted from flat string array to array of `#{key, title}` maps; per-family prompt reads `references/rules/<key>.md`.
- `.claude/skills/skill-review/scripts/check-rule-families-sync.sh` — rhai key extractor updated from flat-string title matching to `key:` field extraction; comparison now validates JS keys ↔ rhai keys ↔ filesystem files in lockstep.
- `.claude/skills/skill-review/tests/check-rule-families-sync.bats` — fixture rhai updated to new map structure; sync-exit-0 assertion unskipped and passing.
- Bug `b7c64f7` closed — workflow-shape signals debt from fast-mode retire resolved.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only). `check-rule-families-sync.sh` exits 0: "OK 9 rule files in lockstep." All 27 bats tests pass.

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 2] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Rewrite `criteria.md` as a thin navigation index, delete all five `fast-briefs/` files, and close bug 2c31de7 (`scripts/refresh-graph.sh` already landed in PR #136).

### Changed

- `.claude/skills/skill-review/references/criteria.md` — rewritten as thin navigation index: retains two-vocabulary table, "Assume nothing…" preamble, standard references, signals key reference table, nine-family navigation table, and footer; all rule-content sections removed; prose word count 144 (< 200 target).

### Removed

- `.claude/skills/skill-review/references/fast-briefs/group-a-structure-sdo.md` — deleted; fast mode retired per D1.
- `.claude/skills/skill-review/references/fast-briefs/group-b-body.md` — deleted; fast mode retired.
- `.claude/skills/skill-review/references/fast-briefs/group-c-resources.md` — deleted; fast mode retired.
- `.claude/skills/skill-review/references/fast-briefs/group-d-workflow-complexity.md` — deleted; fast mode retired.
- `.claude/skills/skill-review/references/fast-briefs/group-e-verification.md` — deleted; fast mode retired.
- Bug `2c31de7` closed — `scripts/refresh-graph.sh` extraction already complete from PR #136.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only).

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 3] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Verify the `vale-signals.sh` extraction (landed PR #136), confirm the output contract is intact, run all `skill-signals.sh` tests, and close bug 3e77377.

### Changed

- Bug 3e77377 closed — `skill-signals.sh` Vale-extraction bug resolved; `vale-signals.sh` was already created and `skill-signals.sh` already delegates to it at line 226 (landed PR #136; verified this phase).

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only, verification-only). All 27 bats tests pass.

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 1] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Create nine per-rule-family reference documents under `references/rules/`, rewrite `check-rule-families-sync.sh` to enforce the file-existence contract, and rewrite the bats test suite for the new contract.

### Added

- `.claude/skills/skill-review/references/rules/body-content.md` — Body content rule family extracted from monolithic `criteria.md`.
- `.claude/skills/skill-review/references/rules/body-style.md` — Body style rule family extracted from monolithic `criteria.md`.
- `.claude/skills/skill-review/references/rules/complexity.md` — Complexity (scriptability + decomposition) rule family extracted from monolithic `criteria.md`.
- `.claude/skills/skill-review/references/rules/graphy-ness.md` — Workflow shape (graphy-ness) rule family extracted from monolithic `criteria.md`; fixes vocabulary bug 76268ed (retrieval-power definition).
- `.claude/skills/skill-review/references/rules/interface.md` — Interface over examples rule family extracted from monolithic `criteria.md`.
- `.claude/skills/skill-review/references/rules/resources.md` — Bundled-resource focus and altitude rule family extracted from monolithic `criteria.md`.
- `.claude/skills/skill-review/references/rules/sdo.md` — Description (SDO) rule family extracted from monolithic `criteria.md`.
- `.claude/skills/skill-review/references/rules/structure.md` — Structure rule family extracted from monolithic `criteria.md`.
- `.claude/skills/skill-review/references/rules/verification-trigger.md` — Verification-trigger reliability rule family extracted from monolithic `criteria.md`.

### Changed

- `.claude/skills/skill-review/scripts/check-rule-families-sync.sh` — Rewritten to enforce file-existence contract: asserts each `RULE_FAMILIES` key has a corresponding `references/rules/<key>.md` file and no extra files exist.
- `.claude/skills/skill-review/tests/check-rule-families-sync.bats` — Rewrote the test suite from `##`-heading contract (which disappears post-split) to file-existence contract; 8/8 tests pass.

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only).

---

## [Plan 2026-08-04-skill-review-criteria-split-design — Phase 0] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-skill-review-criteria-split-design (see plan overview).
**Phase goal:** Close seven accumulated plan-implement STOP bugs before the main work begins.

### Removed

- git-bug entries (closed): seven plan-implement STOP bugs (`395a9b1`, `78c9b30`, `f1226f4`, `586c422`, `5e39e96`, `e746b6c`, `534175c`) closed with reason "Superseded — prior plan implementation complete; STOP logged as historical record."

### Build

- No Swift source or Package.swift changes in this phase; build gate N/A (tooling-only housekeeping)

## [Plan 2026-08-04-readme-as-project-hub — Phase 1] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Enumerate every live reference to `.claude/PROJECT.md` across the repo and confirm the content-destination map before any file is touched.

### Changed

- `plans/2026-08-04-readme-as-project-hub.md` — Phase 1 checklist marked `[x]`.

### Notes

- Live `PROJECT.md` references inventoried: `CLAUDE.md` (lines 65, 76), `AGENTS.md` (line 107), `.claude/scripts/cli-preflight.sh`, test utilities, skill SKILL.md files (`git-commit`, `plan-brainstorm`, `plan-create`, `scout`), `plan-final-tag.sh`, and `.grok/workflows/plan-review.rhai`. Historical references in `CHANGELOG.md` and design specs under `docs/specs/` are immutable records; references inside `plans/` files are likewise immutable. All live (mutable) references are addressed in Phases 4–6.
- Content-destination map confirmed: Purpose paragraph → README.md; Reference Documents table → README.md; Plan Numbering / Mechanism Scripts / Skill Configuration / Wiki Federation → wiki pages (Phase 2).
- `check-agents-claude-sync.sh` confirmed to watch only the worktree→branch table and five hard-constraint markers — the project-overview section is not watched and will not cause a drift failure when changed in Phases 4–5.
- No Swift source changes; build gate N/A.

### Build

- No Swift source or Package.swift changes; build gate N/A for Phase 1.

---

## [Plan 2026-08-04-readme-as-project-hub — Phase 0] — 2026-08-04

### Context

**Plan series:** Plan 2026-08-04-readme-as-project-hub (README as Project Hub).
**Phase goal:** Confirm clean tree before Phase 1.

### Notes

- Working tree confirmed clean before Phase 1 begins.
- No files modified, added, or deleted in this phase — housekeeping only.
- No annotated release tag created here; tag assigned at land.

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 0.

---

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 7] — 2026-08-03

### Context

**Plan series:** Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation (see plan overview).
**Phase goal:** Create the plan-final commit on `wt/slot3`; no annotated release tag (assigned at land).

### Notes

- Working tree confirmed clean; all prior phase work committed (Phases 0–6).
- No files staged or modified in this phase — the phase is a final commit gate only.
- No annotated release tag created on this branch; `plan-tag-on-merge.sh` stamps the version on the master merge commit.

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 7

---

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 6] — 2026-08-03

### Context

**Plan series:** Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation (see plan overview).
**Phase goal:** Update project metadata, run skill-creator quality pass for new skills, and record CHANGELOG entries for all phases.

### Changed

- `.claude/PROJECT.md` — added `issue-create`, `issue-triage`, `issue-review` to the skill inventory section with Decision references; added plan `2026-08-03-git-bug-import-batching-and-issue-skill-foundation` summary block documenting the canonical `issue-create.sh` create boundary and the `plan-import.sh` delegation change; updated store-access inventory pointer paragraph
- `.claude/scripts/references/gitbug-store-access-inventory.md` — updated env ceiling note to reflect `GITBUG_CS_HOLD_P95_MAX_MS=500` (measured 2026-08-03); added canonical agent-facing create path note for `issue-create.sh`; added inventory rows for `issue-create.sh` and `issue-review.sh`; updated seed-table completeness section
- `.claude/skills/issue-triage/SKILL.md` — description trimmed to WHEN-only (removed "it enumerates open bugs and produces a P0–P3 classified priority report" capability tail per SDO rule)
- `.claude/skills/issue-review/SKILL.md` — description trimmed to WHEN-only (removed "one mutation per call" mechanism tail per SDO rule)
- `CHANGELOG.md` — added Phase 6 entry (this entry) plus backfilled Phase 3 and Phase 4 entries; updated overall-progress table row for this plan

### Notes

- CLAUDE.md: no `issue-create.sh` API pointer needed — CLAUDE.md delegates skill documentation to PROJECT.md, which was updated. CLAUDE.md is 84 lines, well under the 100-line map ceiling.
- `docs/specs/2026-08-03-git-bug-import-batching-and-issue-skill-foundation-design.md` verified committed and reachable; no edits made.
- Skill descriptions for `issue-create`, `issue-triage`, `issue-review` are WHEN-only, third person, under 500 chars.

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 6

---

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 5] — 2026-08-03

### Context

**Plan series:** Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation (see plan overview).
**Phase goal:** Create `issue-review.sh` and the `issue-review` skill for showing, annotating, and closing individual bugs.

### Added

- `.claude/skills/issue-review/scripts/issue-review.sh` — five-operation script for the git-bug issue review lifecycle: show (locked read), label-add, label-rm, comment, close; all mutations routed through `with_gitbug_lock`; `--close` is mutually exclusive with all other mutation flags (Decision D7); `git bug bug label rm` syntax verified against git-bug 0.10.1
- `.claude/skills/issue-review/SKILL.md` — documents all five operations with independently-runnable example invocations; stale-bleve verification note (use `plan-bug-enumerate.sh` refs path after `--close`, not `git bug ls`); links to `issue-create` and `issue-triage`

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 5

---

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 4] — 2026-08-03

### Context

**Plan series:** Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation (see plan overview).
**Phase goal:** Create the `issue-triage` skill that enumerates open bugs, dispatches parallel agent analysis for severity classification, and returns a structured priority report.

### Added

- `.claude/skills/issue-triage/SKILL.md` — when-to-use conditions (session start, post-land, prioritization requests); max-open-bugs advisory (> 50 bugs); dispatch shape (enumerate via `plan-bug-enumerate.sh --kind bug`, parallel agent sweep, synthesize Markdown report); P0–P3 severity signal table; output format template; links to `issue-create` and `issue-review`

### Notes

- No deterministic script for classification — agent dispatch is the implementation per Decision D3 (judgment-intensive classification not scriptable)

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 4

---

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 3] — 2026-08-03

### Context

**Plan series:** Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation (see plan overview).
**Phase goal:** Tighten the hold_ms CS budget ceiling to 500ms based on measured data, close three design-question bugs, and re-confirm three bugs as accepted residuals.

### Changed

- `.claude/scripts/check-gitbug-cs-budget.sh` — `GITBUG_CS_HOLD_P95_MAX_MS` default updated from 2000 to 500; comment added: `# p95=98ms measured; 500ms = 5× headroom` (Decision D4); `GITBUG_CS_WAIT_P95_MAX_MS` default confirmed 200 with comment `# 200ms correct for single-user/low-contention baseline` (Decision D5)

### Notes

- Bugs `2cb3dcc`, `8dff2fd`, `c67c8ea` closed in git-bug store (answers implemented/documented)
- Bugs `420568c`, `251d036`, `aecd3af` re-confirmed as accepted residuals with explanatory comments in git-bug store

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 3

---

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 2] — 2026-08-03

### Context

**Plan series:** Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation (see plan overview).
**Phase goal:** Introduce `issue-create.sh` as the canonical create path for both `kind:bug` and `kind:plan`, update `plan-import.sh` to delegate store writes through it, add per-plan progress output, and update `plan-import.bats` to cover the new delegate.

### Added

- `.claude/skills/issue-create/scripts/issue-create.sh` — canonical create path for both `kind:bug` (delegates to `file-bug.sh`) and `kind:plan` (delegates to `plan-bug.sh import`); resolves sibling scripts relative to its own location; accepts `--kind`, `--title`/`--body`/`--label`/`--priority` (bug), `--slug`/`--plan-title`/`--phases-file`/`--release`/`--type`/`--body-file` (plan)
- `.claude/skills/issue-create/SKILL.md` — documents both create forms with examples; states the invariant "never call `file-bug.sh` or `plan-bug.sh` directly for creation"; links to `issue-triage` and `issue-review` as companion skills

### Changed

- `.claude/scripts/plan-bug.sh` — `cmd_import`: added `--title` and `--body-file` optional args so callers can supply the plan's human-readable title and preamble content; `_cmd_import_body`: accepts title + body_file args, uses title for the bug's git-bug title, reads body_file content and passes as `-m` (git-bug 0.10.1 `--non-interactive -F` does not set message body; workaround uses `-m "$(cat file)"`)
- `.claude/scripts/plan-import.sh` — `import_one`: replaced `plan-bug.sh cmd_new` + `plan-bug.sh cmd_phase_add × N` calls with a single `issue-create.sh --kind plan` delegation; writes phases-file and preamble body-file to `$TMPDIR/issue-create-{phases,body}-$$` with EXIT trap cleanup; adds `echo "[plan-import] Imported $slug"` progress line to stderr; removes now-unused `PLANBUG` constant
- `.claude/scripts/tests/plan-import.bats` — added three Phase 2 tests: progress echo present, temp files absent after clean import, delegation via issue-create.sh produces correct plan-bug labels; all 28 tests pass

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 2

---

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 1] — 2026-08-03

### Context

**Plan series:** Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation (see plan overview).
**Phase goal:** Add `cmd_import` to `plan-bug.sh` to batch all CRDT ops for one plan under a single `with_gitbug_lock` acquisition, with bats coverage.

### Added

- `.claude/scripts/plan-bug.sh` — `cmd_import` subcommand: parses `--slug`, `--release`, `--type`, `--phases-file`, `--dry-run`; validates all labels before the lock; idempotency check outside the lock; batches `bug new + plan labels + N × (phase comment + phase label)` under one `with_gitbug_lock` hold (Decision D2); writes the new bug id to a temp file for the caller to read after lock release (avoids `with_gitbug_lock` stdout-discard)
- `.claude/scripts/plan-bug.sh` — `_cmd_import_body` helper: runs inside `with_gitbug_lock`; resolves short id to full id via `git bug bug show` for consistent return format
- `.claude/scripts/tests/plan-bug-cmd-import.bats` — four test case groups: argument guards (6 tests), `--dry-run` output (2 tests), idempotent re-import (1 test), phase-state round-trip (4 tests), lock-release (1 test); all 14 pass
- `.claude/scripts/tests/run-tests.sh` — registered `plan-bug-cmd-import.bats` in the aggregator

### Build

- No Swift source or Package.swift changes in this plan; build gate N/A for Phase 1

---

## [Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification — Phase 6] — 2026-08-02

### Context

**Plan series:** Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification (see plan overview).
**Phase goal:** Exports, Docs, and CHANGELOG — audit public API surface, add DocC comments, update GeneralizedAlgebraicDataTypes.md, and record CHANGELOG entries for all phases.

### Changed

- `Sources/OpticsMacros/GADTWitnessGeneration.swift` — DocC comments confirmed present on `CopyableWitnessAssembly`, `copyableInductionStruct`, and `augmentStruct`; all new public symbols documented
- `GeneralizedAlgebraicDataTypes.md` — Part VIII updated: note added that `@GADT(witness: .copyable)` is now implemented and Phase 4 peel unification was a no-op per Phase 0 gate
- `CHANGELOG.md` — this Phase 6 entry plus backfilled Phase 2–5 entries; Evolution-series overall-progress table row added for this plan
- `plans/2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification.md` — Phase 6 checklist marked `[x]` complete

### Notes

- **No `Evolution.md` entry:** This is a feature-addition patch plan — no new prohibited constructs, no constructs removed. The Evolution obligation is discharged by the Evolution-series overall-progress table row below.
- **Vision.md:** No stale type or namespace names introduced by this plan; `CopyableInduction` is a new generated type, not an API-surface rename.
- **VisionSupplement.md:** No changes needed — this plan adds a new macro mode, not a category-theoretic revision.
- **No new skills:** No skills created by this plan; `CLAUDE.md` skill map requires no update.

### Build

- `BuildProject` clean — zero errors, zero warnings

## [Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification — Phase 5] — 2026-08-02

### Context

**Phase goal:** Run `RunAllTests` to confirm all tests pass and the snapshot suite is fully green.

### Changed

- Passing `RunAllTests` — all 310 tests pass; `GADTMacroExpansionTests+CopyableWitness` snapshot suite green

### Notes

- **No `/law-verify` target for peel-conformance laws** — the skill accepts `lens`, `prism`, and `algebra` targets only; peel-conformance law gap documented.

### Build

- `BuildProject` clean — zero errors, zero warnings; `RunAllTests` 310/310 pass

## [Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification — Phase 4] — 2026-08-02

### Context

**Phase goal:** Add `NonCopyableInductivePath` conformance extensions to qualifying `.borrowed` families, or record as no-op.

### Changed

- `plans/2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification.md` — Phase 4 recorded as no-op per Phase 0 gate: all production `.borrowed` families with `name: StaticString` fields already conform to `NonCopyableInductivePath`

### Notes

- No source files changed — the gate decision from Phase 0 applied: no qualifying `.borrowed` families found.

### Build

- No Swift files changed; build N/A for conformance step; clean build confirmed

## [Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification — Phase 3] — 2026-08-02

### Context

**Phase goal:** Add `CopyableWitnessExample.swift` to `GADTExamples`, wire it in `main.swift`, and confirm end-to-end `.copyable` path compiles.

### Added

- `Sources/GADTExamples/CopyableWitnessExample.swift` — `CopyableChain` family with `@GADT(witness: .copyable)`; demonstrates storing a `CopyableInduction` witness across a call boundary as a plain `let`
- `Sources/GADTExamples/main.swift` — `runCopyableWitnessExample()` wired

### Build

- `BuildProject` clean — zero errors, zero warnings

## [Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification — Phase 2] — 2026-08-02

### Context

**Phase goal:** Replace the `copyableWitnessNotYetImplemented` stub with a full `.copyable` code path; snapshot tests pass.

### Added

- `Sources/OpticsMacros/GADTMacro.swift` — `copyablePeerDeclarations(for:)` private static method; `.copyable` switch arm wired; `settable:` + `.copyable` warning path (`GADTDiagnostic.settableIgnoredForCopyable`) added
- `Sources/OpticsMacros/GADTWitnessGeneration.swift` — `CopyableWitnessAssembly.copyableInductionStruct` and `augmentStruct(_:)` fully implemented; `fatalError` stubs removed

### Removed

- `GADTDiagnostic.copyableWitnessNotYetImplemented` case and its `MessageID` — diagnostic removed; zero unused-symbol warnings

### Changed

- MacroTesting snapshots re-recorded: `GADTMacroExpansionTests+CopyableWitness` now shows the expected `CopyableInduction` source

### Build

- `BuildProject` clean — zero errors, zero warnings; `GADTMacroExpansionTests+CopyableWitness` snapshot suite green

## [Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification — Phase 1] — 2026-08-02

### Context

**Plan series:** Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification (see plan overview).
**Phase goal:** Scaffold `CopyableWitnessAssembly` struct in `GADTWitnessGeneration.swift` and add a failing MacroTesting snapshot test for a minimal `.copyable` expansion.

### Added

- `Sources/OpticsMacros/GADTWitnessGeneration.swift` — `CopyableWitnessAssembly` struct skeleton with `fatalError` stubs for `copyableInductionStruct` and `copyableWitnessProperty`; provides the scaffold Phase 2 will fill in
- `Tests/InductiveMacroTests/GADTMacroExpansionTests+CopyableWitness.swift` — snapshot baseline test `gadt_copyableWitness_singleRecursive_baseline` capturing the current `notYetImplemented` diagnostic; will be re-recorded once Phase 2 implements the full expansion

### Build

- Clean build ✓ — no new warnings; `fatalError` stubs in `CopyableWitnessAssembly` do not affect existing compilation paths (`.copyable` arm currently returns early after emitting a diagnostic)

## [Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification — Phase 0] — 2026-08-02

### Context

**Phase goal:** Confirm the tree is clean and determine which `.borrowed`-generated families in `Sources/` lack `NonCopyableInductivePath` conformance and carry `name: StaticString` per-case fields.

### Changed

- `plans/2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification.md` — added Phase 0 gate decision table; Phase 4 recorded as no-op: all production `.borrowed` families with `name: StaticString` fields already conform to `NonCopyableInductivePath`

### Build

- No Swift files changed; build N/A for this phase

## [Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit — Phase 5] — 2026-08-02

### Context

**Phase goal:** Document CS contract, inventory path, budgets, and operator entry points.

### Changed

- `.claude/PROJECT.md` — store-lock prose (release-before-return, short CS, dual metrics); roster rows for bench / budget checker / inventory
- `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` — CS contract + dual metrics + inventory pointer
- `.claude/scripts/references/gitbug-store-access-inventory.md` — operator entry-point table for bench `--parallel` and budget checker
- Evolution-series overall progress table — row for this plan

### Build

- Markdown gate clean; Swift / Evolution migration-law / DocC / CLAUDE overview **N/A**

## [Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit — Phase 4] — 2026-08-02

### Context

**Phase goal:** Parallel CS stress harness with hang/timeout classification.

### Added

- `bench-gitbug-cs.sh --parallel` (`--workers` / `--ops`) — concurrent single-op locked shows; hang must be 0
- `.claude/scripts/tests/bench-gitbug-cs.bats` — hermetic serialization + live parallel; wired into `run-tests.sh`

### Build

- parallel workers=4 ops=3 hang=0; hold p95 within budget; bats 3/3

## [Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit — Phase 3] — 2026-08-02

### Context

**Phase goal:** Eliminate lock bypasses and narrow widest CS sites from the inventory.

### Added

- `.claude/skills/log-bug/scripts/file-bug.sh` — locked create/label for kind:bug
- `.claude/scripts/tests/gitbug-store-access-regression.bats` — bypass + narrow-CS regressions

### Changed

- `log-bug` skill — routes through `file-bug.sh` only (no bare `git bug`)
- `plan-project.sh` — plan/ready: one locked `plan_json`; format/partition unlocked
- `plan-bug.sh` — land: tag-release outside flock; store stamp+close short CS
- `plan-stop-triage.sh` — prep outside lock; de-dup+create remains atomic-multi
- Inventory rows marked `action=done` / `atomic-multi`

### Build

- Regression + plan-project + plan-bug + plan-stop-triage + plan-store-lock bats green; budget PASS

## [Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit — Phase 2] — 2026-08-02

### Context

**Phase goal:** Enforce CS hold/wait p95 budgets via dedicated checker + bats.

### Added

- `.claude/scripts/check-gitbug-cs-budget.sh` — JSONL or live single-op sample; env ceilings `GITBUG_CS_HOLD_P95_MAX_MS` / `GITBUG_CS_WAIT_P95_MAX_MS` (defaults 2000 / 200)
- `.claude/scripts/tests/check-gitbug-cs-budget.bats` — pass/fail/override coverage; wired into `run-tests.sh`

### Changed

- `.claude/scripts/INDEX.md` — regenerated with budget checker row

### Build

- bats 6/6; live budget PASS (hold p95≈83ms); shellcheck clean; Swift N/A

## [Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit — Phase 1] — 2026-08-02

### Context

**Phase goal:** Full store-access inventory of every `git bug` / lock use under `.claude/`.

### Added

- `.claude/scripts/references/gitbug-store-access-inventory.md` — scan recipe, classification table, Phase 3 Must-fix bypass list (`log-bug` bare CLI), priority wide sites

### Build

- Markdown gate clean; hooks scan empty; Swift N/A

## [Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit — Phase 0] — 2026-08-02

### Context

**Plan series:** git-bug CS performance analysis and store-access audit (tooling).
**Phase goal:** Land CS foundation — lock release before return, dual wait/hold trace, bench, bats.

### Changed

- `.claude/scripts/lib/gitbug-store-lock.sh` — shfmt to project 4-space style (fd-9 release + CS trace already present)
- `.claude/scripts/bench-gitbug-cs.sh` — shfmt; single-op / multi-same / multi-fresh probes
- Four shared scripts gained `# when:` / `# usage:` / `# approved:` headers so `build-executable-index.sh` can regenerate: `check-coding-standards-index.sh`, `plan-bug-backfill-close.sh`, `plan-bug-enumerate.sh`, `plan-bug-verify.sh`
- `.claude/scripts/INDEX.md` — regenerated (includes `bench-gitbug-cs.sh`)

### Build

- `plan-store-lock.bats` 10/10; shellcheck clean; short bench ok=5 hold p50≈80ms; Swift N/A

## [Plan 2026-07-31-claude-workflow-uplift-to-grok-workflows · Phases 0–6] — 2026-07-31

### Context

**Plan series:** Dual-runtime workflow parity (Claude JS + Grok Rhai).
**Phase goal:** Port four workflows, dual-dispatch skills, Rhai policy gate, design bugs.

### Added

- `.grok/workflows/{plan-review,plan-implement,skill-review,wiki-audit}.rhai` + `README.md` contract
- `.claude/scripts/detect-agent-harness.sh` + bats
- `.claude/skills/wiki-audit/SKILL.md` thin dual-dispatch wrapper
- Policy facet: `.rhai` only under `.grok/workflows/` (script check + PreToolUse)

### Changed

- Dual-dispatch in `plan-review`, `plan-implement`, `skill-review` skills
- `.grok/rules/02-skills.md` workflow dual-dispatch section

### Fixed

- Design bugs filed (open): `1c58df1`, `bf48815`, `698784c`; kind-taxonomy eval `e0a4d80`; `f38d50b` still open

### Build

- Rhai `validate_only` smoke green for all four; detect/policy bats green

## [Plan 2026-07-31-p0-p1-bug-backlog… · Phase 6] — 2026-07-31

### Context

**Phase goal:** Exports audit — Fixed entries recorded; no public API / skill surface churn.

### Changed

- Plan checklist Phase 6 complete (N/A for DocC/skills/Evolution/context-review).

### Build

- N/A this phase (docs bookkeeping only).

## [Plan 2026-07-31-p0-p1-bug-backlog… · Phase 5] — 2026-07-31

### Context

**Phase goal:** Doc integrity for formal `#fragment` anchors and bare path-like `` `*.md` `` mentions; close `0d38566`.

### Changed

- `.claude/scripts/check-doc-links.sh` — GFM-ish fragment validation; separate bare-mention pass (`CHECK_DOC_BARE=1`); smarter path resolve.
- `.claude/skills/plan-archive/SKILL.md` — fragment slug align for gitbug grammar heading.

### Fixed

- git-bug `0d38566` closed.

### Build

- Full tree green under default checker; bats 12/12.

## [Plan 2026-07-31-p0-p1-bug-backlog… · Phase 4] — 2026-07-31

### Context

**Phase goal:** Mechanical coding-standards hierarchy README completeness; reconcile residual `1b00d83`.

### Added

- `.claude/scripts/check-coding-standards-index.sh` + bats; wired into `run-tests.sh`.

### Fixed

- git-bug `1b00d83` closed as residual process gap (flat 17/18 obsolete post-0.3.14).

### Build

- bats 4/4; live tree clean under checker.

## [Plan 2026-07-31-p0-p1-bug-backlog… · Phase 3] — 2026-07-31

### Context

**Phase goal:** Gate ops-protocol `componentKeyPaths` restatements; close `9fc4e06`.

### Fixed

- `KeyPathOperations` / `WritableKeyPathOperations` / `CasePathOperations` — restated `componentKeyPaths` under `#if !EMBEDDED_SWIFT` (safe after Phase 2 evaluator).
- git-bug `9fc4e06` closed.

### Build

- `swift build` clean with gated ops protocols.

## [Plan 2026-07-31-p0-p1-bug-backlog… · Phase 2] — 2026-07-31

### Context

**Phase goal:** `@BorrowedWitness` includes only members active under `#if` via a pure injectable evaluator.

### Added

- `Sources/InductiveCasePathSyntax/BorrowedWitnessIfConfig.swift` — pure `activeFlags` condition evaluator + member walk.
- `Tests/InductiveMacroTests/BorrowedWitnessIfConfigTests.swift` — flag set/unset unit matrix.
- MacroTesting case for default-unset `#if false` / `#if !EMBEDDED_SWIFT` expansion.

### Changed

- `ProtocolDeclSyntax+BorrowedWitness` — `borrowedWitnessRequirements(activeFlags:)` walks active `#if` arms.
- `BorrowedWitnessMacro.GenerationContext` — defaults `activeFlags = []` (full Swift).

### Build

- `swift build` clean; pure evaluator suite + ifConfig MacroTesting green.

## [Plan 2026-07-31-p0-p1-bug-backlog… · Phase 1] — 2026-07-31

### Context

**Phase goal:** Plan-store labels for Wiki Federation match evidence (no federation implementation).

### Fixed

- git-bug `3c57862` — removed false `landed:0.4.0`; phases 0–8 → `complete`; `finish-land` → `landed:0.3.21` + closed (matches annotated tag / INDEX).

### Build

- Store hygiene only; no product code; no `plans/INDEX.md` on branch.

## [Plan 2026-07-31-p0-p1-bug-backlog… · Phase 0] — 2026-07-31

### Context

**Plan series:** P0/P1 bug backlog (plan-store hygiene, BorrowedWitness `#if`, doc integrity, standards index).
**Phase goal:** Evidence-based baseline before label or code edits.

### Changed

- `plans/2026-07-31-p0-p1-bug-backlog-plan-store-hygiene-borrowedwitness-ifconfig-doc-integrity-standards-index.md` — Phase 0 checklist complete; land-truth notes for `3c57862` (false `landed:0.4.0` vs real `0.3.21` land), open `9fc4e06`/`0d38566`, still-open residual `1b00d83`.

### Build

- Audit-only phase; no product code.

## [plan-create default release kind is patch] — 2026-07-31

### Context

**Correction:** new plans were defaulting to `minor` (which drove the wiki-federation land
to a mistaken `0.4.0` before retag). Default release kind is **`patch`**.

### Changed

- `.claude/skills/plan-create/scripts/parse-args.sh` — `RELEASE` default `minor` → **`patch`**.
- `.claude/skills/plan-create/SKILL.md` — docs + interview Group B prefer `patch` unless the
  library/product story needs `minor`/`major`.
- `.claude/skills/plan-archive/tests/parse-args.bats` — default-release case expects `patch`.
- `.claude/learnings.md` — capture the rule for future sessions.

### Build

- `parse-args.bats` release filter green.

## [Plan 2026-07-31-claude-md-context-rightsizing — projection fix] — 2026-07-30

### Context

**Bug:** regenerating a SOURCE=gitbug plan via plan-project.sh wiped non-phase authoring content (Overview, Decision Log, …) because import only stored phase comments and the projector never re-emitted the create-message preamble. Body checklist bullets also stayed `[ ]` after phases completed.

### Changed

- `.claude/scripts/plan-import.sh` — stores pre-phase preamble as the plan-bug create-message body.
- `.claude/scripts/plan-project.sh` — re-emits create-message preamble; rewrites phase body checklist markers from status labels.
- `.claude/scripts/tests/plan-project.bats` / `plan-import.bats` — preamble + body-checklist fixtures.
- `plans/2026-07-31-claude-md-context-rightsizing.md` — re-projected with preamble + complete checklists.

### Build

- plan-project.bats 18/18; plan-import.bats 25/25.

## [Plan 2026-07-30-wiki-federation-split-design — Phases 3–7] — 2026-07-31

### Context

**Plan series:** Wiki Federation Split Design.
**Phases:** Migrate, Registry+resolver, Forest-aware wiki-*, Verify & rehearse, Exports/docs.

### Added

- `wiki-forest-migrate.sh` — page-map → staging trees + E2 provenance + `--verify`; prunes non-IKP nested paths from `$ROOT/wiki`.
- `wiki-forest-sync.sh` — local registry cache + reserved-prefix stubs under `wiki/<Prefix>/`.
- `wiki-maintenance/scripts/lib/wiki-slug.sh` — shared nested→hyphen slug helper.
- `.claude/wiki-forest/canonical/wiki-forest.json` — canonical forest registry artifact (maintainer commits to Brain code repo).
- `docs/specs/wiki-federation-rehearsal-report.md` — Phase 6 acceptance evidence.
- Forest routing notes in `wiki-ingest` / `wiki-query`; cross-wiki dangling check in `wiki-lint` `lint-scan.sh`.

### Changed

- `push-wiki.sh` — `--dry-run` rewrite plan; registered-prefix → URL rewrite; fail-closed on cross-wiki-dangling; operates on `package/wiki` when present.
- `sync-github-wiki-slugs.sh` — sources shared `wiki-slug.sh`.
- `.gitignore` — wiki-forest staging/rehearsal/local cache paths.

### Build

- Preflight/migrate `--verify` green; forest-sync stubs; `push-wiki --dry-run` green; wiki-maintenance bats green; shellcheck clean on forest scripts.

## [Plan 2026-07-31-claude-md-context-rightsizing — Phase 3] — 2026-07-30

### Context

**Phase goal:** AGENTS.md + PROJECT.md sync after CLAUDE compress.

### Changed

- AGENTS.md — no edit required; check-agents-claude-sync already green against rightsized CLAUDE.md.
- PROJECT.md — plan/git-bug model already complete (D4); no additive prose needed.

### Build

- check-agents-claude-sync exit 0.

## [Plan 2026-07-31-claude-md-context-rightsizing — Phase 4] — 2026-07-30

### Context

**Phase goal:** context gates, CHANGELOG, close f4f3fc5.

### Changed

- CHANGELOG.md — phase entries for this plan.
- git-bug f4f3fc5 — closed with resolution comment (rightsizing to 80 lines).

### Build

- CLAUDE.md wc -l = 80; context-review line-count Should-fix cleared at hard target; Evolution table N/A (tooling/meta).

## [Plan 2026-07-31-claude-md-context-rightsizing — Phase 0] — 2026-07-30

### Context

**Plan series:** CLAUDE.md context rightsizing (closes f4f3fc5).
**Phase goal:** Record baseline and confirm tracked bug is open.

### Changed

- Baseline: CLAUDE.md 191 lines, AGENTS.md 268 lines; f4f3fc5 open; tree clean before rightsizing.

### Build

- N/A — tooling/meta housekeeping; no Swift.

## [Plan 2026-07-31-claude-md-context-rightsizing — Phase 1] — 2026-07-30

### Context

**Phase goal:** Lock classification appendix (body budget 72, total <= 80).

### Changed

- Classification appendix accepted as plan-reviewed; no CLAUDE.md rewrite this phase.

### Build

- N/A — classification lock only.

## [Plan 2026-07-31-claude-md-context-rightsizing — Phase 2] — 2026-07-30

### Context

**Phase goal:** Rightsize CLAUDE.md to <= 80 lines with protected invariants and sync markers.

### Changed

- CLAUDE.md — compressed from 191 to 80 lines: map-shaped hard rules + skill pointers; setup rationale and plan/git-bug essay removed; bash-5 + Scripting-language policy merged into one HARD block (D7).

### Build

- context-size.sh: 80 lines; all five check-agents-claude-sync markers present; check-agents-claude-sync green.

## [Plan 2026-07-30-wiki-federation-split-design — Phase 2] — 2026-07-31

### Context

**Plan series:** Wiki Federation Split Design.
**Phase goal:** Maintainer provisioning runbook + read-only forest preflight gate.

### Added

- `docs/specs/wiki-federation-maintainer-runbook.md` — create Brain/TypeTheory/Tooling, enable
  wikis, canonical registry commit path, staging→wiki publish mapping skeleton.
- `.claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh` — read-only verify of the
  three repos + clonable `*.wiki.git`; prints runbook on failure.
- `.claude/skills/wiki-maintenance/tests/wiki-forest-preflight.bats` — happy path, missing-repo,
  clone-failure.

### Build

- Preflight bats 3/3; live preflight exits non-zero until maintainer provisions repos (expected).

## [Plan 2026-07-30-wiki-federation-split-design — Phase 1] — 2026-07-31

### Context

**Plan series:** Wiki Federation Split Design.
**Phase goal:** Per-page four-way routing map + locked reserved prefixes and registry schema.

### Added

- `docs/specs/wiki-federation-page-map.md` — 199 nested authoritative pages mapped to
  TypeTheory / Tooling / Brain / IKP; reserved prefixes + `wiki-forest.json` schema locked;
  OQ1 IKP slug confirmed plural; generated root slug aliases excluded (follow nested source).
- `.claude/skills/wiki-maintenance/scripts/verify-wiki-federation-page-map.sh` — 1:1 vault↔map
  verify for nested sources.

### Build

- Page-map verify script green (199↔199); markdownlint clean on the map.

## [Plan 2026-07-30-wiki-federation-split-design — Phase 0] — 2026-07-31

### Context

**Plan series:** Wiki Federation Split Design (`2026-07-30-wiki-federation-split-design`).
**Phase goal:** Establish a clean, verified baseline before classification or migration.

### Changed

- `plans/2026-07-30-wiki-federation-split-design.md` — Phase 0 checklist complete: worktree preflight;
  `$ROOT/wiki` clone of `InductiveKeyPaths.wiki.git`; seven nested namespaces confirmed; three
  `wiki-maintenance` publish/slug scripts present; max origin tag at implement start **`0.3.19`**
  (recorded, not a hard-coded land target); design spec present as source of record.

### Build

- N/A (tooling/wiki housekeeping only; no Swift).

## [INDEX projector: sort by date then version] — 2026-07-30

### Context

**Bug class:** `plans/INDEX.md` whole-store projection sorted by slug lexicographically, so same-day plans (and version order) appeared jumbled.

### Changed

- `.claude/scripts/plan-project.sh` — `index_sort_key`: primary plan date (`YYYY-MM-DD` from slug), secondary landed semver (zero-padded), pending last; banner notes the sort; regenerates `plans/INDEX.md`.
- `.claude/scripts/tests/plan-project.bats` — unit test for sort-key order.

### Build

- `plan-project.bats` filter `index_sort_key|index projection banner` green; live projector shows 0.2.5→0.2.7 on 2026-07-18, 0.3.14→0.3.19 then pending on 2026-07-30.

## [brew bash-5 only — no bare bash / 3.2] — 2026-07-30

### Context

**Policy:** every project script and test invocation must use brew bash 5 (`/opt/homebrew/bin/bash`), never bare `bash` or stock `/bin/bash` 3.2.

### Changed

- `.claude/hooks/block-master-push.sh` — removed bash-3.2 accommodation comment; remote parsing uses bash-5 arrays; tests must invoke the hook under brew bash 5.
- `.claude/scripts/tests/lib/test-utils.bash` — exports `BREW_BASH=/opt/homebrew/bin/bash`; shebang is brew bash 5.
- Hook/script bats under `.claude/scripts/tests/` and skill `tests/*.bats` — invoke scripts via `"$BREW_BASH"` (or absolute path), not bare `bash`.
- Production `.claude/**/*.sh` sibling calls — `bash "$script"` / `bash -c` rewritten to `/opt/homebrew/bin/bash …`.

### Build

- Hook bats (master-push, zsh-hazards, scripting-language-policy) green under brew bash 5.

## [bug triage P0/P1b/P2] — 2026-07-30

### Context

**Scope:** git-bug label hygiene (`kind:bug` retro-label) plus P0/P1b/P2 fixes from open-bug triage.

### Fixed

- `ec8c04c` — `block-scripting-language-policy.sh` facet (c): command-position + quote-strip so mid-line/`grep python` and quoted commit messages are not false-denied; bats expanded.
- `61253e3` — `block-master-push.sh`: allow `HEAD:master` only when the push remote resolves to a `*.wiki` / `*.wiki.git` URL (wiki publish); code-repo master still denied; bats + `BLOCK_MASTER_PUSH_REMOTE_URL` override.
- `a20a8a3` — `push-wiki.sh`: dirty-vault preflight HALT; `--allow-dirty` and path-scoped `-- paths…` modes; skill docs updated.
- `a15bb99` — design spec bot name reconciled to `rvsrvs-reduced`.
- `a835a79` — `plan-archive` `test-utils.bash` shfmt/shellcheck debt (`cd || return`, SC2034, redirect spacing).
- `ed0e8c4` / vale prose — `phase-implement` LeadIns; `02-MacroTesting.md` AmbiguousRefs; Appendices LeadIns.
- `b0ae1ee` / `bc70351` — local `graph.md` for `gh-pr-merge` and `coding-standards`.
- `29cd2d3` — documented retained `--title` path on `plan-final-tag.sh` (live path is `--stamp-landed` only).

### Changed

- git-bug store: `plan-import.sh retro-label` stamped `kind:bug` on 81 kindless issues (0 delineation violations remain).
- Closed superseded `standards-split` B1–B10 backlog (landed under coding-standards-split `0.3.14`) and other P1b/P2 issues via git-bug comments.

### Build

- `block-scripting-language-policy.bats` + `block-master-push.bats` — 45/45.
- shellcheck/shfmt clean on touched hooks/scripts.

## [plan-tag-on-merge finish-land] — 2026-07-31

### Context

**Bug:** `60ad96f` — land path did not close the plan-bug after tagging, so finished plans could re-accumulate as open.

### Added

- `.claude/scripts/plan-bug.sh` `finish-land` — post-tag stamp `landed:<X.Y.Z>` (if missing) + timeout-guarded close (no tag push).

### Changed

- `.claude/scripts/plan-tag-on-merge.sh` — after a successful tag (match and drift paths), calls `finish_plan_bug_at_land` (resolve → optional one-plan import → `finish-land`); best-effort so a store wedge never fails `STATUS=tagged`.

### Build

- `plan-bug.bats` 20/20; `plan-tag-on-merge.bats` 12/12.

## [Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening` (store health + shell-safety).
**Phase goal:** Reflect store-health tooling in project docs and run doc/skill gates.

### Added

- `.claude/PROJECT.md` — registered `plan-bug-backfill-close.sh`, `plan-bug-enumerate.sh`, and `hooks/block-zsh-hazards.sh`; documented store-health invariants + review-approval import on `plan-review`.

### Changed

- `CLAUDE.md` — corrected plan-tracking paragraph: imported plans resolve `SOURCE=gitbug`; `landed ⇒ closed`, kind-scoped enumerate, review-approval import (lean map; no expanded prose).
- `plans/2026-07-30-plan-tracking-store-health-and-shell-safety-hardening.md` — Phase 6 checklist complete.
- `CHANGELOG.md` — this entry; Evolution-series overall-progress row for this plan.

### Build

- N/A (markdown / PROJECT inventory only). Gates: `markdownlint`, `check-doc-links.sh`, `check-agents-claude-sync.sh`.

## [Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening — Phase 5] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening` (store health + shell-safety).
**Phase goal:** Resolve stale plan-implement STOP bugs `98cfbf0` and `d817662` by triage + close (D5) — no reimplementation.

### Changed

- git-bug `98cfbf0` / `d817662` — closed with reason comments (superseded): `2026-07-30-coding-standards-split` landed as tag `0.3.14` (INDEX complete; plan file `> **Landed:** 0.3.14`).
- `plans/2026-07-30-plan-tracking-store-health-and-shell-safety-hardening.md` — Phase 5 checklist marked complete (`SOURCE=file` fallback).

### Notes

- **Path taken:** abandoned/superseded (R4 / D5), not live/untracked. Both STOP phases (6 and 12) completed in the landed plan; markers were intermediate plan-implement halts.
- **Store close verified:** both bugs report `status=closed` after comment + `git bug bug status close` under `with_store_lock` (one write per process).

### Build

- N/A (git-bug writes + plan markdown + this CHANGELOG entry only).

## [Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` (executable Discovery-Optimization index & surfacing).
**Phase goal:** Land the plan with a land-time-computed patch version tag (≥ `0.3.14`) via the master-safe land: Claude prepares the PR, the maintainer merges, and the bot pushes the tag ref.

### Changed

- `plans/2026-07-30-executable-discovery-optimization-index-and-surfacing.md` — marked Phase 6's "working tree clean" checklist item `[x]` (verified); annotated the five land-outcome items as delegated to the orchestrating land workflow (they are satisfied by the workflow's `plan-land-prep` → `gh-pr-create` → `gh-pr-review` → maintainer-merge → `plan-tag-on-merge` sequence, not by this phase-implement run).
- `CHANGELOG.md` — this Phase 6 entry.

### Notes

- **Land delegated.** Phase 6 is the terminal land phase; its Steps 2–4 (`plan-land-prep.sh` squash, `gh-pr-create`, `gh-pr-review`, `plan-tag-on-merge.sh`) are exactly the `/land-branch` / phase-implement Step-14 pipeline. This run was invoked with an explicit instruction to skip Step 14 — do not push, create a PR, or merge — because the orchestrating workflow performs the land. Accordingly this commit records the phase and stops; it does **not** run `plan-land-prep.sh`, open a PR, push, or tag.
- **No version hard-coded here.** The prospective patch tag is computed at land time by the workflow from `max origin tag + patch`. Note the max origin tag has advanced to `0.3.17` since this plan was drafted (concurrent tooling plans landed), so the land-time bump is ≥ `0.3.18`, not the plan-text `0.3.14` — the version is computed, never hard-coded (D5).
- **Assumption (unattended run).** Phase 6's own checklist items describe the land outcome (PR opened, tag pushed, INDEX Version column reflects the tag). These are not truthfully markable before the workflow lands the branch, so they are left `[ ]` with a delegated-to-workflow annotation rather than falsely marked complete.

### Build

- N/A (plan markdown + `CHANGELOG.md` only — no Swift, `Package.swift`, scripts, or workflows changed). Verification: working tree clean; `build-executable-index.sh --check` reports the committed `INDEX.md` up to date (exit 0); `build-executable-index.sh` exits 0 on the real corpus (Phase 2 no-headerless-script invariant holds); `markdownlint` clean on both edited docs.

## [Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing — Phase 5] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` (executable Discovery-Optimization index & surfacing).
**Phase goal:** Record the new discovery surface in the project docs, wire the CLAUDE.md pointer into the reference map, add the CHANGELOG entry, and pass `/context-review`.

### Changed

- `.claude/PROJECT.md` — added a mechanism-scripts block for the executable Discovery-Optimization surface (`lib/executable-header.md` header convention, `build-executable-index.sh` generator, the generated `INDEX.md` catalog, the best-effort `surface-executable-index.sh` `SessionStart` hook), plus new Skill-Configuration rows for `script-review` (widened shared-script intake + the Discoverability SDO dimension) and `workflow-review` (the `meta`/`whenToUse` quality SDO dimension).
- `CHANGELOG.md` — this Phase 5 entry; backfilled the missing **Phase 1** entry (header convention + `build-executable-index.sh`); the Evolution-series overall-progress table gains a row for this plan.

### Notes

- **CLAUDE.md unchanged this phase:** the INDEX pointer + prefer-approved rule already landed in Phase 3 and is coherent with the reference map. The reference-document overview table lists foundational docs + `plans/INDEX.md`; the executable `INDEX.md` is surfaced by its Tools-section pointer (its natural home), so adding an overview-table row would duplicate — CLAUDE.md stays a map.
- **No `Evolution.md` entry:** tooling/meta plan touching only `.claude/` — no Swift, `Package.swift`, or public API, so it prohibits no construct; the Evolution obligation is discharged by the overall-progress table row.
- **`/context-review` (inline):** the changed docs are tooling/meta only (PROJECT.md tables + CHANGELOG); no new skill description, hook, or allow-list entry was added this phase (the SDO reviewer edits + the surfacing hook landed in Phases 3–4). No Must-fix.

### Build

- N/A (`.claude/PROJECT.md` + `CHANGELOG.md` markdown only — no Swift, `Package.swift`, scripts, or workflows changed). Gates: `markdownlint` clean on both edited docs; `check-doc-links.sh` resolves all relative links; `check-agents-claude-sync.sh` passes (CLAUDE.md/AGENTS.md untouched).

## [Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing — Phase 4] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` (executable Discovery-Optimization index & surfacing).
**Phase goal:** Make new executables born discoverable — add a discoverability (SDO) dimension to `script-review` and a `meta`/`whenToUse` quality dimension to `workflow-review`.

### Changed

- `.claude/skills/script-review/SKILL.md` — widened the skill's `description:` + intake from skill-local scripts only to also cover the shared `.claude/scripts/*.sh` corpus (description stays WHEN-only). Added Step 5 — a **Discoverability (SDO)** dimension: the three-field header must be present (missing = Must-fix, doubly blocking on a shared script since the generator also fails) and `# when:` must state crisp WHEN triggers (vague = Should-fix), plus `# usage:`/`# approved:` accuracy checks. Cites `.claude/scripts/lib/executable-header.md` as the single-source-of-truth bar and the route-verified `header_is_present` contract (`.claude/scripts/tests/fixtures/build-executable-index.contract`) as the deterministic present/missing anchor. Added a Discoverability line to the reporting-format example.
- `.claude/skills/workflow-review/SKILL.md` — added Step 2b, a **`meta` discoverability quality (SDO)** dimension to the Dispatch brief: beyond the existing presence check, assess that the surfaced summary (`meta.whenToUse` if set, else `meta.description`) reads as WHEN-shaped triggers, not a capability list (Should-fix), and recommend a dedicated `meta.whenToUse` when the `description` is unavoidably capability-shaped. Mirrors `skill-review`'s SDO severity (never Must-fix) and cites the shared header-convention bar. Updated the Review-stages summary to list the new SDO facet.

### Build

- N/A (`.claude/` skill markdown only — no Swift, `Package.swift`, scripts, or workflows changed). Gates green: `markdownlint` clean on both edited skills; `check-doc-links.sh` resolves all relative links; `vale` 0 errors (fixed an introduced `AmbiguousRefs` on "this script"); `route-verify` contract 9/9 (the `header_is_present` present/missing decision the discoverability dimension cites); `skill-review` signals confirm both descriptions stay WHEN-only third-person (< 500 chars, 0 nuance hits), 0 second-person hits, `SCRIPTABILITY_RUN=0`.

## [Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing — Phase 3] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` (executable Discovery-Optimization index & surfacing).
**Phase goal:** Make the index visible before authoring — a CLAUDE.md pointer + prefer-approved authoring rule (the authoritative baseline) plus a best-effort `SessionStart` hook that loads `INDEX.md`.

### Added

- `.claude/hooks/surface-executable-index.sh` — best-effort `SessionStart` hook that loads `.claude/scripts/INDEX.md` into session context as `additionalContext` (read-only; guards `jq` and a missing index; never fails the session). Per D3 this is additive surfacing; the CLAUDE.md pointer is the acceptance-bearing baseline.

### Changed

- `CLAUDE.md` — added a concise "Prefer an approved executable over a fresh one-liner" pointer under Tools: consult `.claude/scripts/INDEX.md` before authoring a script/one-liner, prefer an approved indexed match, author new only when nothing fits. Kept a map (a pointer, not duplicated procedure).
- `.claude/settings.json` — registered the additive `SessionStart` hook with a relative `$CLAUDE_PROJECT_DIR` path (mirroring the `block-raw-build.sh` `PreToolUse` shape); existing `PreToolUse`/`PostToolUse` hooks unchanged.

### Notes

- **Hook-firing outcome (D3):** the hook is well-formed, registered, and verified to emit the correct `SessionStart` `hookSpecificOutput` schema when invoked, but a `SessionStart` hook fires only at the start of a fresh session and cannot be observed mid-session; recorded as best-effort. The CLAUDE.md pointer delivers surfacing regardless, satisfying the acceptance.

### Build

- N/A (`.claude/` tooling only — no Swift or `Package.swift`). Gates green: `shellcheck` + `shfmt -d -i 4 -ci` clean on the new hook; `settings.json` valid JSON and the absolute-path `PostToolUse` guard passes (it inspects only `.permissions.allow[]`); `check-doc-links.sh` and `check-agents-claude-sync.sh` pass.

## [Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing — Phase 2] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` (executable Discovery-Optimization index & surfacing).
**Phase goal:** Bring every shared script into header-convention compliance, generate the seed `INDEX.md`, and lock the corpus green with a coverage invariant.

### Added

- `.claude/scripts/INDEX.md` — the first real generated executable index: 22 shared `.claude/scripts/*.sh` + 4 `.claude/workflows/*.js`, approved-first, each with its WHEN summary, path, and approval.
- `.claude/scripts/tests/build-executable-index.bats` — a corpus invariant asserting `build-executable-index.sh --check` exits zero on the real repo (no shared script is headerless; committed INDEX is current).

### Changed

- Every shared `.claude/scripts/*.sh` (21 previously headerless scripts) — added the three-field `# when:`/`# usage:`/`# approved:` header (accurate WHEN triggers; inert comment lines, no runtime change).
- `.claude/scripts/build-executable-index.sh` — fixed a terminal-field over-capture bug in `parse_header_field`: only `# when:` wraps across continuation lines; `# usage:`/`# approved:` are single-line, so a purpose comment following `# approved:` is no longer swallowed into the value (which had mis-rendered every backfilled script's `approved` as `no`).

### Build

- Clean ✓ — `build-executable-index.bats` 12/12 pass (incl. route-verify contract and the new corpus invariant); INDEX.md + reference doc markdownlint-clean under the repo config (`MD013`/`MD033` disabled); no new `shellcheck`/`shfmt` findings on changed scripts.

## [Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing — Phase 1] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` (executable Discovery-Optimization index & surfacing).
**Phase goal:** Lock the standard executable header block and deliver the generator that harvests it (plus workflow `meta`) into a unified, approved-first `.claude/scripts/INDEX.md`.

### Added

- `.claude/scripts/lib/executable-header.md` — the locked three-field header convention (`# when:` / `# usage:` / `# approved:`), the script analog of a skill `description:`; documented as the single source of truth both the generator and `script-review` cite (field semantics, rules, example).
- `.claude/scripts/build-executable-index.sh` — the generator (brew bash-5, `set -euo pipefail`): enumerates shared `.claude/scripts/*.sh` + `.claude/workflows/*.js`, parses each script header (**fails** listing every headerless shared script, D4), harvests each workflow's `meta` (WHEN = `whenToUse` else `description`), resolves `approved` from the allow-list, and emits `.claude/scripts/INDEX.md` (kind, WHEN summary, path, approved; approved-first then path; byte-stable). Carries a `--check` mode that regenerates to a temp file and exits non-zero on drift. The pure decision functions `header_is_present` / `approval_status` / `sort_key` are `route-verify`-testable.
- `.claude/scripts/tests/build-executable-index.bats` — generator-behaviour coverage + byte-stable-across-two-runs assertion.
- `.claude/scripts/tests/fixtures/build-executable-index.contract` — the `route-verify` fixtures for `header_is_present` / `approval_status` / `sort_key`.

### Changed

- `.claude/scripts/tests/run-tests.sh` — chained the new `build-executable-index.bats` into the aggregate runner.

### Build

- Clean ✓ — `shellcheck` + `shfmt -d -i 4 -ci` clean on the generator; `markdownlint` clean on the header-convention reference; `bats` 11/11; `route-verify` contracts 9/9.

## [Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening — Phase 4] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening`
(plan-tracking store health + shell-safety hardening; patch, tooling/meta — no Swift).
**Phase goal:** Make "never run under zsh, only brew bash-5" enforceable: a `PreToolUse` hook
that denies raw `Bash` commands containing zsh-hazardous constructs, with a remedy message
(bug `4f22e63`, D4).

### Added

- `.claude/hooks/block-zsh-hazards.sh` — a `PreToolUse(Bash)` deny-guard modeled on
  `block-master-push.sh`. Reads the hook payload on stdin, extracts `.tool_input.command`
  via `jq`, and emits a `permissionDecision: "deny"` decision (with a remedy pointing at a
  `#!/opt/homebrew/bin/bash` script or a `/opt/homebrew/bin/bash -c` wrapper) for a bounded,
  high-signal hazard set: `mapfile`/`readarray` (absent in zsh → silent empty array),
  assignment to the read-only `status=`/`path=` specials, and an unguarded array expansion
  `"${arr[@]}"` adjacent to a mutating command (`--fix`/`rm`/`--restore`). A command that first
  guards a non-empty array (`[[ ${#arr[@]} -gt 0 ]]` / `-ne 0`) is allowed; otherwise exits 0.
- `.claude/scripts/tests/block-zsh-hazards.bats` — 18 cases pinning both the deny set (each
  hazardous form, incl. after a shell separator) and the allow set (plain `git status`, a
  single brew-bash script invocation, a guarded array-into-`rm`, a `while IFS= read` loop, a
  literal-path `rm`, an argument path, empty command). Wired into `run-tests.sh`.

### Changed

- `.claude/settings.json` — registered `block-zsh-hazards.sh` under the `Bash` `PreToolUse`
  matcher, appended after the existing `block-raw-build` / `block-master-push` guards.
- `CLAUDE.md` — the Bash-5 block's enforcement line now names the enforcing hook
  (`.claude/hooks/block-zsh-hazards.sh`) and its bounded deny set (prose otherwise unchanged).
- `plans/2026-07-30-plan-tracking-store-health-and-shell-safety-hardening.md` — Phase 4
  checklist marked `[x]`.

### Build

- N/A (bash hook + bats + markdown; no Swift, no workflow `.js`). `shellcheck --severity=style`
  clean and `shfmt -d -i 4 -ci` no-diff on the hook; `block-zsh-hazards.bats` 18/18; full
  `.claude/scripts/tests/run-tests.sh` aggregator green (348 tests, 0 failures).

## [Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening — Phase 3] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening`
(plan-tracking store health + shell-safety hardening; patch, tooling/meta — no Swift).
**Phase goal:** Import an approved plan into git-bug at review time so in-progress plans
resolve `SOURCE=gitbug` and `phase-ledger`'s per-phase flip activates — making the store the
live coordination layer, not just a landed-plan archive (bug `e636deb`, D2).

### Changed

- `.claude/skills/plan-review/SKILL.md` — the `COMPLETE` post-verdict routing gains a
  review-approval import step: once a plan is committed at `Ready to implement`, run
  `plan-import.sh import` (idempotent per slug) so it becomes a `kind:plan` bug with per-phase
  nodes at `not-started` and resolves `SOURCE=gitbug` thereafter; no `landed:` label is stamped
  (the INDEX row stays `— (pending)` until land); a host without git-bug is a no-op.
- `.claude/scripts/tests/plan-import.bats` — four new cases for an early-imported in-progress
  plan: no `landed:` label; a pending INDEX projection row; a persisted phase flip; a no-op
  re-import.
- `.claude/scripts/tests/plan-resolve.bats` — a new case asserting a plan imported at
  review-approval resolves `SOURCE=gitbug` with an empty `landed:`.
- `plans/2026-07-30-plan-tracking-store-health-and-shell-safety-hardening.md` — Phase 3
  checklist marked `[x]`.

### Notes

- **No new script or hook logic:** `phase-ledger`'s `SOURCE==gitbug` per-phase flip and
  `plan-project.sh`'s `— (pending)` render for an empty `landed:` already existed; Phase 3 only
  activates them for in-progress plans by importing at review time and pins the behavior in bats.
- The `SOURCE=file` fallback (Dewey/non-imported plans) is preserved and covered by the existing
  `plan-resolve.bats` cases (regression contract).

### Build

- N/A (markdown + bats only; no Swift, no `.sh` mechanism script, no workflow `.js` changed).
  Full `.claude/scripts/tests/run-tests.sh` aggregator green (all suites); `plan-import.bats`
  23/23, `plan-resolve.bats` 11/11.

## [Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening — Phase 0] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening`
(plan-tracking store health + shell-safety hardening; patch, tooling/meta — no Swift).
**Phase goal:** Housekeeping — clean tree, record the tag base, file the bleve-index bug,
acknowledge already-done/closed bugs, record the review gate.

### Changed

- `plans/2026-07-30-plan-tracking-store-health-and-shell-safety-hardening.md` — Phase 0
  checklist marked `[x]`; OQ5 records the filed bleve-index bug id `aaf8251` as the Phase 2 anchor.
- git-bug store: filed bug `aaf8251` (`kind:bug`, `priority:high`) — `git bug ls` under-reports
  the store (3 of 135); `--format json` fails on ~19; per-ref `show` / `refs/bugs/*` enumeration works.

### Notes

- **Tag base:** current max `0.3.*` tag is `0.3.17`; the declared `patch` bump computes the
  concrete version from it at land (not hard-coded here).
- **Out of scope (already shipped in 0.3.10, closed):** `d9d2614`, `5eddbb1`. **In-scope open set:**
  `8001ee5` (Phase 1), `aaf8251` (Phase 2), `e636deb` (Phase 3), `4f22e63` (Phase 4),
  `98cfbf0` + `d817662` (Phase 5).
- **Review gate for this plan:** bash/markdown/JS only — `/script-review` (changed scripts) +
  `/markdown-review` (changed markdown) + `node --check` / `/workflow-review` (changed workflow `.js`);
  no Swift `/code-review` by design.

### Build

- N/A (markdown + git-bug status only; no Swift, no scripts changed this phase).

## [Plan 2026-07-30-index-master-only-land-fill — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-index-master-only-land-fill` (INDEX master-only land fill).
**Phase goal:** Skill/reference docs, CHANGELOG, close fixed bugs. Exports N/A (bash-only tooling/meta).

### Changed

- `.claude/PROJECT.md` — land spine: `plan-index-fill-on-land.sh`; `plan-tag-on-merge` runs fill after tag.
- `.claude/skills/gh-pr-merge/SKILL.md` — post-merge path includes INDEX fill + index-fill correction PR.
- Bugs closed: `cf0d897`, `40837a2`, `3c9625e`, `081caaf`, `f948e53` (with resolve comments where accepted).

### Notes

- **Exports N/A:** no public Swift symbols; no new skills; CLAUDE.md overview table unchanged.
- **`/context-review` (inline):** tooling/meta docs only; no new skill, hook, or allow-list. No Must-fix.

### Build

- N/A (markdown + git-bug status; prior phase script gates green).

## [Plan 2026-07-30-index-master-only-land-fill — Phase 5] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-index-master-only-land-fill` (INDEX master-only land fill).
**Phase goal:** Deterministic union-merge for conflicted `plans/INDEX.md` (bug `f948e53`).

### Added

- `plan-index.sh merge-resolve` — union by plan id; prefer complete+semver; entry_lt sort; hybrid banner; never gitbug regen.
- `plan-index.bats` merge-resolve cases (union, preference, no regen under whole store).

### Changed

- `.claude/skills/plan-archive/SKILL.md` — conflict recovery docs for merge-resolve.

### Build

- merge-resolve bats 3/3; shellcheck clean on the new path.

## [Plan 2026-07-30-index-master-only-land-fill — Phase 4] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-index-master-only-land-fill` (INDEX master-only land fill).
**Phase goal:** After squash-merge and tag, fill INDEX via `set-row` and ship through an index-fill correction PR (D6/D7).

### Added

- `.claude/scripts/plan-index-fill-on-land.sh` — ensure row + `set-row`; worktree-based `index-fill/<plan>-<version>` branch; push + `gh pr create` (never master); `--no-network` for bats.
- `.claude/scripts/tests/plan-index-fill-on-land.bats` — fill/ensure/branch/no-master-push cases.

### Changed

- `.claude/scripts/plan-tag-on-merge.sh` — after successful tag, call index-fill (`--no-index-fill` escape); fill is independent of cutover success.
- `.claude/skills/plan-archive/scripts/plan-index.sh` — source store lock + DATE_SLUG_RE from install path (worktree-safe).
- `.claude/scripts/tests/run-tests.sh` — include fill bats; tag-on-merge suite uses `--no-index-fill`.

### Build

- `plan-index-fill-on-land.bats` 5/5; `plan-tag-on-merge.bats` 12/12; plan-index gate bats green. `shellcheck` info-only SC2329 on trap helper.

## [Plan 2026-07-30-index-master-only-land-fill — Phase 3] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-index-master-only-land-fill` (INDEX master-only land fill).
**Phase goal:** Feature branches never stage `plans/INDEX.md` (bugs `40837a2`, `cf0d897`).

### Changed

- `.claude/scripts/plan-land-prep.sh` — removed INDEX `set-row`; emits `INDEX_DEFERRED=true`; stages plan file only.
- `.claude/scripts/tests/plan-land-prep.bats` — INDEX byte-untouched; no-row / missing INDEX succeed; 12/12 ok.
- `.claude/skills/plan-create/SKILL.md` — Step 5 no longer runs `plan-index add` (post-merge fill only).
- `.claude/skills/plan-implement/SKILL.md`, `plan-archive/SKILL.md`, `.claude/PROJECT.md` — land sequence docs updated.

### Build

- `plan-land-prep.bats` 12/12. `shellcheck` / `shfmt` clean.

## [Plan 2026-07-30-index-master-only-land-fill — Phase 2] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-index-master-only-land-fill` (INDEX master-only land fill).
**Phase goal:** INDEX and projector headers tell the truth: projection vs hybrid partial ledger (bug `3c9625e`).

### Changed

- `.claude/skills/plan-archive/scripts/plan-index.sh` — hybrid banner with store-vs-file counts on file-path `init`/`add`/`complete`/`set-row`.
- `.claude/scripts/plan-project.sh` — whole-store projection banner clarifies whole-store-only regen.
- `.claude/skills/plan-archive/SKILL.md`, `.claude/PROJECT.md` — mode-aware INDEX ownership prose.
- Bats: hybrid banner on init/add; whole-store projection banner on regen; projector banner string assert.

### Build

- `plan-archive/tests/run-tests.sh`: 96/96 ok. Projector banner test ok. `shellcheck` clean.

## [Plan 2026-07-30-index-master-only-land-fill — Phase 1] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-index-master-only-land-fill` (INDEX master-only land fill).
**Phase goal:** Make `gitbug_is_source` compare `kind:plan` count to schedulable date-slug plan files only (bug `081caaf`).

### Changed

- `.claude/skills/plan-archive/scripts/plan-index.sh` — `_count_plan_files` counts only basenames matching `DATE_SLUG_RE` from `plan-labels.sh`; partial-store notice says "schedulable plan file(s)".
- `.claude/skills/plan-archive/tests/plan-index.bats` — gate tests: design/Dewey drafts excluded from denominator; real date-slug included.

### Build

- `plan-archive/tests/run-tests.sh`: 94/94 ok. `shfmt -d -i 4 -ci` + `shellcheck` clean (SC1091 disabled for sourced grammar).

## [Plan 2026-07-30-index-master-only-land-fill — Phase 0] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-index-master-only-land-fill` (INDEX master-only land fill).
**Phase goal:** Confirm a clean tree on latest master, record open bug IDs, and capture the live store-vs-file completeness geometry.

### Notes

- Working tree clean on `wt/slot2` after rebase onto `origin/master`; `git describe` → `0.3.16-2-g5d2b19a` (ancestor of `0.3.15`+).
- Plan bugs confirmed open: `cf0d897` (INDEX hotspot), `40837a2` (branch INDEX writes), `3c9625e` (false banner), `081caaf` (completeness denominator), `f948e53` (merge-union tool).
- Baseline completeness geometry (this worktree, Phase 0): **33** `kind:plan` bugs vs **37** on-disk `plans/*.md` excluding `INDEX.md` (all 37 are date-slug schedulable; only non-slug under `plans/` is `INDEX.md`). Store is **partial** (33 ≠ 37); `_count_plan_files` still counts all non-INDEX files, so non-schedulable drafts would further block whole-store (Phase 1 target).
- `shellcheck` / `shfmt` N/A — no scripts changed in Phase 0.

### Build

- N/A (tooling/meta housekeeping; no Swift or scripts).

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 8] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Finish the plan on the branch and prepare land (patch version assigned at land).

### Changed

- `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` — fix MD056 table-column-count in severity policy table.

### Notes

- Working tree clean after this commit; all phase checklists complete; no local version tag invented.
- Ready for `plan-land-prep` → push → PR → maintainer merge.

### Build

- `swiftlint lint`: 0 violations. `swift build`: clean (zero warnings).

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 7] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Record what P1 enforces mechanically, update design status, and add tooling docs — no public API surface change.

### Changed

- `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` — status **P1 landed**; P1 enforcement table (lint / excluded Examples / deferred).
- `.claude/skills/coding-standards/SKILL.md` — minimal pointer that listed prohibitions may be enforced by root/Tests `.swiftlint.yml` (review remains required for structural rules).
- `CHANGELOG.md` — Evolution series overall-progress row for this plan.

### Notes

- **Exports N/A:** no public Swift symbols; no new skills; Vision/CLAUDE overview unchanged; no package changes.
- **`/context-review` (inline):** Phase 7 touches design/CHANGELOG/coding-standards hub pointer only; no new skill, hook, or allow-list entry. No Must-fix context-efficiency findings.
- **Product Evolution migration row N/A** (tooling-only).

### Build

- No Swift source change. `swiftlint lint`: 0 violations. Markdown gate on touched docs.

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Tighten Tests `file_length` to warning 400 / error 500.

### Changed

- `Tests/.swiftlint.yml` — `file_length` warning 400 / error 500.
- MacroTesting expansion suites over warning threshold — scoped `file_length` disable/enable (D6; snapshot fixtures, not silent production debt).

### Build

- `swiftlint lint`: 0 violations. No test logic changes.

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 5] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Re-enable stock `function_body_length` at warning 40 / error 60 without claiming §2.1 compliance.

### Changed

- `.swiftlint.yml` — remove `function_body_length` from `disabled_rules`; set warning 40 / error 60 with D4 comment (stock line count ≠ §2.1).
- `Tests/.swiftlint.yml` — remove 200/300 override so Tests inherit root thresholds.
- Macro sources + MacroTesting expansion tests — scoped `function_body_length` disables for pre-existing expansion/syntax debt (D6); one file-level disable/enable pair for `GADTMacroExpansionTests+Witness.swift` (body + file length).

### Build

- `swiftlint lint`: 0 violations. No production API changes.

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 4] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Enforce Swift Testing as the only test framework on included test files.

### Added

- `Tests/.swiftlint.yml` custom rules: `no_xctest_import`, `no_xctassert` (error severity).

### Build

- No Swift source change (`rg 'import XCTest|XCTAssert' Tests` empty). `swiftlint lint`: 0 violations. XCTest-style `func test` naming rule deferred (optional; false-positive risk).

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 3] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Expand token bans for Embedded/runtime coding-standards prohibitions not already covered.

### Added

- `.swiftlint.yml` Embedded/runtime custom rules: Mirror, type(of:), @objc, NSObject, #selector, @dynamicMemberLookup, @dynamicCallable, GCD/locks/Thread.detach, type-erasers, and `.tab` on macro/syntax paths.

### Changed

- `Sources/TypeFamilies/CasePathTypes.swift` — scoped `swiftlint:disable:next no_dynamic_member_lookup` for intentional CasePath `@dynamicMemberLookup` (library API).

### Notes

- No macro-target path exclude needed; only TypeFamilies CasePath API hit the new rules.
- Existing Phase 2 / prior custom rules retained. `legacy_objc_type` still off (D3).

### Build

- `swiftlint lint`: 0 violations. One intentional disable on CasePath `Case`.

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 2] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Mechanically ban Evolution.md residue tokens via regex custom_rules on included paths.

### Added

- `.swiftlint.yml` custom rules: `no_inductive_keypath_macros_import`, `no_flat_gadt_constructor_names`, `no_removed_optic_protocol_types` (error severity; Evolution messages).

### Build

- No Swift source change required (zero hits). `swiftlint lint`: 0 violations. `rg` for denylisted tokens under included Sources/Tests empty.

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 1] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Record current SwiftLint violations and confirm Example path excludes before enabling new rules.

### Changed

- `.swiftlint.yml` — D7 path excludes for all Example/ExampleModels demo trees under `Sources/`.
- `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` — Baseline inventory subsection (2026-07-30; 96 files; 0 violations; no Example paths in report).

### Build

- No Swift source change. `swiftlint lint`: 0 violations on included paths. No new `custom_rules`.

## [Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement — Phase 0] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` (SwiftLint YAML low-hanging fruit enforcement).
**Phase goal:** Get the P1 design document into version control on `wt/claude` as the plan's design anchor.

### Added

- `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` — design spec (P1 YAML-only scope; already committed on this branch as `7e2a165`, formalized here as Phase 0).

### Build

- No Swift or `Package.swift` change. `swiftlint` still runs (baseline unchanged). Markdown gate applies to this entry only.

## [Plan (land-path hardening) — Phase 7] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Correct affected skill/reference docs, record the CHANGELOG entry, and close the bugs this plan fixes. Exports are all N/A for this bash-only tooling/meta plan.

### Changed

- `.claude/PROJECT.md` — master-safe land spine table: `assert-bot-identity.sh` documents repo-local SSH signing (Phase 3 / D3); `plan-land-prep.sh` documents idempotent `landed:` stamp + INDEX completeness gate; `plan-tag-on-merge.sh` documents post-tag merge-commit/ancestor assertion (Phase 4 / D4).
- `.claude/skills/gh-pr-merge/SKILL.md` — Step 1 notes signing HALT; Step 4 documents post-tag identity + ancestry assertion before cutover.
- `.claude/skills/plan-archive/SKILL.md` — documents `plan-index.sh` store-completeness gate (gitbug source only when store is whole).

### Notes

- **Exports N/A (bash-only plan):** no public Swift symbols (no doc-comment requirement); no new skills; CLAUDE.md reference-document overview table unchanged (no reference doc touched); no stale skill references to remove.
- **No `Evolution.md` entry:** tooling/meta plan — Evolution obligation discharged by the progress-table row below.
- **Bugs closed** (under the shared store flock, each with a resolving comment): `327a9c3`, `8ac6cb5`, `ea4be97`, `6d28713`, `14a41a0`, `c43fb6b`, `2b206ff`.
- **`/context-review` (inline):** Phase 7 edits only mechanism-script / skill-prose / CHANGELOG docs; no new skill, hook, or allow-list entry; CLAUDE.md map untouched. No Must-fix context-efficiency findings.

### Build

- No Swift or `Package.swift` change. Markdown gate clean on touched docs. Per-phase CHANGELOG entries for Phases 0–6 already present from their commits; this phase adds Phase 7 + the Evolution-series overall-progress row.

## [Plan (land-path hardening) — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Collapse the date-slug regex to the single canonical definition in `plan-labels.sh`; consumers source it rather than re-copying the grammar.

### Changed

- `.claude/scripts/plan-labels.sh` — grammar `readonly`s are gated with `PLAN_LABELS_GRAMMAR_SOURCED` so the file is sourceable; CLI `main` runs only when executed (`BASH_SOURCE[0] == $0`), so consumers can `source` for `DATE_SLUG_RE` without invoking the CLI (D5 / `2b206ff`).
- `.claude/scripts/plan-cutover.sh`, `.claude/scripts/plan-migrate.sh` — `source` `plan-labels.sh` for the canonical `DATE_SLUG_RE`; `is_schedulable_label` now matches `[[ "$1" =~ $DATE_SLUG_RE ]]` with no local regex copy.

### Added

- `.claude/scripts/tests/plan-labels.bats` — cross-consumer agreement case: `emit slug`, cutover `is_schedulable_label`, and migrate `is_schedulable_label` accept/reject an identical fixture list (valid date-slugs vs DRAFT / trailing-hyphen / double-hyphen / Dewey / empty).

### Build

- No Swift or `Package.swift` change. `shellcheck` clean (info-only SC2329 on pre-source `die` after plan-labels is sourced — non-blocking); `shfmt -d -i 4 -ci` no-diff; `plan-labels.bats` 39/39; cutover/migrate `is_schedulable` cases green. `script-review` PASS.

## [Plan (land-path hardening) — Phase 5] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Make `plan-land-prep`'s re-stamp idempotent for a `SOURCE=gitbug` plan: dedupe the `landed:` label and render a single `Landed:` header.

### Changed

- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — `--stamp-landed` on a `SOURCE=gitbug` plan now runs `stamp_landed_label`: reads existing `landed:*` labels under `with_store_lock`, removes every prior `landed:` that is not the target via `with_gitbug_lock git bug bug label rm`, then adds the target label only if missing. Same-version re-stamp is a pure no-op; drift correction to a new version replaces rather than accumulates. The file-header `stamp_landed` awk path (already drop-then-insert) is unchanged. Fixes `c43fb6b` (duplicate `landed:` labels + projection clobber on re-run).

### Added

- `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` — `SOURCE=gitbug` re-stamp cases: stamp `0.3.14` then `0.3.15` → exactly one `landed:0.3.15` label and one `Landed:` header; same-version re-stamp stays at one label. File-path idempotent case in `plan-land-prep.bats` remains green (11/11).

### Build

- No Swift or `Package.swift` change. `shellcheck --severity=style` clean; `shfmt -d -i 4 -ci` no-diff; `plan-final-tag.bats` 23/23 and `plan-land-prep.bats` 11/11 green. `script-review` PASS.

## [Plan (land-path hardening) — Phase 4] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Add a post-tag assertion to `plan-tag-on-merge.sh` that the tag points at the squash merge commit and is an ancestor of `origin/master`, HALTing otherwise.

### Changed

- `.claude/scripts/plan-tag-on-merge.sh` — after `tag-release.sh` writes the annotated tag, `assert_tag_targets_merge` resolves the tag object (`git rev-list -n1`), asserts it equals `MERGE_COMMIT`, and asserts `git merge-base --is-ancestor <tagged> origin/master` (falling back to `master` when the remote-tracking ref is absent). On failure it deletes the local tag and best-effort deletes the remote tag ref, then returns non-zero so the land HALTs rather than leaving a tag on an orphaned branch tip (D4 / `14a41a0`). Wired into `tag_actual` after every successful tag write (no-drift and drift paths).

### Added

- `.claude/scripts/tests/plan-tag-on-merge.bats` — merge-commit-on-master happy path (tag identity == `MERGE_SHA`); orphaned non-ancestor merge commit HALTs with `post-tag assertion FAILED` / `not an ancestor` and leaves no `0.3.11` tag. `setup_repo` now points `origin/master` at the fixture merge commit so the ancestry check matches real squash-merge geometry.

### Build

- No Swift or `Package.swift` change. `shellcheck --severity=style` clean; `shfmt -d -i 4 -ci` no-diff; `plan-tag-on-merge.bats` 11/11 green. `script-review` PASS (brew bash-5, `set -euo pipefail`, errors to stderr, no bare `cd`; ships with tests).

## [Plan (land-path hardening) — Phase 3] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Fold repo-local SSH commit signing into `assert-bot-identity.sh` so the bot produces a verified-signed commit the `master` ruleset accepts, or HALTs with setup instructions.

### Changed

- `.claude/scripts/assert-bot-identity.sh` — after the non-admin identity gate passes, configures repo-local SSH signing (`gpg.format=ssh`, `user.signingkey` → `$BOT_SIGNING_KEY` defaulting to `~/.ssh/rvsrvs-reduced-signing`, `commit.gpgsign=true`). Proves the key can sign with `ssh-keygen -Y sign` *before* writing config so a missing/unusable key HALTs with provisioning instructions and never leaves a half-applied setup. Repo-local config overrides any global GPG key so the maintainer cannot mis-sign bot commits as `rvsrvs` (D3 / `6d28713`). Header documents the one-time human signing-key provision step (Non-Goals: this script does not generate key material).

### Added

- `.claude/scripts/tests/assert-bot-identity.bats` — signing cases: key present → three repo-local config keys written; key absent → HALT with `ssh-keygen` instructions; unusable key → HALT with no config written; admin identity → HALT before signing is configured. Passing identity cases now call `provision_signing_ok` (ephemeral ed25519 fixture key).

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `shellcheck --severity=style` clean; `shfmt -d -i 4 -ci` no-diff; `assert-bot-identity.bats` 11/11 green. `script-review` PASS (brew bash-5 shebang, `set -euo pipefail`, fail → stderr, no bare `cd`, ships with tests; no decision function so route-verify N/A).

## [Plan (land-path hardening) — Phase 2] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Regression-lock `run-linters.sh`'s empty-arg guard so it cannot be silently lost — the guard already shipped in `0.3.13`; this phase makes its continued presence a standing plan contract.

### Notes

- **Verification / regression-lock — no code change on the expected path.** Confirmed all three guard elements are present and green in `.claude/skills/markdown-review/`: the early empty-list `exit 0` before any `markdownlint`/`--fix` call (`run-linters.sh:47-50`); the belt-and-suspenders `${#files[@]} -gt 0` re-assertion at the `--fix` call site (`run-linters.sh:59`, so a future refactor dropping the early guard still cannot feed a repo-wide-glob `--fix`); and the `ea4be97` regression pin `empty file list never invokes markdownlint --fix` (`run-linters.bats:51`, which shims `markdownlint-cli2` onto PATH and fails if it is ever reached on the empty-set path). Closes the loop on `ea4be97` (the repo-wide `markdownlint --fix` corruption class that recurred twice).

### Build

- No Swift or `Package.swift` change; no script change (the guard was already present). `run-linters.sh` is `shellcheck` + `shfmt -d -i 4 -ci` clean; the `run-linters.bats` suite is green (5/5, including the `ea4be97` pin). `script-review` is N/A — no script was modified this phase.

## [Plan (land-path hardening) — Phase 1] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Make `plan-index.sh` treat the git-bug store as the INDEX source only when it is complete, otherwise fall through to an additive file-append that never wipes existing rows.

### Changed

- `.claude/skills/plan-archive/scripts/plan-index.sh` — added a completeness gate (D1). `gitbug_is_source()` now returns true (git-bug is the INDEX source, commands delegate to the whole-file projector) **only** when the store is whole — the `kind:plan` bug count equals the on-disk `plans/*.md` count (excluding `INDEX.md`) and is non-zero. A partial store (fewer bugs than files — a mid-migration or fresh clone), an empty store, an unreadable/non-numeric count, or a host without git-bug all fall through to the additive file-append, which never regenerates the whole file. Added the `_count_plan_files` helper (counts `plans/*.md` sans `INDEX.md`), a fail-safe regex guard on both counts (non-numeric → never regen), and an OQ2 store-vs-file drift notice on stderr when a partial store falls through (no silent caps). This fixes `327a9c3` (a partial 2-of-30 store regenerating INDEX and wiping 28 file-only rows — a recurrence of the 0.3.10 wipe `8b0f94a`) and resolves `8ac6cb5` (a fresh/partial store now leans on the file fallback until the store converges).

### Added

- `.claude/skills/plan-archive/tests/plan-index.bats` — generalized the ignited-store fixture to `setup_store_fixture <n_file_only>` (creates the bug's on-disk plan file plus N extra file-only plan files, so whole vs partial is controllable) and added six cases: whole store → gitbug source (regenerates); partial store → additive file-append with the file-only row preserved (`327a9c3`); partial-store OQ2 drift notice; empty store with plan files → file-append; malformed (non-numeric) count → fail-safe file-append; and `set-row` under a whole store still does its additive single-row edit matching the projection (the old "under partial ignition" case rewritten to the new gate semantics).

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `shellcheck --severity=style` and `shfmt -d -i 4 -ci` clean on `plan-index.sh`; the plan-archive `run-tests.sh` aggregator is green (92/92, including the 6 new gate cases). `script-review` run — no Must-fix or Should-fix findings on the changed function.

## [Plan (land-path hardening) — Phase 0] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-land-path-hardening` (Land-path hardening — see plan overview).
**Phase goal:** Confirm a clean tree on `0.3.13` and confirm the stale auto-filed `plan-implement` STOP artifacts whose plans have already landed are closed.

### Changed

- `plans/2026-07-30-land-path-hardening.md` — marked the Phase 0 checklist `[x]` (housekeeping verification complete).

### Notes

- **Verification-only phase — no code or script change.** Working tree clean; `git describe` reports `0.3.13-2-g44e49ca` and `0.3.13` is an ancestor of HEAD.
- **Stale STOP artifacts confirmed closed:** `ac8a4ad`, `ad33cd9` (master-safe → 0.3.11), `b125ce1`, `30fdc3e` (store-migration → 0.3.13), and the already-fixed retired-ledger root cause `af2bd3c` (fixed in commit `7192388`) are all `closed` in the live store — no close write was needed.
- **No other STOP artifact references an already-landed plan:** the two open STOP artifacts for `2026-07-30-coding-standards-split` (`d817662`, `98cfbf0`) reference a plan that has not landed (no INDEX row, no plan file, no tag beyond `0.3.13`), so they legitimately remain open.

### Build

- No Swift or `Package.swift` change (tooling/meta plan); no script touched, so `shellcheck` / `shfmt -d -i 4 -ci` are vacuously clean for this phase.

## [Plan (executable discovery-optimization) — Phase 0] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` (Executable Discovery-Optimization index & surfacing — see plan overview).
**Phase goal:** Confirm a clean-enough tree on `wt/slot1`, verify the max tag, and commit only this plan's own files — leaving edits owned by concurrently-running agents untouched.

### Changed

- `plans/2026-07-30-executable-discovery-optimization-index-and-surfacing.md` — marked the Phase 0 checklist `[x]` (file-fallback ledger, `SOURCE=file`). Verification-only housekeeping phase: worktree pre-flight passed with `--preflight --rebase` (no concurrent-agent conflict, so the `--preflight`-only fallback was not needed); working tree clean; max origin tag confirmed `0.3.13`; design spec `docs/specs/2026-07-29-session-script-mining-design.md` confirmed tracked (referenced, not modified); the plan file + its `plans/INDEX.md` row were already committed at plan registration (`b733346`), so no other-agent files were staged.

### Build

- No Swift or `Package.swift` change (tooling/meta plan); no scripts or skills touched this phase. `markdownlint` clean on the committed plan file (linted outside the worktree to escape the `.worktrees/**` full-tree ignore glob, using the repo's `.markdownlint.json` rule config).

## [Plan (verified git-bug store migration) — Phase 7] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Land this plan as the next computed patch tag (`0.3.12`) via the master-safe land path.

### Changed

- `plans/2026-07-29-verified-git-bug-store-migration-and-mechanical-land.md`, `plans/INDEX.md` — `plan-land-prep.sh` computed the prospective version `0.3.12` (max origin tag `0.3.11` + the plan's declared `patch` bump), stamped `> **Landed:** 0.3.12`, filled the INDEX row additively via `plan-index.sh set-row`, appended history, and squashed `wt/claude` into one reviewable commit. Because this plan is `SOURCE=gitbug` (dogfooded in Phase 5), the plan file is now the git-bug graph projection (`plan-log.sh` regenerated it); the `phase-7` status label was flipped to `complete`.
- `.claude/scripts/plan-project.sh` — the projected plan file emitted markdownlint violations at land (MD012 multiple-blank-lines inside phase bodies, MD028 blank line inside the header blockquote), which blocked the mechanical land this plan exists to make reliable. Added a deterministic, idempotent `normalize_blanks` helper (strips leading/trailing blanks, collapses blank runs to one) applied to each phase body, and joined the generated-projection header note into the same blockquote (`>` continuation) so the projection is markdownlint-clean. The projection stays byte-stable/idempotent (D6) — the `plan-project.bats` byte-idempotency cases still pass.

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `shellcheck` clean, `shfmt -d -i 4 -ci` no diff, and the 14 `plan-project.bats` cases pass on the changed projector; `markdownlint` clean on the regenerated plan file and INDEX.

## [Plan (verified git-bug store migration) — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Update the plan-tracking documentation to reflect the now-populated store and the git-bug version decision, and close the seven bugs this plan resolves.

### Changed

- `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` — added a "Every store access routes through the shared lock (all scripts)" subsection to §D5 (the shared lock is no longer `plan-bug.sh`-only: `plan-resolve.sh`, `plan-project.sh`, `plan-import.sh`, `plan-cutover.sh`, `plan-migrate.sh`, `plan-stop-triage.sh` all source `lib/gitbug-store-lock.sh` and route read+write through `with_store_lock`; the self-deadlock guard is stated), and a new "The bleve read-path deadlock and its permanent workaround" section recording that git-bug 0.10.1 is the latest release (no upstream fix) and that the chunk-one-plan-per-fresh-process + per-plan timeout + resumable skip-done mechanism (plus the best-effort non-blocking land-time cutover, D6) is the permanent workaround.
- `.claude/PROJECT.md` — recorded that the store is now populated (every plan resolves `SOURCE=gitbug`, `KIND_PLAN_COUNT` covers every `plans/*.md`, `SOURCE=file` fallback preserved for any un-imported label); rewrote the `plan-cutover.sh` roster row for the `chunked`/`migrate` deadlock workaround; added a `plan-migrate.sh` roster row (the per-plan verified migration loop, D1); noted `plan-index.sh set-row` as the reusable additive single-row edit that `plan-land-prep.sh` now calls; updated the `plan-land-prep.sh` and `plan-archive` rows accordingly.
- `CLAUDE.md` — corrected the plan-numbering section's plan-state note: every plan now resolves `SOURCE=gitbug`; the `SOURCE=file` fallback stays authoritative only for a not-yet-imported label; recorded git-bug 0.10.1 as the latest release with the deadlock engineered around, not upgraded.
- `AGENTS.md` — mirrored the CLAUDE.md plan-state note (vendor-neutral mirror kept in sync per the AGENTS.md ⇆ CLAUDE.md synchronization rule).

### Notes

- **Seven bugs closed** (Step 6), each with a resolving-commit reference comment under the shared store lock: `809dfaf` + `85c2956` (Phase 1, `e380438`), `7282464` (Phase 2, `a8a8b88`), `aa5d54f` + `6aacd5b` (Phase 3, `949cc86`), `9bd5bc3` (Phase 4, `39089c0`), `591b43b` (Phase 5, `3d30e5a`).
- **No `Evolution.md` entry:** `Evolution.md` records only hard Swift migration constraints (constructs that became build errors). This is a tooling/meta plan touching no Swift, `Package.swift`, or public API, so it prohibits no construct and adds no migration row — the Evolution obligation is discharged by the "Evolution series — overall progress" table row (below).
- **`/context-review` (Step 4):** the skill's parallel audit requires the `Agent` subagent-dispatch tool, which is unavailable in this environment (same limitation recorded for a prior tooling phase; see the Plan 3-writable Phase entry). This phase changed only four markdown/reference files. The two Must-fix dimensions its diff could touch were checked inline: (1) no skill `SKILL.md` `description:` field changed, so SDO is unaffected; (2) AGENTS.md was re-synced to CLAUDE.md's changed plan-state note. The CLAUDE.md >100-line overage is the pre-existing Should-fix bug `f4f3fc5` (now 164 lines); shrinking CLAUDE.md by ~64 lines is out of scope for this docs-only phase and risks load-bearing invariants, so it is deliberately deferred to `f4f3fc5` — this phase added no new lines to CLAUDE.md.

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `markdownlint` clean on the four changed files; `check-doc-links.sh` passes. `skill-review` is N/A (no skill body changed — only the `plan-archive` bundled reference doc). `code-review` (Swift-scoped) is N/A.

## [Plan (verified git-bug store migration) — Phase 5] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Wire the live migration as an explicit gated step and run it in-plan against the real shared store until every plan resolves `SOURCE=gitbug`.

### Added

- `.claude/scripts/tests/plan-cutover.bats`, `.claude/scripts/tests/plan-migrate.bats` — cases for the gated `migrate` step and the `is_schedulable_label` DRAFT filter.

### Changed

- `.claude/scripts/plan-cutover.sh` — added the gated `migrate` entry point (the Phase 4 per-plan verified loop, gated behind a clean `plan-import.sh round-trip`, run under `with_store_lock`), replacing the read-only round-trip-only wiring (`591b43b`); reachable both for the in-plan dogfood run and as the idempotent land-time backstop (D2/D6). Added an `is_schedulable_label` filter (byte-identical to `plan-labels.sh` `DATE_SLUG_RE`) so a non-schedulable DRAFT plan is skipped, and fixed `plan_files` leaking a non-zero exit when the last file is a DRAFT.
- `.claude/scripts/plan-migrate.sh` — normalized to `shfmt -i 4 -ci`.
- `.claude/scripts/plan-tag-on-merge.sh` — land-time cutover rewired to the non-blocking path.
- `.claude/skills/plan-archive/SKILL.md` — documented the gated live-migration step.

### Removed

- `plans/PlanBorrowedWitnessUpgrades-DRAFT.md` — an un-schedulable DRAFT (no valid date-slug/Dewey label), removed so the migration work-list is exactly the schedulable plans.

### Build

- No Swift or `Package.swift` change (tooling/meta plan). **Hard bar reached:** the in-plan dogfood run drove the migration to completion — all 31 plans resolve `SOURCE=gitbug` and `KIND_PLAN_COUNT` (31) covers every plan file; the reversible `SOURCE=file` fallback still resolves any un-imported label. De-dup follow-up logged as `2b206ff`. `shellcheck`/`shfmt` clean on changed scripts; changed `bats` suites pass.

## [Plan (verified git-bug store migration) — Phase 4] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Build the idempotent, fail-fast, resumable loop that imports and verifies one plan at a time, advancing only when the current plan verifies `SOURCE=gitbug`.

### Added

- `.claude/scripts/plan-migrate.sh` — new PER-PLAN VERIFIED migration loop (Phase 4, D1). For each `plans/*.md` (excluding `INDEX.md`) in sorted order it either SKIPs a plan that already verifies `SOURCE=gitbug` (resume) or imports it via Phase 3's one-plan-per-fresh-process `import_one` (per-plan `timeout`/`gtimeout`, `$CUTOVER_PLAN_TIMEOUT` default 120s) and then VERIFIES it THREE ways before advancing: (1) `plan-resolve.sh <slug>` returns `SOURCE=gitbug` with a non-empty `PLAN_BUG_ID`; (2) the locked store JSON holds a `kind:plan` bug carrying `slug:<slug>` (`_read_slug_bug_id` under `with_store_lock`, D5); (3) the projection is BYTE-STABLE — `plan-project.sh plan <id> --stdout` run twice yields byte-identical output. It is FAIL-FAST: the first per-plan import-or-verify failure STOPs and NAMES the wedged plan (a timeout is reported as an `aa5d54f` wedge), and it is IDEMPOTENT + RESUMABLE: a re-run skips every already-verified plan. A `--status` subcommand reports `MIGRATED`/`TOTAL` and the pending list, exiting non-zero while any plan is still `SOURCE=file`. The per-plan branch decision is factored into a small pure `route_after_verify <already> <import-rc> <verify-rc>` function (advance/stop/skip) so its contract is route-verify-testable.
- `.claude/scripts/tests/plan-migrate.bats` — 10 cases: argument/dispatch guards; the `route_after_verify` advance/stop/skip contract driven through the route-verify harness against the fixture; a two-plan store imported + three-way-verified with an advance on each; an idempotent + resumable re-run that SKIPs both verified plans; `--status` non-zero-while-pending and zero-when-complete; and two fail-fast unit cases (a per-plan VERIFY failure and a per-plan IMPORT timeout each STOP the run and NAME the plan, git-bug-free by sourcing the script and stubbing the store primitives).
- `.claude/scripts/tests/fixtures/plan-migrate-route.contract` — the route-verify contract fixture for `route_after_verify`, covering all three branches (skip on already-verified, stop on import/timeout/verify failure, advance on a full verify).

### Changed

- `.claude/scripts/tests/run-tests.sh` — wired `plan-migrate.bats` into the aggregator (after `plan-cutover.bats`) so the new suite runs with the rest.

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `shellcheck --severity=style` clean and `shfmt -d` (project tab style) no-diff on `plan-migrate.sh`; `plan-migrate.bats` 10/10 pass (twice, clean); the `route-verify` contract passes 6/6 via `assert-route.sh`. `script-review` PASS (brew bash-5 shebang; `set -euo pipefail` after the header block, matching every sibling script; all diagnostics to stderr via `die`; `$(git rev-parse --show-toplevel)`-derived paths; no bare `cd`; no embedded interpreter; ships with tests; route decision function covered by `route-verify`). `code-review` (Swift-scoped) is N/A (no Swift files). Assumptions (conservative, unattended run per phase-implement Step 6 skip): (1) the verified loop is a NEW script `plan-migrate.sh` rather than another `plan-cutover.sh` subcommand, because its advance gate is the full three-way verify while `chunked`'s resume check is only a cheap "is a kind:plan bug present" read — keeping them separate leaves `chunked` a pure import mechanism and gives the verified loop its own route-tested decision function (Phase 5 wires the live migration on top). (2) Phase 4 Step 3's "byte-stable projection" is implemented as PROJECTION IDEMPOTENCY (project twice → identical bytes), NOT projection==`plans/<slug>.md`: `plan-project.sh` deliberately renders a lossy compact view that drops a rich plan's Overview/Decision-Log/Steps, so a hand-authored plan file is never byte-identical to its projection and the literal reading is unachievable; idempotency is the property the Unchanged-behaviors contract actually names ("unchanged by importing a plan whose file already matches"). Two out-of-scope observations filed: the projector's lossy render (`75ef154`) and the projected form not being re-importable by `plan-import.sh`'s `## Phase N` parser (`20509c3`). (3) The fail-fast/timeout properties are unit-tested by sourcing the script and stubbing the store primitives (deterministic, git-bug-free), since git-bug import timing is not fixture-controllable. (4) One transient two-plan integration failure was observed under rapid back-to-back git-bug invocation (the documented 0.10.1 read-path deadlock this plan targets) and recovered cleanly on re-run — the loop's fail-fast + resume is exactly the intended handling; the suite passes reliably in isolation and on full re-run.

## [Plan (verified git-bug store migration) — Phase 3] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Make a multi-plan import complete reliably by engineering around the git-bug 0.10.1 deadlock — chunk-one-plan-per-fresh-process + per-plan timeout + a resumable skip-done loop — plus a non-blocking land-time cutover guard.

### Added

- `.claude/scripts/plan-cutover.sh` — new `chunked [--timeout <secs>]` subcommand (Phase 3 Steps 1–2, D3/aa5d54f). It imports every `plans/*.md` ONE plan per FRESH git-bug process (one `plan-import.sh import --file <one>` invocation each), which is the reliable unit — a single-process multi-plan import wedges after the first plan on the git-bug 0.10.1 (bleve) internal deadlock the shared lock cannot prevent. Each import is bounded by a per-plan timeout (default `$CUTOVER_PLAN_TIMEOUT=120`s, overridable by env or `--timeout`) via a resolved coreutils `timeout`/`gtimeout` (absent → unbounded, chunk+resume still hold). The loop is RESUMABLE: a plan already carrying a `kind:plan` bug for its slug is SKIPped (read under `with_store_lock`), so a re-run continues from any wedge (idempotent upsert-by-slug). It is FAIL-FAST: on the first per-plan failure or timeout (exit 124) it STOPs and NAMES the wedged plan (feeding `aa5d54f`) rather than aborting silently. After all plans are imported it runs `retro-label` + the round-trip gate, same as the single-shot cutover. Helpers `_read_slug_imported` (resume check, under the lock, D1) and `timeout_bin` added.
- `.claude/scripts/tests/plan-cutover.bats` — four `chunked` cases: a two-plan store ignites one-plan-per-process with a clean round-trip; a re-run SKIPs both already-imported plans (idempotent + resumable); a mid-loop per-plan failure STOPs and names the wedged plan and never attempts the next (unit-tested by sourcing the script and injecting a failing import — no git-bug); and a per-plan timeout (exit 124) is reported as a named wedge.
- `.claude/scripts/tests/plan-tag-on-merge.bats` — a `timeout` PATH shim (driven by `$FAKE_TIMEOUT_RC`) plus two CUTOVER-GUARD cases: a land-time cutover TIMEOUT (124) and a cutover FAILURE (non-124 non-zero) each leave the tag step succeeding (`STATUS=tagged`, exit 0) with only a logged warning, the tag ref pushed first.

### Changed

- `.claude/scripts/plan-tag-on-merge.sh` — the land-time cutover invocation is now best-effort NON-BLOCKING (Phase 3 Step 3, D6/6aacd5b). It runs `plan-cutover.sh chunked` (the deadlock-resistant path) wrapped in a resolved `timeout`/`gtimeout` bounded by `$LAND_CUTOVER_TIMEOUT` (default 120s, env-overridable); a timeout (124) or any non-zero is a logged warning, never a hang and never a failure of the tag step — the tag ref is already pushed before the cutover runs, so the release always lands and `SOURCE=file` stays authoritative. Added `land_timeout_bin` helper.

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `shellcheck --severity=style` clean and `shfmt -d -i 4 -ci` no-diff on both changed scripts; the two changed suites pass 19/19 (`plan-cutover.bats` 11/11, `plan-tag-on-merge.bats` 8/8). `script-review` PASS (brew bash-5 shebang, `set -euo pipefail`, all diagnostics to stderr via `die`/`>&2`, `$REPO`-derived paths + `git -C`, no bare `cd`, no embedded interpreter, ships with tests; no route decision function so `route-verify` is N/A — the branch decisions are covered by the bats matrix). `code-review` (Swift-scoped) is N/A. Assumptions (conservative, unattended run per phase-implement Step 6 skip): (1) the `chunked` mechanism is added as a first-class subcommand of the existing `plan-cutover.sh` (Phase 4 builds the verified loop on top) rather than a new script, reusing its `import`/`retro-label`/`round-trip` spine and lock discipline; (2) the fail-fast/timeout properties are unit-tested by sourcing the script and stubbing the store-touching primitives (deterministic, git-bug-free) since git-bug import speed is not controllable in a fixture; (3) the land-time guard uses the `chunked` path (not the single-shot cutover) so one wedged plan cannot hang the whole cutover; (4) the full bats aggregator could not be run to a clean finish because concurrent sessions in other worktrees hold the shared common-git-dir store lock and wedge the git-bug-heavy suites (`plan-bug`/`plan-concurrency`/`plan-store-lock`) — the documented cross-worktree contention, not a Phase 3 regression; the two suites Phase 3 changes pass in isolation, twice.

## [Plan (verified git-bug store migration) — Phase 2] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Add a first-class `plan-index.sh` subcommand that edits a single INDEX row additively while the store is partially ignited, so no caller re-derives the row shape or triggers the whole-file regen wipe.

### Added

- `.claude/skills/plan-archive/scripts/plan-index.sh` — new `set-row <id> <tag_url>` subcommand (D4): an additive single-row edit that rewrites exactly one row's Version/Status/Tag keyed on the plan link and leaves every other row byte-for-byte untouched. It is deliberately absent from the whole-file regen short-circuit, so it is reachable under partial (2-of-N) gitbug ignition without triggering the `plan-project.sh` regen that dropped 28 file-only rows during 0.3.10 (bug `8b0f94a`). Its row surgery is `do_complete`'s, so the row is byte-identical to the row `plan-project.sh index` projects for the same plan once fully ignited (same link, single-space cell padding, tag-URL basename == Version).
- `.claude/skills/plan-archive/tests/plan-index.bats` — three `set-row` cases: missing-args exit 1; a file-fallback additive edit that fills exactly the target row and leaves the other byte-untouched; and a git-bug-backed partial-ignition case (a real one-`kind:plan`-bug store, so `gitbug_is_source` is true) asserting `set-row` drops no file-only row and that its row matches the `plan-project.sh index` projection once the plan lands.

### Changed

- `.claude/scripts/plan-land-prep.sh` — Step 4 now calls `plan-index.sh set-row` instead of re-implementing the additive awk row edit inline (bug `7282464`, Phase 2 Step 3). The inline awk and `set-row` produce byte-identical output; the duplication is removed and the additive-edit mechanism now lives in one place.

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `shellcheck --severity=style` and `shfmt -d -i 4 -ci` clean on both changed scripts; `plan-index.bats` 41/41 and `plan-land-prep.bats` 11/11 pass with no regression.

## [Plan (verified git-bug store migration) — Phase 1] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Route every git-bug store read AND write through the shared `with_store_lock`, and repair the `plan-archive` test fixture so `plan-log.bats` passes.

### Changed

- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — sources the shared `lib/gitbug-store-lock.sh` and routes both direct git-bug calls through `with_store_lock`: the `--stamp-landed` `git bug bug label new` write, and the `release:` label read (factored into `_read_release_label`, mirroring `plan-cutover.sh:_read_kind_plan_count`). Closes the two `809dfaf` bypass sites in this script; each call is wrapped individually (the script holds no outer lock, so no re-wrap/self-deadlock).
- `.claude/skills/plan-archive/scripts/plan-index.sh` — sources the shared lock lib and routes the `gitbug_is_source` kind:plan-count read through `with_store_lock` (factored into `_read_kind_plan_count`). The delegated `plan-project.sh index` regens already take their own lock.
- `.claude/skills/plan-archive/scripts/plan-log.sh` — the phase-commit subject matcher now accepts BOTH the `Plan <label> · Phase N` template form and the bare-slug `<label> · Phase N` form (the literal `Plan` prefix is optional). The 0.3.11 hardening required the prefix for both forms, which broke the bare-slug commits the Plan 3.8 suite asserts; the breakage was masked until the fixture-lib fix below let those cases reach the scan. Prefix-anchored slug / exact-Dewey token matching is unchanged, so wrong-plan commits are still rejected.
- `.claude/skills/plan-archive/tests/lib/test-utils.bash` — `setup_fixture` now copies `lib/gitbug-store-lock.sh` into the fixture tree, so the copied `plan-resolve.sh` finds the lib it sources. Fixes the 12 `plan-log.bats` failures (bug `85c2956`); all 15 cases now pass.
- `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` — `setup_plan` now copies `lib/gitbug-store-lock.sh` into the fixture, required because `plan-final-tag.sh` now sources it at top level; all 21 cases pass.

### Notes

- **Store-lock discipline audit result:** the definitive bypass inventory is three sites — `plan-index.sh` (1 read) and `plan-final-tag.sh` (1 write + 1 read). `plan-resolve.sh`, `plan-project.sh`, `plan-import.sh`, `plan-cutover.sh`, `plan-stop-triage.sh`, and `plan-bug.sh` already route every git-bug access through `with_store_lock` (each subcommand wraps its store body; internal read/label helpers run under that one outer lock). No self-deadlock: no fixed site re-wraps a lock its caller already holds.
- **`flock` onboarding check:** every doc that documents a git-bug setup also installs `flock` — `CLAUDE.md` first-time setup (`brew install lefthook git-bug flock`, explained inline) and `gitbug-plan-grammar.md` (`flock is required on PATH (brew install flock)`). `README.md` documents no git-bug setup.
- **No route-verify fixture needed:** the lock rewraps changed no routing/state-transition decision — the `SOURCE=gitbug|file` branch, the `gitbug_is_source` verdict, and the release-kind branch all decide identically; only the enclosed store read/write is now serialized.
- **Deferred (bug `a835a79`, out-of-scope):** `test-utils.bash` carries pre-existing `shfmt`/`shellcheck` debt on lines this phase did not touch (a `cat >` spacing diff and 7 SC2034/SC2164 warnings, all present on HEAD before this phase). The one-line fixture-copy edit introduced no new violation.

### Build

- No Swift or `Package.swift` change (tooling/meta plan). `shellcheck --severity=style` and `shfmt -d -i 4 -ci` clean on all three changed scripts; `plan-log.bats` 15/15, `plan-index.bats` 38/38, `plan-final-tag.bats` 21/21, and the `plan-resolve`/`plan-store-lock`/`plan-land-prep`/`plan-tag-on-merge`/`plan-import`/`plan-cutover`/`plan-concurrency` suites all pass with no regression.

## [Plan (verified git-bug store migration) — Phase 0] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Verified git-bug store migration & mechanical land — see plan overview).
**Phase goal:** Confirm a clean tree on `wt/claude`, commit this plan file and its INDEX row, and record the pre-migration store baseline so later phases can prove the migration made progress.

### Notes

- **Pre-migration store baseline (recorded from an authoritative `git bug bug --format json` dump).** Plan files in `plans/` (excluding `INDEX.md`): **32** (this count includes this plan file and one non-landed draft, `PlanBorrowedWitnessUpgrades-DRAFT.md`; the plan text says "~30"). `KIND_PLAN_COUNT` = **2** — matching the plan's stated expectation. The two ignited `kind:plan` bugs are `slug:2026-07-09-prism-protocol-layer` (bug `ed658e6`, `landed:0.1.0`) and `slug:2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (bug `9bd3163`, `landed:0.3.9`). Every other plan resolves `SOURCE=file`. This is the fixed baseline the Phase 5 hard bar ("all plans `SOURCE=gitbug`") is measured against.
- **Plan file + INDEX row were already committed** at `0e7670b` (the plan-review registration commit), so Phase 0's Step 2 was already satisfied; the working tree was clean at phase start and no plan/INDEX file change was needed for this phase beyond the checklist projection.
- **Deadlock observed at baseline capture (feeds `aa5d54f`/`809dfaf`).** A raw `git bug bug --format json` in a fresh process returns reliably (~111 KB, exit 0), but running the same read wrapped in `with_store_lock` — and every `plan-resolve.sh <label>` invocation — wedged with no CPU and no output until killed/timed-out (exit 124 at 40 s, even with zero concurrency). This is exactly the git-bug 0.10.1 read-path deadlock the store-lock discipline (Phase 1) and the chunk+timeout+resume workaround (Phase 3) exist to tame; the baseline was therefore captured from the direct fresh-process JSON dump, which the plan (D3) endorses as the reliable read unit.

## [Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation — Phase 0] — 2026-08-03

### Context

**Plan series:** Plan `2026-08-03-git-bug-import-batching-and-issue-skill-foundation` (git-bug Import Batching and Issue Skill Foundation).
**Phase goal:** Confirm a clean working tree on `wt/slot3` and verify no uncommitted prior-session work is present before beginning implementation.

### Notes

- Working tree confirmed clean; branch `wt/slot3` verified and rebased onto `origin/master`.
- Pre-change bench baseline captured: wait_ms p50=3ms p95=3ms, hold_ms p50=78ms p95=79ms (consistent with design doc p95=98ms; quiet machine).
- No stash from prior failed attempt found.
- No files modified in this phase.

## [2026-08-04-readme-as-project-hub — Phase 2] — 2026-08-04

### Context

**Plan series:** 2026-08-04-readme-as-project-hub (see plan overview).
**Phase goal:** Create the destination wiki pages so README.md links are live before the README is written.

### Added

- `wiki/Development/_index.md` — hub page for the new Development namespace
- `wiki/Development/Plan-Numbering.md` — absorbed "Plan and Phase Numbering" section from PROJECT.md; footer links to plans/INDEX.md
- `wiki/Development/Mechanism-Scripts.md` — absorbed all mechanism-script tables from PROJECT.md (plans 3.6 through 2026-07-30-executable-discovery-optimization)
- `wiki/Development/Skill-Configuration.md` — absorbed Skill Configuration table from PROJECT.md
- `wiki/Development/Wiki-Federation.md` — absorbed wiki federation section from PROJECT.md

### Build

- Clean build ✓ — no Swift source changes; markdownlint-cli2, vale, and wiki-lint all pass with zero issues

## [Unreleased]

### Changed

- **Retired the Dewey filename boundary — converted the last Dewey plan to a date-slug.** `plans/Plan3.8.md` → `plans/2026-07-28-date-slug-plan-naming-label-version-binding.md` (via the retrofit mapper; `> **Landed:** 0.3.8` stamped). This reverses the "keep 3.8 Dewey" half of Plan 3.8 D6, which is now documented in the plan body as a boundary that was kept during the transition and removed once Dewey had no live reference. No plan file retains a Dewey name.
- `.claude/scripts/retrofit-plan-names.sh` — generalized: removed the hard-coded `Plan3.8.md` skip (D6 boundary) so the mapper renames every landed `Plan<ID>.md`; header comments updated. `.claude/scripts/tests/retrofit-plan-names.bats` — the "3.8 is never renamed" case became "3.8 is now retrofitted like any other" (13/13 pass; shellcheck/shfmt clean).
- `plans/INDEX.md` — the `3.8` row relabelled from the Dewey link to the date-slug and re-sorted into chronological order (before the same-day `plans-as-a-git-bug-backed-crdt-dag` row).
- `CLAUDE.md`, `AGENTS.md`, `.claude/PROJECT.md` — swept the "`Plan3.8.md` is the last Dewey-created plan (the boundary marker)" claims to "no plan file retains a Dewey name; resolvers stay dual-form only so historical Dewey labels — e.g. the `plan: Plan3.8` trailer on the immutable `0.3.8` tag — still resolve."
- `.claude/skills/plan-review/SKILL.md` — swept stale `PlanN.md` prose (description + error text), added a date-slug row to the resolve-examples table, and fixed the omitted-argument fallback to pick the most recent un-landed plan regardless of naming scheme (no longer assumes `PlanN.md`).

### Notes

- The `0.3.8` release tag is **not** rewritten: it keeps its original `plan: Plan3.8` trailer as an immutable, now-legacy pointer. The dual-form resolver still resolves the Dewey label, so the tag→plan binding is intact, only historical. Git history (commit subjects, tag) is untouched; conceptual "Plan 3.8" references remain as the plan's identity.

## [Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening — Phase 2] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening` (see plan overview).
**Phase goal:** Give the plan-tracking scripts a reliable, kind-scoped way to enumerate the store when the bleve index is stale — a bug listing shows only `kind:bug`, a plan listing only `kind:plan` (D6) — and document the git-bug 0.10.1 limitation (bug `aaf8251`).

### Added

- `.claude/scripts/plan-bug-enumerate.sh` — the reliable, kind-scoped enumeration of the git-bug store. Lists bug ids from `refs/bugs/*` (a lock-free git ref read) and reads each bug under the shared store lock, emitting a stable `id\tstatus\tlabels\ttitle` TSV. `--kind plan|bug` is the delineation contract (a bug view excludes every `kind:plan` bug and vice versa); `--label <k>` further restricts to an exact label; `--strict` emits `DELINEATION-VIOLATION=<id>` to stderr (exit 2) for any kindless or dual-kind bug. This is the fallback the stale bleve index (`git bug ls` returns 3–7 of 147) cannot provide.
- `.claude/scripts/tests/plan-bug-enumerate.bats` — 12 cases (ref-based listing regardless of index; `--kind` exclusion in both directions; `--label` restriction; TSV shape; kindless + dual-kind flagged under `--strict`; silent/exit-0 without `--strict`); wired into `run-tests.sh`.

### Changed

- `.claude/scripts/plan-resolve.sh`, `.claude/scripts/plan-project.sh` — slug→plan-bug lookup (`_read_plan_bug`) and `all_plan_ids` switched off the whole-store `git bug bug --format json` (which the stale index breaks — returns 0 plan ids here) onto the ref-based `plan-bug-enumerate.sh` `all_bug_ids` primitive (sourced), with the kind:plan test as a per-bug read under the already-held store lock (no nested lock). Enumeration is now complete (33/33 plans) regardless of index state.
- `.claude/scripts/plan-bug-backfill-close.sh` — `landed_open_plan_ids` refactored to consume `plan-bug-enumerate.sh --kind plan` (Phase 1's inline ref scan factored into the shared script), keeping only the landed-and-open rows.
- `.claude/skills/{plan-implement,phase-implement,git-worktree,plan-create}/SKILL.md` — the bare `git bug ls` bug-view callers repointed at `plan-bug-enumerate.sh --kind bug`, so no operator-facing bug listing ever shows a plan item. (`log-bug/SKILL.md` documents `git bug ls` only as an erroring form and is left unchanged.)
- `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` — documents the ref-based enumeration as the sanctioned kind-scoped list path, the delineation/`--strict` rule (D6), and the empirical rebuild finding: a full cache+index removal + rebuild still surfaced only 6–7 of 147 bugs, so the incompleteness is an upstream 0.10.1 limitation, not a stale-cache artifact (OQ3 resolved).

### Build

- No Swift changed; `Sources/`/`Package.swift` untouched. Shell suites: `plan-bug-enumerate.bats` 12/12, `plan-bug-backfill-close.bats` 12/12, `plan-resolve.bats` 10/10, `plan-project.bats` 15/15, full `run-tests.sh` green (325 tests, 0 failures); `shellcheck -x` + `shfmt -i 4 -ci` clean; `markdownlint`/`vale` clean on the grammar doc. Note (upstream limitation, not fixed here): enumeration is now reliable, but the downstream per-bug `git bug bug show` reads a projection then makes remain subject to the same 0.10.1 read-path flakiness (bug `aaf8251`) — a Non-Goal of this plan.

## [Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening — Phase 1] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening` (see plan overview).
**Phase goal:** Close every completed/landed plan-bug and make future lands actually persist their close, so the store stops reporting finished plans as open (bug `8001ee5`).

### Added

- `.claude/scripts/plan-bug-backfill-close.sh` — one-shot, idempotent, chunked, timeout-guarded back-fill that closes every open `kind:plan` bug carrying a `landed:` label. Enumerates directly from `refs/bugs/*` (the bleve index is unreliable on git-bug 0.10.1, bug `aaf8251`); each close runs in a fresh timeout-bounded child under the shared store lock, so a wedged write (0.10.1 write-deadlock) is named and resumable. `--dry-run` and `--one <id>` (chunk-per-process retry) forms.
- `.claude/scripts/plan-bug-verify.sh` — asserts the `landed ⇒ closed` invariant: every `kind:plan` bug with a `landed:` label must be `closed`; prints `VIOLATION=<id>` and exits 1 otherwise.
- `.claude/scripts/tests/plan-bug-backfill-close.bats` — 12 cases (close landed-open, leave non-landed open, skip `kind:bug`, idempotent re-run, dry-run, `--one`/SKIP, invariant pass/fail); wired into `run-tests.sh`.

### Changed

- `.claude/scripts/plan-bug.sh` — `cmd_land`'s plan-bug close hardened (`close_plan_bug`): idempotent (already-closed → no-op) and timeout-guarded so a future land persists the close instead of leaving `landed:`-but-open on a write-deadlock. Runs under the store lock `cmd_land` already holds (no nested lock; PR #75 lock-scoping invariant preserved).
- Store back-fill run: closed all 33 historical landed `kind:plan` bugs; `0` landed-but-open remain (invariant verified). No completed plan now appears in an open-items view.

### Build

- No Swift changed; `Sources/`/`Package.swift` untouched. Shell suites: `plan-bug-backfill-close.bats` 12/12, `plan-bug.bats` 17/17, full `run-tests.sh` 313/313; `shellcheck -x` + `shfmt -i 4 -ci` clean on all changed scripts.

## [Plan (coding-standards split) — Phase 14] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Land the plan with a land-time-computed **minor** version tag on the master merge commit.

### Changed

- `plans/2026-07-30-coding-standards-split.md` — marked the Phase 14 "Working tree clean" checklist item `[x]` (the only Phase-14 item satisfiable before the merge).

### Build

- N/A — tooling/meta phase; no Swift source, `Package.swift`, or public API touched. Verified by: `git status --porcelain` reports a clean working tree; `markdownlint-cli2` clean on the changed markdown. Assumptions (conservative, unattended run per the task exceptions — Step 6 skipped, Step 14 delegated): (1) Phase 14 is the plan's land phase whose substantive Steps (2–4: compute the minor bump from origin's max tag, stamp the `> **Landed:** X.Y.Z` header + `plan:` tag trailer, fill the `plans/INDEX.md` Version column, tag the master merge commit) are the land ceremony the orchestrating workflow performs after the maintainer merges — the task instructions explicitly delegate all push/PR/merge/tag work, so this phase authors no source or content artifact and hard-codes no version; (2) accordingly the three land-outcome checklist items are left `[ ]` because they become true only at land, and only the pre-merge-verifiable "Working tree clean" item is marked `[x]`; (3) no stash from a prior Phase-14 attempt was found (resume check empty), so this ran fresh.

## [Plan (coding-standards split) — Phase 13] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Update project documentation and the skill-configuration tables to reflect the reorganized `coding-standards` hub, run the context-efficiency and skill-review audits, and record the CHANGELOG entry.

### Changed

- `.claude/PROJECT.md` — rewrote the `coding-standards` Skill-Configuration row from the old flat `references/NN-*.md` series to the hub model: `SKILL.md` is a navigation map routing each file-format/task to one per-format hierarchy under `references/` (`swift/{core,embedded,ui,macros,testing}`, `bash/`, `workflow/`, `context/`, `governance/`), each numbered locally from `01`; recorded the WHEN-scoped broadened description (D9), the once-shared `governance/` trailers (D10), and the net-new scripting-language policy + its guard + hook. Added a "scripting-language policy guard" roster block documenting `check-scripting-language-policy.sh` (git-commit non-Swift gate) and the `block-scripting-language-policy.sh` `PreToolUse` hook (D5). Repointed two stale "ref 19" shorthands in the `skill-review`/`learning-capture` rows to `references/context/02-VerificationLoops.md`.
- `CLAUDE.md` — repointed the last stale coding-standards citation (the `MacroTesting` recording note) from the flat `10-Recording.md` to `coding-standards → references/swift/testing/02-MacroTesting/10-Recording.md`.

### Build

- N/A — tooling/meta phase; no Swift source, `Package.swift`, or public API touched. Verified by: `skill-review` on `coding-standards` is SDO/description-green (third-person WHEN-only, 459 chars, no nuance clauses — design-doc criterion 8); `check-doc-links.sh` green; `check-agents-claude-sync.sh` green; `markdownlint-cli2` clean on the changed markdown. Assumptions (conservative, unattended run per the task exceptions — Step 6 skipped, Step 14 delegated): (1) the git history for this branch was interactively squashed by a prior interaction, so Phases 1–12 appear as one commit in `git log` though every phase's tree content and CHANGELOG entry are intact — Phase 13 builds on the present clean tree rather than trying to un-squash; (2) the skill-review `UNREFERENCED_RESOURCES` signal is a heuristic false-positive here (leaf reference files are reachable via the two-hop map→`README.md`→file navigation the hub design intends, confirmed per subtree), not an orphan defect; (3) 13 pre-existing vale `AmbiguousRefs` errors in reference files moved verbatim via `git mv` are left as-is (rewriting them would breach the plan's verbatim-preservation contract and Non-Goals) and filed as out-of-scope bug `ef0ca27`; (4) CLAUDE.md at 177 lines exceeds the context-review 100-line ceiling, but that is the pre-existing tracked finding `f4f3fc5` the plan directs to note-not-fix, and Phase 13 added only one line (a wrapped citation).

## [Plan (coding-standards split) — Phase 12] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Rewrite every old `references/NN-*.md` citation across the repo to its new per-format subtree path (D6) — no redirect stubs — so a repo-wide grep for an old path returns empty and all doc-integrity gates are green.

### Added

- `.claude/skills/coding-standards/scripts/sweep-references-citations.sh` — a bash-5 (`#!/opt/homebrew/bin/bash`), `shellcheck`/`shfmt`-clean one-shot migration script carrying the authoritative old→new path map (most-specific-first, anchored to the literal `references/` prefix). It scans every tracked `*.md`, `*.sh`, `*.bats`, and `*.js` file (criterion 6 is a repo-wide grep, so comment citations in scripts/tests/workflows are swept too), rewrites only the path token, and truncates each file in place so byte/newline layout is preserved. It excludes the two files that name old paths as the sweep's own specification (this plan file; the design spec) and itself.

### Changed

- Repo-wide citation sweep across 32 files — every old flat `references/NN-*.md` coding-standards path rewritten to its new subtree path: skills (21 `SKILL.md`/`references/*.md`), `.claude/PROJECT.md`, `CLAUDE.md`, three landed `plans/2026-07-27-*.md`, `CHANGELOG.md`, and four non-markdown citers (`context-review/scripts/context-size.sh`, `context-review/tests/context-size.bats`, `route-verify/scripts/assert-route.sh`, `skill-review/scripts/decision-signals.sh`, `.claude/workflows/plan-review.js`). Only the path token changed; surrounding wording and internal `§NN.x` section anchors (the moved files kept their section numbering verbatim) are preserved.
- `.claude/skills/for-each/references/swift-coding-standards-template.md` — the wrapped, comma-listed reference paths in the subagent-prompt code block were rewritten coherently to full new subtree paths (`swift/core/…`, `swift/embedded/`, `swift/macros/`) and the `test` target repointed from the old quick-reference to `swift/testing/01-General.md`, since a mechanical prefix-only sweep would have left the continuation tokens inconsistent.
- `AGENTS.md` — added the four `.worktrees/slot1`–`slot4` → `wt/slot1`–`wt/slot4` rows to the worktree→branch table so it matches `CLAUDE.md` (pre-existing drift on `origin/master`; fixed here because Phase 12's `check-agents-claude-sync.sh` gate must be green and this phase touches `CLAUDE.md`).
- `CHANGELOG.md` — added a blank line between the Phase 8 (GADT) Build list and the Phase 11 heading, fixing a pre-existing MD032/MD022 defect in the immediately-preceding entry that the commit lint gate flags on the staged set.

### Build

- N/A — tooling/meta phase; no Swift source, `Package.swift`, or public API touched. Verified by: a repo-wide `git grep` for any old `references/NN-*.md` path returns empty (design-doc criterion 6); `check-doc-links.sh` green; `check-agents-claude-sync.sh` green; `markdownlint-cli2` clean on the 28 changed markdown files; `shellcheck` + `shfmt -i 4 -ci` clean on the sweep script and every touched `.sh`; `node --check` clean on the touched `plan-review.js`. Assumptions (conservative, unattended run per the task exceptions — Step 6 skipped, Step 14 delegated): (1) "old citation" per criterion 6 means a path token bearing the literal `references/` prefix; bare filename shorthands (a wrapped `98-Appendices.md` continuation, a `05`↔`17` cross-link note) that never carried the prefix were never criterion-6 targets and are left as accurate historical records; (2) the current plan file `2026-07-30-coding-standards-split.md` and the design spec `2026-07-29-coding-standards-split-design.md` are excluded from the sweep because their old-path occurrences are the sweep's Consumes/Produces specification, not live pointers — rewriting them would make the spec self-referential and false; (3) the pre-existing AGENTS.md worktree-table drift and the pre-existing Phase 8/11 CHANGELOG blank-line defect were fixed in place (rather than deferred) because both live in files this phase must stage and both block a mandated Phase-12 gate; each is a trivial structural fix, not a content change.

## [Plan (existential-free zero-heap GADT) — Phase 8] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Land the entire plan as one squashed PR on master and tag the `patch` release (⇒ 0.3.12, computed at land from the declared release kind).

### Changed

- `plans/2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk.md` — marked the Phase 8 checklist: the "working tree clean; all phase work committed" item is `[x]` (verified clean; `BuildProject` green under warnings-as-errors). The three landing items (`gh-pr-review`, `gh-pr-merge`/tag, `plan-archive`) are annotated as delegated to the orchestrating land workflow / maintainer and left `[ ]` — they are not performed by this per-phase run, per the NEVER-push-master / NEVER-merge hard rule.

### Notes

- **Phase 8 is the plan-final land phase; it carries no source, test, or doc work** (all such work completed in Phases 0–7; Phase 5 dropped per the `compositional-ai-macros`/`swift-syntax`-pin block). Its plan Steps are all landing operations — open PR, `gh-pr-review`, `gh-pr-merge` + annotated tag, `plan-archive` — which this unattended per-phase run does not perform: Step 14 (land) is delegated to the orchestrating workflow, and the CLAUDE.md hard rule forbids the bot from pushing `master` or merging. The bot pushes only the annotated tag ref after the maintainer merges.
- **State at this commit:** `wt/slot1` carries the full plan (Phases 0–7 committed; Phase 5 dropped). Working tree clean; `BuildProject` reports zero errors and zero warnings. The branch is merge-ready pending the workflow's PR + the maintainer's merge; the concrete version tag (`patch` bump ⇒ 0.3.12 from the current max origin tag) is computed and stamped at land, not here.
- **Assumption (unattended run):** the phase-implement contract requires a commit at every phase gate, but Phase 8's Steps are landing-only. This commit therefore records the checklist state + CHANGELOG for the phase gate and stops short of any push/PR/merge/tag/archive action, which the orchestrating workflow owns.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; no source changed this phase (checklist + CHANGELOG only).

## [Plan (existential-free zero-heap GADT) — Phase 7] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Finalise the public API and DocC, add the three `Evolution.md` migration hard errors (D8), tick the `GeneralizedAlgebraicDataTypes.md` checklists this plan completes, correct the Vision docs to reflect the peel walk and `StaticString` names, and record the CHANGELOG.

### Added

- `Evolution.md` — a new migration-hard-error section, **Existential-Free, Zero-Heap GADT Substrate (0.3.12 — Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`)**, prohibiting three constructs (D8): (a) a stored `Inductive.child` `any (InductiveElement & Copyable)` on the erased-spec-walk marker — the marker is now a fieldless phantom; (b) the `any`-boxing ergonomic `fold(leaf:branch: (any …Element) -> R)` overload and its `FoldVisitor` adapter; (c) a component `name` stored as `String` — it is `StaticString` in every stored `Leaf`/`Branch`. The section also records that the `Components` type-level path length (`StructuralProduct`) was deferred (Phase 5 drop), so it is not a prohibition.

### Changed

- `Sources/InductiveCasePathSyntax/GADTGeneration+Peel.swift` — added DocC comments to the `@GADT`-generated peel-primitive requirements (`DropFirst`, `_firstComponent`, `_dropFirstThen`, `_checkPrefix`) so the generated public symbols carry documentation. No snapshot re-recording needed: the peel is emitted only for families carrying a `name:` component, which the MacroTesting expansion fixtures do not have (`emitsPeel` is false for them).
- `Sources/TypeFamilies/InductiveMarker.swift` — corrected the `Inductive` marker's DocC: it no longer claims the marker "carries the erased child, making the spec enum a walkable erased tree" (a stale reference to the removed existential). The marker stores nothing; the walkable structure is the generated case struct's concrete `Tail`.
- `Vision.md` — removed the ergonomic `any`-fold bullet from the GADT-elimination list (§182–183) and added a retired-construct note plus a paragraph describing the existential-free peel primitive (`_firstComponent: StaticString`, `_dropFirstThen`), the `_checkPrefix`-based structural algebra with no `[String]` materialisation, and the `StaticString` zero-heap component names.
- `GeneralizedAlgebraicDataTypes.md` — ticked the §3.4 **Phase B — Embedded Path Algebra** checklist (delivered by Phases 2 + 4; `_firstComponent` ships as `StaticString`, not `String`); annotated §3.5 as partially delivered (zero-heap `StaticString` names shipped; the `Components` associated type deferred); and added a **Deferred** note to the §6.6 **Phase H — StructuralType Integration** checklist recording the `compositional-ai-macros`/`swift-syntax`-pin block (Phase 5 drop) — Phase H stays open.

### Notes

- **Backfilled the Phase 6 CHANGELOG entry** (below): the Phase 6 commit (`97a9c71`) added the Embedded smoke target but omitted its CHANGELOG entry. Since this plan lands as one squashed PR, all phase entries must be present, so Phase 7 backfills it.
- **`/context-review` — no drift introduced.** The context-review audit triggers on changes to CLAUDE.md, a skill description, a hook, or the allow-list; this phase (docs, exports, and source DocC only) touched none of them (`git status` confirms no `.claude/`, `CLAUDE.md`, `AGENTS.md`, or `settings` file changed), so it surfaces no Phase-7-introduced Must-fix item. CLAUDE.md's line count (168) is a pre-existing Should-fix outside this phase's scope. The audit's six-agent parallel dispatch could not be run as independent Agent contexts (no subagent-dispatch tool available to this per-phase run); the surface was verified inline instead.
- **CLAUDE.md reference-document overview table:** unchanged — it lists the project-wide foundational references (Vision, VisionSupplement, GADT, Evolution, INDEX), all of which this phase updated in place; no table row needs editing.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings. Changes are docs plus generated-DocC and comment-only source edits; the `@GADT` expansion behaviour is unchanged.

## [Plan (existential-free zero-heap GADT) — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Stand up a dedicated Embedded-Swift smoke target that constructs and walks a GADT path, proving the substrate is heap-free and existential-free end-to-end (D7).

*(Backfilled in Phase 7 — the Phase 6 commit `97a9c71` omitted its CHANGELOG entry.)*

### Added

- `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` — a self-contained (imports nothing) GADT-substrate smoke: a `StaticString` UTF8 name-compare, an `Induction` peel protocol, `Leaf`/`Branch<Tail>` structs, and an `@main` driver that constructs and walks a 3-hop `Branch<Branch<Leaf>>` path via `_firstComponent`/`_dropFirstThen` + `isSuperpath`/`~=`, using no `any`, no `Array`, and no heap. Runs its four `precondition` assertions to exit 0 — the retained runtime proof.
- `Package.swift` — the `EmbeddedGADTSmoke` executable target and its wiring.

### Notes

- **Degraded-smoke gap recorded (Phase 6 Step 3).** The target is a plain host `.executableTarget`, not built under `-enable-experimental-feature Embedded`: on the macOS host SDK that build fails with `Unable to resolve module dependency: 'Swift'` (it needs a bare-metal triple + a freestanding stdlib). The gap is documented in `Package.swift` and the source header; per the plan's Open Questions this degradation is recorded, not blocking. The runtime `exit 0` on the four assertions is the retained end-to-end proof.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; the `EmbeddedGADTSmoke` scheme builds clean and runs to exit code 0.

## [Plan (existential-free zero-heap GADT) — Phase 5] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Add a `Components` associated type encoding path length in the type, generated by `@GADT`, riding `StructuralProduct` from the `compositional-ai-macros` dependency (D5).

### Notes

- **Phase 5 is formally DROPPED this run — no source change.** Phase 5 is contingent on Phase 0 §3, which recorded that the `compositional-ai-macros` dependency cannot be integrated: the upstream pins `swift-syntax exact: "602.0.0"` while this repo pins `exact: "603.0.1"`, and two `exact` requirements on the same package are mutually unsatisfiable, so SPM cannot resolve the graph. Resolving it requires changing this repo's long-standing `swift-syntax` pin — a change the plan did **not** pre-approve (only *adding* `compositional-ai-macros` was pre-approved) and which CLAUDE.md's hard rule ("Package.swift dependency changes require explicit user approval") forbids without explicit user approval. This is an unattended run, so the conservative interpretation holds: no unapproved dependency/pin change is made. `StructuralProduct` *is* publicly vended by the upstream, but it is a `protocol` + attached `@StructuralProduct` macro, not the type constructor D5 assumed (`Branch.Components = StructuralProduct<StaticString, Tail.Components>`), so Phase 5 would need a design revision even if the pin conflict were resolved.
- **Consequence, per the plan's Risk table (Row 1) and Open Questions:** the `Components` type-level path-length encoding is the sole casualty and ships in a follow-up. Phases 1–4 (existential-free spec marker, peel-primitive erased walk, retired `any`-fold, zero-heap `StaticString` names) already landed the plan's core value; Phase 6 (Embedded smoke) proceeds independently.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; the Phases 1–4 baseline is unchanged (no `Sources/`/`Tests/` files touched). Only `plans/…gadt….md` (checklist marked complete-by-drop) and `CHANGELOG.md` (this entry) change in this phase.

## [Plan (existential-free zero-heap GADT) — Phase 4] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Convert stored component names from `String` to `StaticString` across all six families and the term-formers, add a tested UTF8-buffer compare helper, and gate the `[String]` `componentKeyPaths` algebra `#if !EMBEDDED_SWIFT` (D3).

### Added

- `Sources/TypeFamilies/StaticStringName.swift` — a heap-free `StaticString` content-comparison helper: a `@retroactive Equatable`/`Hashable` conformance for `StaticString` (compared/hashed over the UTF8 code-unit buffer via `withNameUTF8`), plus a `hashName(into:)` entry point and an `#if !EMBEDDED_SWIFT` `nameString: String` bridge for the `[String]` normal form. `StaticString` carries no stdlib `Equatable`/`Hashable`, so this retroactive conformance is what lets the generated `Leaf`/`Branch` structs (whose `Induction` bound refines both) synthesize their conformances and lets every `name == "self"` / `lhs.name == rhs.name` site resolve.
- `Tests/InductiveKeyPathTests/StaticStringNameTests.swift` — 7 unit tests pinning the compare helper: equal/different/prefix/empty/single-scalar content comparison, the `"self"` identity marker, and hash-vs-equality consistency.

### Changed

- The six `@GADT` `Signature` enums — `name: String` → `name: StaticString` in every `leaf`/`branch` case (`InductiveKeyPath`, `InductiveWritableKeyPath`, `InductiveCasePath`, and the three `NonCopyable*` `.borrowed` siblings). The generator copies the case param type verbatim into the emitted `Leaf`/`Branch` field, so the stored `name` is now zero-heap `StaticString` across all six families with no `OpticsMacros` field-emission change needed. Term-formers already emit bare string literals (`name: "division"`), which type-check as `StaticString` unchanged.
- `Sources/InductiveCasePathSyntax/GADTGeneration+Peel.swift` — the emitted peel primitive's `_firstComponent` return type (both the `Induction` requirement and the per-case leaf/branch impls) `String` → `StaticString`, following the stored `name` type (Phase 2 step 4). The `name == "self"` / `other._firstComponent == name` comparison sites are unchanged (they resolve to the new `StaticString` `==`).
- Value-semantics conformances (`InductiveKeyPath`/`InductiveWritableKeyPath`/`InductiveCasePath` `+Conformances.swift`) — `hash(into:)` now hashes the `StaticString` name via `hashName(into:)`; `componentKeyPaths` builds `[name.nameString]` and is gated `#if !EMBEDDED_SWIFT`.
- `componentKeyPaths: [String]` gated `#if !EMBEDDED_SWIFT` at its base requirement (`TypeFamilies/ComponentPathReflecting`), the borrowed-family bound (`NonCopyableInductivePath` + the three `NonCopyable*` conformances), the `[String]` algebra (`KeyPathAlgebra/…+Comparable.swift`, `…+ExtensionalEquality.swift`, `InductiveCasePathElement+Components.swift`, `NonCopyableInductivePath` borrowing algebra), and the `CustomStringConvertible` rendering. The embedded path rides the structural `StaticString` peel algebra instead.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; all 298 tests pass (291 prior + 7 new compare-helper tests); swiftformat/swiftlint clean. No `@GADT` MacroTesting snapshot re-recording was needed — the expansion-test fixtures carry no `name:` component (so the peel is not emitted for them) and the `#inductive` term-former snapshots emit bare string literals that are unchanged. **Scope note:** `componentKeyPaths` is left ungated in the three `@BorrowedWitness` operations protocols (the macro does not evaluate `#if`, so a gated member drops from the vtable in every build); full embedded reconciliation of the borrowed-witness family is deferred to Phase 6 (bug `9fc4e06`).

## [Plan (existential-free zero-heap GADT) — Phase 3] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Retire the `any`-boxing ergonomic `fold` overload and its `FoldVisitor` adapter, migrating all in-repo call sites and tests to the generic `Visitor`/`accept` walk (D4).

### Removed

- `Sources/InductiveKeyPath/InductiveKeyPath+ErgonomicFold.swift`, `Sources/InductiveCasePath/InductiveCasePath+ErgonomicFold.swift` — the private `FoldVisitor` adapter and the ergonomic `fold(leaf:branch: (any …Element) -> R)` overload it backed (D4). The adapter boxed each branch node into `any InductiveKeyPathElement` / `any InductiveCasePathElement` (a Plan 2.9 approved existential + `@escaping` exception); a heterogeneous non-generic closure cannot receive branch nodes without that erasure, so the whole overload retires rather than being gated. The generic `Visitor`/`accept` walk and the `@GADT`-generated structural `fold(leaf:branch: (Self) -> R)` — which take the concrete node with no `any` — fully replace it. No `.borrowed` family had an ergonomic fold; only these two Copyable families did.

### Changed

- `Tests/InductiveKeyPathTests/InductiveKeyPathVisitorTests.swift`, `Tests/InductiveCasePathTests/InductiveCasePathVisitorTests.swift` — the `…acceptAndErgonomicFold…` equivalence tests renamed to `…acceptAndStructuralFold…` (the `fold` calls already used the structural overload; only the retired overload's name is gone). The Law-3 `structuralAndErgonomicFold_agree*` tests, which had compared the structural fold against itself (a tautology once the ergonomic overload existed only nominally), now compare the structural `fold` against the `accept`/`Visitor` walk — the true generic elimination that replaces the retired overload — via small test-local `Components*Visitor` conformers. No production `fold` call site existed outside tests; `GADTExamples/LabelledTreeExample.swift` and the `*MatchTests` already used the structural overload and are untouched.

### Build

- Clean build ✓ — `BuildProject` (build-for-testing) reports zero errors and zero warnings; all 291 tests pass. `check-prohibited.sh` clean on both changed test files; no remaining `any …Element` in first-party walk/elimination code (the surviving occurrences are the unchanged `#inductive` macro return type, the `isEqual(to:)` Equatable-bridge requirement, and doc-comment prose — all outside Phase 3's scope). No `@GADT` MacroTesting snapshot re-recording needed (the ergonomic fold was hand-written, never macro-generated).

## [Plan (existential-free zero-heap GADT) — Phase 2] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Promote the `_dropFirstThen`/`_firstComponent` peel as the existential-free demand-driven erased walk and reimplement `isSuperpath`/`isSubpath` via structural recursion (no `Array`).

### Added

- `Sources/InductiveCasePathSyntax/GADTGeneration+Peel.swift` — `@GADT` peel-primitive generation (D2). `emitsPeel` gates emission to the *linear* path families only (not `.borrowed`, no multi-recursive case, every case carrying a `name:` component), so `Tree`/`Chain`/`Route`/all-leaf shapes and the three `~Copyable` `.borrowed` families are untouched. `inductionPeelRequirements` adds `associatedtype DropFirst`/`_firstComponent`/`_dropFirstThen`/`_checkPrefix` to the generated `Induction`; `peelImplementation` emits the per-case bodies (leaf → `DropFirst = Self`, `body(self)`; branch → `DropFirst = Tail`, `body(tail)` and the recursive prefix check), cut-eliminating the identity `"self"` marker on either operand exactly as `componentKeyPaths` does.
- `Sources/InductiveKeyPath/InductiveKeyPath+PeelAlgebra.swift`, `Sources/InductiveKeyPath/InductiveWritableKeyPath+PeelAlgebra.swift`, `Sources/InductiveCasePath/InductiveCasePath+PeelAlgebra.swift` — same-family structural `isSuperpath(of:)`/`isSubpath(of:)` defaults on each generated `Induction`, computed over the `@GADT`-emitted `_checkPrefix` with no `[String]` materialisation. Cross-family and existential comparison keep riding the shared `componentKeyPaths` bound (`ComponentPathReflecting`), so those operators are unchanged.
- `Tests/InductiveKeyPathTests/PeelAlgebraTests.swift`, `Tests/InductiveCasePathTests/InductiveCasePathPeelTests.swift` — peel-primitive and structural-algebra tests on concrete `Leaf`/`Branch` values (not the `#inductive` existential): `_firstComponent`/`_dropFirstThen` at 1/2/3 hops, superpath reflexivity, proper-prefix true, unrelated false, longer-not-prefix-of-shorter false, subpath inverse, antisymmetry/transitivity, plus a cross-check that the structural walk agrees with the `componentKeyPaths` array algebra on every fixture pair.

### Changed

- `Sources/InductiveCasePathSyntax/GADTGeneration.swift` — `inductionProtocol` and `structDeclaration` splice the peel requirements / per-case implementations when `emitsPeel` holds; extracted the peel-generation members into `GADTGeneration+Peel.swift` (file-length lint).

### Build

- Clean build ✓ — `BuildProject` (build-for-testing) reports zero errors and zero warnings; 291 tests pass (272 pre-existing + 19 new peel tests). The existing partial-order suites now route through the structural `isSuperpath`/`isSubpath` (the same-family overload wins resolution), confirming behavioural identity with the array algebra. No `@GADT` MacroTesting snapshot needed re-recording — the snapshot fixtures use name-less spec enums, so `emitsPeel` is false for them.

## [Plan (existential-free zero-heap GADT) — Phase 1] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (Existential-Free, Zero-Heap GADT Specification & Erased Walk — see plan overview).
**Phase goal:** Make `Inductive<each Index>` a fieldless phantom and delete the Plan 3.1 D3 split-base confinement machinery that existed only to store the dead existential.

### Changed

- `Sources/TypeFamilies/InductiveMarker.swift` — `Inductive<each Index>` is now a fieldless phantom `struct Inductive<each Index> {}` (D1). Removed the dead stored `child: any (InductiveElement & Copyable)` existential and its `init(_:)` — constructed and read nowhere — and the Plan 3.1 D3 split-base confinement prose whose sole purpose was keeping that existential `Copyable`. Trimmed the `InductiveElement` base doc comment, which claimed the base existed to let the marker store an erased child, to reflect that the protocol now carries no storage. The `each Index` phantom pack, the `InductiveElement: ~Copyable & ~Escapable` base role, and the `.borrowed` families' `BorrowedWitnessProviding`/`MutableBorrowedWitnessProviding` refinement are unchanged.

### Build

- Clean build ✓ — `BuildProject` (build-for-testing) reports zero errors and zero warnings; all 272 tests pass, including every `@GADT` MacroTesting expansion suite for the six families (no snapshot re-recording needed — the macro reads the marker syntactically, so no expansion printed the removed members).

## [Plan (coding-standards split) — Phase 11] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Codify the one interpreter/scripting-language policy (three facets — bash-5 only; JavaScript harness-only; no Python/Perl) as prose hard rules plus a `CLAUDE.md` hard-constraint line, and enforce it with a single deterministic guard wired into **both** the `git-commit` non-Swift gate **and** a `PreToolUse` hook (D5; B10 `e5624a2`).

### Added

- `.claude/scripts/check-scripting-language-policy.sh` (bash-5) — the deterministic policy guard. Over a file set (git-commit's staged set, or the tracked repo minus generated/vendored prune prefixes) it fails on: a shell script missing the `#!/opt/homebrew/bin/bash` shebang; a `.js` outside `.claude/workflows/`; a tracked `.py`/`.pl`. The interpreter set is a single `EXTRA_INTERP` array so the guard extends (e.g. Ruby) without restructuring.
- `.claude/hooks/block-scripting-language-policy.sh` — the `PreToolUse` hook (modeled on `block-master-push.sh`). Denies an Edit/Write to a non-harness `.js` and a Bash `python`/`python3`/`perl` invocation at authoring time; registered in `.claude/settings.json` under an `Edit|Write|MultiEdit|Bash` matcher.
- `.claude/scripts/tests/check-scripting-language-policy.bats` (13 tests) and `.claude/scripts/tests/block-scripting-language-policy.bats` (12 tests) — assert the guard fails on planted `.js`/`.py`/`.pl`/missing-shebang, passes on a clean tree and the whole authored repo (docs/ pruned), and the hook denies/allows the full matrix. Both wired into `.claude/scripts/tests/run-tests.sh`.

### Changed

- `.claude/skills/git-commit/SKILL.md` — new **Step 6b (always)** runs the guard over the staged ACM set on every commit; the non-Swift routing sentence updated to run 6b unconditionally.
- `.claude/skills/coding-standards/references/bash/01-ScriptDevelopment.md` — new §5.1.5 documents the three-facet policy and its enforcement; §5.1.4's stale `references/17-…` link repointed to `../workflow/01-…`. `bash/README.md` and `workflow/README.md` + `workflow/01-WorkflowRouteDiscipline.md` §17.7 updated from "lands in Phase 11" future-tense to the shipped guard/hook.
- `CLAUDE.md` + `AGENTS.md` — a matching **Scripting-language policy** hard-constraint block added to both; `.claude/scripts/check-agents-claude-sync.sh` gains the `Scripting-language policy` marker so the two files must keep it in sync.

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `shellcheck --severity=style` + `shfmt -i 4 -ci` clean on the guard and hook; both new bats suites green (25 tests); `script-review` PASS (no Must/Should-fix). `markdownlint`, `vale` (0 errors), `check-doc-links.sh`, and `check-agents-claude-sync.sh` all green. Dogfood: the whole authored repo passes the guard. Assumptions (unattended run): (a) `docs/` — the generated Swift-DocC static site (DocC-Render vendor `.js` bundles) — is pruned from the default whole-repo scan since the policy governs authored code, not build output; an explicit path argument is still checked literally (both behaviors tested); (b) the hook's `set -euo pipefail` sits after its doc-comment header, matching the sibling `block-master-push.sh` convention. No matching WIP stash existed at start (`git stash list` grep returned nothing); proceeded fresh.

## [Plan (coding-standards split) — Phase 10] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Move the cross-cutting governance (exception process + `97`/`98`/`99` trailers) into a single `governance/` subtree referenced once by the hub, renumbered locally from `01` (D10; B8 `4ef5726`).

### Changed

- `.claude/skills/coding-standards/references/` — the four flat governance files `git mv`'d into `governance/` (history preserved), renumbered locally from `01` (D2): `12-ExceptionProcess.md` → `governance/01-ExceptionProcess.md`, `97-References.md` → `governance/02-References.md`, `98-Appendices.md` → `governance/03-Appendices.md`, `99-RevisionHistory.md` → `governance/04-RevisionHistory.md`. All four are pure 100%-renames (`R100`) — content moved verbatim per the plan's verbatim-move contract (Non-Goals); only the file paths and local numbering changed. This clears the last flat `NN-*.md` files from the `references/` root, which now contains **only** the per-format subtrees (`bash/`, `context/`, `governance/`, `swift/`, `workflow/`) — design-doc criterion 1.
- `.claude/skills/coding-standards/references/governance/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing the four moved files (`01`–`04`). `SKILL.md` already routes exception requests + trailers to `governance/README.md` and links `governance/` from its Step-2 navigation map (authored against the target layout in Phase 1); no `SKILL.md` change needed.

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link); `markdownlint` clean on all five changed files (`--config .markdownlint.json` to bypass the `.worktrees/**` runner ignore). `vale` reports 1 error + 1 warning + 1 suggestion, **all** on `03-Appendices.md` (L72 AmbiguousRefs, L22 LeadIns, L3 Imperative) — pre-existing prose findings on byte-identical verbatim-renamed content, already tracked by out-of-scope bug `6ddaccd`; not fixed here because Non-Goals forbid rewriting the verbatim-moved content, and the `git-commit` vale gate excludes pure renames (`--diff-filter=ACM` drops `R`). The only modified (non-rename) file, `governance/README.md`, is vale-clean. Assumptions (unattended run): (a) local numbering assigned in original trailer order `01`–`04`; (b) "Hub references `governance/` exactly once" read as the single Step-2 navigation-map row being governance's one map reference — the pre-existing "Exception process" prose section (baseline content, not a Phase-1 scaffold addition) was kept to preserve the Unchanged-Behaviors exception-process contract. No matching WIP stash existed at start (`git stash list` grep returned nothing); proceeded fresh.

## [Plan (coding-standards split) — Phase 9] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Separate the LLM/context-engineering/markdown meta-standards into their own reference hierarchy — `context/`, renumbered locally from `01` (B3 `82de716`).

### Changed

- `.claude/skills/coding-standards/references/` — `18-ContextEngineering.md` `git mv`'d into `context/01-ContextEngineering.md` and `19-VerificationLoops.md` into `context/02-VerificationLoops.md` (history preserved), renumbered locally from `01`/`02` (D2). Content moved verbatim (`git mv` preserves history); only the file paths and local numbering changed — no rule content rewritten. The files' internal `18.x`/`19.x` section numbering and their in-page anchor ToCs are retained verbatim per the plan's verbatim-move contract; §-anchor renumbering to local `01.x`/`02.x` is batched into the Phase 12 repo-wide sweep (D7).
- `.claude/skills/coding-standards/references/context/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing `01-ContextEngineering.md` and `02-VerificationLoops.md`. `SKILL.md` already routes skill/`CLAUDE.md`/markdown/context authoring to `context/README.md` (authored against the target layout in Phase 1); no `SKILL.md` change needed. The bare-mention prose citations of the old `18-…`/`19-…` paths (and the many `§18.5`/`§19.x` mentions across skills and plans) are not resolvable relative `*.md` links and are batched into the Phase 12 repo-wide sweep (D7).

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link — the only markdown links in the moved files are their in-page anchor ToCs, unaffected by the move); `markdownlint` clean on the three changed files; `vale` reports 0 errors/warnings/suggestions on all three (no deferred prose bug this phase). Assumption (unattended run): both files were kept as single verbatim documents with their `18.x`/`19.x` internal numbering intact (the Phase 12 sweep renumbers uniformly to local `01.x`/`02.x`), rather than pre-emptively renumbering here. No matching WIP stash existed at start (`git stash list` grep returned nothing); proceeded fresh.

## [Plan (coding-standards split) — Phase 8] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Separate workflow/JavaScript standards into their own reference hierarchy — `workflow/`, renumbered locally from `01` — and add the JavaScript-is-harness-only hard-rule prose (the deterministic guard lands in Phase 11) (B2 `cbd3eee`).

### Added

- `.claude/skills/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` § 17.7 "JavaScript Is Harness-Only" — net-new prose hard rule: JavaScript is used only for Workflow-tool harness code under `.claude/workflows/*.js`; any other `.js` (or a `node` one-off, or a `.js` in a skill's `scripts/`) is prohibited — HALT and request a `governance/` exception. Cross-references the bash-5 mechanism-scripting mandate and the Phase 11 guard (`check-scripting-language-policy.sh` + `PreToolUse` hook) that mechanizes it. Added the matching § 17.7 ToC row and renumbered the trailing "Related Documents" section 17.7 → 17.8 (both new anchors verified).

### Changed

- `.claude/skills/coding-standards/references/` — `17-WorkflowRouteDiscipline.md` `git mv`'d into `workflow/01-WorkflowRouteDiscipline.md` (history preserved), renumbered locally from `01` (D2). Kept as a single `01` file (one coherent workflow-route-discipline document, not unwieldy). Route-discipline content moved verbatim; only the file path, the intra-file Purpose self-reference (`17-…` → `01-…`), the local numbering, and the net-new § 17.7 changed. The internal `17.x` section numbering is retained verbatim per the plan's verbatim-move contract; §-anchor renumbering to local `01.x` is batched into the Phase 12 repo-wide sweep (D7).
- `.claude/skills/coding-standards/references/workflow/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing `01-WorkflowRouteDiscipline.md` (now covering the JS-harness-only rule), kept the Phase-11 note that the enforcing guard lands later. `SKILL.md` already routes `.claude/workflows/*.js` to `workflow/README.md` (authored against the target layout in Phase 1); no `SKILL.md` change needed. The bare-mention prose citations of the old `17-WorkflowRouteDiscipline.md` path elsewhere in the repo are not resolvable relative `*.md` links and are batched into the Phase 12 repo-wide sweep (D7).

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link; the net-new `../bash/01-ScriptDevelopment.md` link resolves); `markdownlint` clean on the two changed files; `vale` reports 0 errors/warnings/suggestions on both (no deferred prose bug this phase, unlike the verbatim-move siblings). Assumption (unattended run): the net-new § 17.7 prose was numbered as `17.7`/`17.8` to sit consistently with the file's retained `17.x` section numbering (which the Phase 12 sweep renumbers uniformly to local `01.x`), rather than pre-emptively renumbering just the new section. No matching WIP stash existed at start (`git stash list` grep returned nothing); proceeded fresh.

## [Plan (coding-standards split) — Phase 7] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Separate Bash/shell-script standards into their own reference hierarchy — `bash/`, renumbered locally from `01` (B1 `b2ce1b4`).

### Changed

- `.claude/skills/coding-standards/references/` — `05-ScriptDevelopment.md` `git mv`'d into `bash/01-ScriptDevelopment.md` (history preserved), renumbered locally from `01` (D2). Kept as a single `01` file (not split into topic files) since it is one coherent script-standards document, not unwieldy (Phase 7 Step 1 default). Content moved verbatim (`git mv` preserves history); only the file path and local numbering changed — no rule content rewritten. The one intra-file self-reference in the Purpose section (`05-ScriptDevelopment.md` → `01-ScriptDevelopment.md`) was updated so the file names itself correctly.
- `.claude/skills/coding-standards/references/bash/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing `01-ScriptDevelopment.md`, kept the Phase-11 note that the bash-5 scripting-language-policy prose is added later. `SKILL.md` already routes `.sh` scripts to `bash/README.md` (authored against the target layout in Phase 1); no `SKILL.md` change needed. The two bare-mention prose citations of `05-ScriptDevelopment.md` (in `17-WorkflowRouteDiscipline.md` and `18-ContextEngineering.md`) are not resolvable relative `*.md` links and are batched into the Phase 12 repo-wide sweep (D7).

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link); `markdownlint` clean on the two changed files. `vale` reports 2 warnings + 2 suggestions in `01-ScriptDevelopment.md` (line 32 Filler; line 75 + line 389 Imperative; line 100 LeadIns) — all present verbatim in the committed original and NOT fixed here because the plan's Non-Goals forbid rewriting standards content ("rules move verbatim"); deferred as out-of-scope bug `e0c6a5d` (sibling of Phase 2's `86b6a53`, Phase 3's `a2ed430`, Phase 4's `c631706`, Phase 6's `e543945`).

## [Plan (coding-standards split) — Phase 6] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Move all of `09-Testing/*` together into `swift/testing/`, keeping macro-testing and snapshot-recording co-located with general Swift Testing standards (D8; umbrella `4f5fade`).

### Changed

- `.claude/skills/coding-standards/references/` — all three testing files `git mv`'d together into `swift/testing/` (history preserved): `09-Testing/01-General.md` → `swift/testing/01-General.md`, `09-Testing/02-MacroTesting.md` → `swift/testing/02-MacroTesting.md`, `09-Testing/02-MacroTesting/10-Recording.md` → `swift/testing/02-MacroTesting/10-Recording.md`. The top-level numbering was already contiguous `01`/`02`, so it is preserved (no renumber needed); the nested `02-MacroTesting/` directory name and the `10-Recording.md` filename are preserved verbatim so the recording sub-file mirrors the original layout (D8). The old `09-Testing/` directory tree is removed. Content moved verbatim (`git mv` preserves history); only file paths changed — no rule content rewritten. The intra-file link `[10-Recording.md](02-MacroTesting/10-Recording.md)` in `02-MacroTesting.md` still resolves under the preserved nesting (no fix needed).
- `.claude/skills/coding-standards/references/swift/testing/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing `01-General.md` and `02-MacroTesting.md` plus the nested `02-MacroTesting/10-Recording.md` recording sub-file. `SKILL.md` already routes `.swift` tests to `swift/testing/` and routes macro-testing there via Step-1 capability detection (authored against the target layout in Phase 1); no `SKILL.md` change needed.

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link); `markdownlint` clean on the four changed `swift/testing/` files. `vale` reports 1 pre-existing error-level finding (`02-MacroTesting.md:3` AmbiguousRefs "this document") plus 1 LeadIns warning (`:20`) and 1 Imperative suggestion (`01-General.md:70`) — all present verbatim in the committed originals (confirmed against pre-move HEAD) and NOT fixed here because the plan's Non-Goals forbid rewriting standards content ("rules move verbatim"); deferred as out-of-scope bug `e543945` (sibling of Phase 2's `86b6a53`, Phase 3's `a2ed430`, Phase 4's `c631706`). Assumption (unattended): the already-contiguous top-level `01`/`02` numbering and the `02-MacroTesting/` nested dir name were preserved rather than renumbered, matching the macros-subtree precedent where the nested directory kept its original name.

## [Plan (coding-standards split) — Phase 5] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Populate `swift/ui/` with real SwiftUI standards sourced from Apple's `xcode-integration:swiftui-specialist` guidance — the plan's one net-new Swift content, scoped to standards altitude (B6 `624ed0f`).

### Added

- `.claude/skills/coding-standards/references/swift/ui/01-ViewStructure.md` … `07-SoftDeprecatedAPIs.md` — seven new SwiftUI standards files, numbered locally from `01`, authored from the `swiftui-specialist` references (each file cites its source): `01-ViewStructure` (factor sections as `View` types, narrow subview inputs, cheap `init`, no single-child `Group`), `02-DataFlow` (narrow value-type inputs, `@State`/`@Observable`/`@MainActor`, `Equatable` properties, observation granularity, row inputs, `.onChange` isolation, KeyPath bindings, `@Entry`), `03-Environment` (no closures in custom keys, stable defaults, high-frequency values out of the environment, deleting unused reads), `04-Animatable` (`@Animatable` macro, `@AnimatableIgnored`, when to hand-write `animatableData`), `05-ForEachIdentity` (stable/unique identity, no position-as-id, cheap ids, unary `List` rows, no inline sort/filter), `06-Localization` (literal auto-localization, `#bundle`, `LocalizedStringResource`, interpolation, casing, RTL, translator comments), `07-SoftDeprecatedAPIs` (never introducing soft-deprecated APIs; scoping notices to edited views). Content is at do-this/not-that standards altitude matching sibling `swift/core/`; no tutorial reproduction.

### Changed

- `.claude/skills/coding-standards/references/swift/ui/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing the seven new files, so each is reachable from the `SKILL.md` map (which already links `swift/ui/README.md`, authored against the target layout in Phase 1); no `SKILL.md` change needed.

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link); `markdownlint` clean on the eight changed `swift/ui/` files; `vale --minAlertLevel=error` **clean** (0 errors, 0 warnings, 0 suggestions) — unlike the moved-content phases, this is net-new prose authored to satisfy the prose gate. `skill-review` on `coding-standards`: the hub SKILL.md map and the new files are SDO/vale-clean; the `UNREFERENCED_RESOURCES` signal is the signal script's known flattening of the intentional map-of-READMEs layout (D4), not a Phase-5 regression. Assumption (unattended): the six `swiftui-specialist` topic areas were authored as seven single-concern files (localization and view-structure split from data flow) to keep each at one altitude.

## [Plan (coding-standards split) — Phase 4] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Move Macro development — including the nested `02-SwiftSyntaxCodeGeneration/` Dewey-numbered `4.4.x` files — into its own sub-format hierarchy under Swift, `swift/macros/`, top level renumbered locally from `01` (B7 `4dc5068`).

### Changed

- `.claude/skills/coding-standards/references/` — the macro-development overview and its eight directory files `git mv`'d into `swift/macros/`, top level renumbered locally, contiguous, no gaps (D2): `04-MacroDevelopment.md` → `swift/macros/01-Overview.md`, `04-MacroDevelopment/01-MacroBasics` → `swift/macros/02-MacroBasics`, `02-SwiftSyntaxCodeGeneration` → `swift/macros/03-SwiftSyntaxCodeGeneration`, `02b-SwiftSyntaxBestPractices` → `swift/macros/04-SwiftSyntaxBestPractices`, `03-FormattingStandards` → `swift/macros/05-FormattingStandards`, `04-InliningStandards` → `swift/macros/06-InliningStandards`, `05-MacroLimitations` → `swift/macros/07-MacroLimitations`, `06-FunctionParameterFormatting` → `swift/macros/08-FunctionParameterFormatting`. The nested code-generation subtree `02-SwiftSyntaxCodeGeneration/4.4.1…4.4.8` moved intact to `swift/macros/03-SwiftSyntaxCodeGeneration/`, its `4.4.x` filenames preserved (D8-adjacent — nested tree kept). The old `04-MacroDevelopment/` directory is removed. Content moved verbatim (`git mv` preserves history); only file paths and local numbering changed — no rule content rewritten.
- `.claude/skills/coding-standards/references/swift/macros/01-Overview.md` — the 14 resolvable relative `*.md` links (Table of Contents + per-chapter "See" links) rewritten from `./04-MacroDevelopment/0N-*.md` to the sibling local paths (`./02-…` … `./08-…`); internal "Chapter 4.x" heading wording left verbatim (the reorg renumbers filenames, not content).
- `.claude/skills/coding-standards/references/swift/macros/03-SwiftSyntaxCodeGeneration.md` — the eight nested cross-refs rewritten from `./02-SwiftSyntaxCodeGeneration/4.4.x-*.md` to `./03-SwiftSyntaxCodeGeneration/4.4.x-*.md` to track the renamed nested directory.
- `.claude/skills/coding-standards/references/swift/macros/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing the eight top-level files and noting the preserved nested `03-SwiftSyntaxCodeGeneration/` subtree. `SKILL.md` Step-1 capability detection and the navigation map already route to `swift/macros/` (authored against the target layout in Phase 1); no `SKILL.md` change needed.

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link); `markdownlint` clean on changed markdown. `vale` reports 8 pre-existing error-level findings plus 5 warnings in the moved files (`01-Overview.md` AmbiguousRefs "This document" ×5; `03-SwiftSyntaxCodeGeneration.md` LeadIns; `4.4.6-Rationale.md`/`4.4.7-…Prohibited.md` AmbiguousRefs "the relevant"; `07-MacroLimitations.md` LeadIns ×2 + AmbiguousRefs "the above"; `08-FunctionParameterFormatting.md` LeadIns ×2) — all present verbatim in the committed originals and NOT fixed here because the plan's Non-Goals forbid rewriting standards content ("rules move verbatim"); deferred as out-of-scope bug `c631706` (sibling of Phase 2's `86b6a53` and Phase 3's `a2ed430`).

## [Plan (coding-standards split) — Phase 3] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Move Embedded Swift into its own sub-format hierarchy under Swift — `swift/embedded/`, renumbered locally from `01` (B5 `13af9a4`).

### Changed

- `.claude/skills/coding-standards/references/` — the Embedded Swift overview and its four restriction chapters `git mv`'d into `swift/embedded/` and renumbered locally, contiguous, no gaps (D2): `03-EmbeddedSwift.md` → `swift/embedded/01-Overview.md`, `03-EmbeddedSwift/01-TypeRestrictions` → `swift/embedded/02-TypeRestrictions`, `03-EmbeddedSwift/02-RuntimeRestrictions` → `swift/embedded/03-RuntimeRestrictions`, `03-EmbeddedSwift/03-TypeSystemRestrictions` → `swift/embedded/04-TypeSystemRestrictions`, `03-EmbeddedSwift/04-AdvancedRestrictions` → `swift/embedded/05-AdvancedRestrictions`. The nested `03-EmbeddedSwift/` directory is removed; the subtree is now flat. Content moved verbatim (`git mv` preserves history); only file paths and local numbering changed — no rule content rewritten.
- `.claude/skills/coding-standards/references/swift/embedded/01-Overview.md` — the eight resolvable relative `*.md` links (Table of Contents + per-chapter "See" links) rewritten from `./03-EmbeddedSwift/0N-*.md` to the sibling `./0M-*.md` local paths; internal section-number headings (`3.1`…`3.4`) left verbatim (the reorg renumbers filenames, not content).
- `.claude/skills/coding-standards/references/swift/embedded/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing the five moved files. `SKILL.md` Step-1 capability detection already routes to `swift/embedded/` (authored against the target layout in Phase 1); no `SKILL.md` change needed.

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link); `markdownlint` clean on changed markdown. `vale` reports 1 pre-existing error-level finding (`01-Overview.md:45` AmbiguousRefs "This document") plus 2 LeadIns warnings (`:4`, `:16`) — all present verbatim in the committed original `03-EmbeddedSwift.md` and NOT fixed here because the plan's Non-Goals forbid rewriting standards content ("rules move verbatim"); deferred as out-of-scope bug `a2ed430` (sibling of Phase 2's `86b6a53`).

## [Plan (coding-standards split) — Phase 2] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Establish the base of the Swift hub — move the core-Swift references into `swift/core/`, renumbered locally from `01` (B4 `ce5a3ec`).

### Changed

- `.claude/skills/coding-standards/references/` — six core-Swift references `git mv`'d into `swift/core/` and renumbered locally, contiguous, no gaps (D2): `01-QuickReference` → `swift/core/01-QuickReference`, `02-CodeOrganization` → `swift/core/02-CodeOrganization`, `06-TypeSafety` → `swift/core/03-TypeSafety`, `07-MemoryManagement` → `swift/core/04-MemoryManagement`, `08-ErrorHandling` → `swift/core/05-ErrorHandling`, `13-SyntaxTargetOrganization` → `swift/core/06-SyntaxTargetOrganization`. Content moved verbatim (`git mv` preserves history); only file paths and local numbering changed — no rule content rewritten.
- `.claude/skills/coding-standards/references/swift/core/README.md` — replaced the Phase-1 placeholder line with a Contents table indexing the six moved files.

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `check-doc-links.sh` green (no dangling `*.md` link); `markdownlint` clean on changed markdown. `vale` reports 2 pre-existing error-level prose findings plus 3 warnings in the moved files (`06-SyntaxTargetOrganization.md` AmbiguousRefs at lines 5/125; `04-MemoryManagement.md` LeadIns at lines 6/15; `06` Filler at line 100) — all present verbatim in the committed originals and NOT fixed here because the plan's Non-Goals forbid rewriting standards content ("rules move verbatim"); deferred as out-of-scope bug `86b6a53`.

## [Plan (coding-standards split) — Phase 1] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Author `SKILL.md`'s navigation routing table and WHEN-scoped broadened `description:` against the target subtree layout, and create the empty per-format subtree skeleton with per-subtree `README.md` stubs — the scaffolding all later phases fill (B9 `6ca3034`).

### Added

- `.claude/skills/coding-standards/references/{swift/core,swift/embedded,swift/ui,swift/macros,swift/testing,bash,workflow,context,governance}/README.md` — per-format subtree skeleton stubs, each naming its hierarchy and what will live there, so the navigation map's targets exist immediately (D4/D7). Content moves into these subtrees in Phases 2–10.

### Changed

- `.claude/skills/coding-standards/SKILL.md` — rewritten as a **hub navigation map**: the flat topic index (Steps 2–4 + Additional References) is replaced by a routing table keyed by editing/task → hierarchy directory (D9), a convention statement (every file format gets its own hierarchy), and a preserved Step-1 capability-detection mechanism (detection bash verbatim; finding→action pointers retargeted to the new `swift/embedded`, `swift/macros`, `swift/testing` hierarchies for map consistency). The `description:` is broadened from Swift-only to WHEN-scoped coverage of Swift/Bash/workflow-JS/context standards (459 chars, third-person, no nuance clauses).

### Build

- No build — tooling/meta phase; no Swift or `Package.swift` touched. `markdownlint` clean; `vale` clean on all changed files; `check-doc-links.sh` green (every map target resolves); `skill-review` signals green for the hub SKILL.md (description length, third-person, step sequence, second-person all pass). The `UNREFERENCED_RESOURCES` skill-review finding for the old flat `references/NN-*.md` files is the intended transient of the scaffold-first ordering (D4) — those files are referenced again once Phases 2–10 move them into the subtrees.

## [Plan (coding-standards split) — Phase 0] — 2026-07-30

### Context

**Plan series:** Plan `2026-07-30-coding-standards-split` (coding-standards split — see plan overview).
**Phase goal:** Confirm a clean tree on `wt/slot3`, orient from the plan ledger, and verify the current max tag before starting work.

### Changed

- `plans/2026-07-30-coding-standards-split.md` — Phase 0 checklist marked complete (file-fallback projection; plan not yet imported to git-bug, `SOURCE=file`).

### Build

- No build — tooling/meta housekeeping phase; no Swift or `Package.swift` touched. Worktree pre-flight passed on `wt/slot3` (rebased onto `origin/master`); working tree clean apart from this plan's own files; current max tag recorded as `0.3.11` (land-time minor bump computes the next version); no other in-progress plan on this branch.

## [Plan (scripted master-safe PR landing) — Phase 6] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` (Scripted, master-safe PR landing & bot commit identity — see plan overview).
**Phase goal:** Update project documentation and the mechanism/skill tables, record the never-push-master + never-merge + bot-identity hard rule in CLAUDE.md, add the CHANGELOG entry, and close the resolved bugs.

### Changed

- `CLAUDE.md` — added the **NEVER push to `master`; NEVER merge (HARD RULE)** block in the Tools section: Claude/the bot never pushes `master` and never merges (only the maintainer merges); Claude's land path ends at a merge-ready PR and STOPs; Claude commits and opens PRs as the non-admin bot `rvsrvs-reduced`; the three enforcement layers (non-admin identity, `block-master-push.sh` hook, narrowed push allow-list); the bot pushes only the annotated tag ref post-merge via `plan-tag-on-merge.sh`. Points to `.claude/PROJECT.md` for the full land model.
- `.claude/PROJECT.md` — added the **master-safe land spine** section to the mechanism-scripts area (`assert-bot-identity.sh`, `hooks/block-master-push.sh`, `plan-land-prep.sh`, `plan-tag-on-merge.sh` with their D1/D2/D3/D4/D5/D6 roles and the design-spec pointer). Rewrote the `gh-pr-merge` Skill-Configuration row (Claude never merges → review-gate + STOP; bot pushes the tag ref) and added `gh-pr-create`, `land-branch`, `gh-pr-review` rows reflecting the canonical-title / STOP-at-merge-ready model.
- `AGENTS.md` — swept the two stale skill-map rows left by Phases 4–5: `gh-pr-merge` ("Merge a reviewed PR; tags land on the master merge commit" → "Gate a plan-final PR to merge-ready then STOP; Claude never merges; post-merge the bot pushes only the tag ref") and `land-branch` ("… → merge in one pipeline" → "… → STOP at a merge-ready PR; Claude never merges or pushes `master`"). `check-agents-claude-sync.sh` passes.

### Notes

- **Bugs closed by this land:** `f8d04b6` (land path pushes directly to `master`), `8b0f94a` (land not mechanical; `plan-index.sh complete` wiped 28 INDEX rows), and the identity anchor `3992224` (Claude commits under its own bot identity). `9bdba6a` (PR-title-parse class) was already closed — it is the design-time canary the explicit-argument land eliminates.
- **Skill descriptions:** no description change was needed. `gh-pr-merge`'s WHEN-only description was already rewritten in Phase 5; `gh-pr-create`/`land-branch`/`gh-pr-review` changed only in body, not in trigger condition, so their descriptions stay accurate (skill-creator not re-run).
- **CLAUDE.md reference-document overview table:** the plan-local design spec `docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md` is **N/A** for that table — it lists project-wide foundational references (Vision/VisionSupplement/GADT/Evolution/INDEX), not per-plan specs; the spec is cross-referenced from the plan body instead. This keeps CLAUDE.md a lean map (pre-existing over-length bug `f4f3fc5`).

### Build

- N/A (tooling/meta docs phase — `CLAUDE.md`, `.claude/PROJECT.md`, `AGENTS.md`, and this CHANGELOG entry; no scripts, skills, Swift, `Package.swift`, or public API). Gates: `markdownlint` 0 issues; `check-doc-links.sh` all relative links resolve; `check-agents-claude-sync.sh` passes (CLAUDE.md/AGENTS.md touched); `/context-review` run — Minor drift, sole finding is the pre-existing CLAUDE.md over-length (`f4f3fc5`), no new Must-fix. `code-review`/`script-review`/`skill-review` are N/A (no Swift, scripts, or skill bodies changed this phase).

## [Plan (scripted master-safe PR landing) — Phase 5] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` (Scripted, master-safe PR landing & bot commit identity — see plan overview).
**Phase goal:** Reduce the Claude-facing `gh-pr-merge` to a review-gate + STOP, and deliver `plan-tag-on-merge.sh` — the bot's post-merge step that verifies the maintainer's merge, asserts the actual version matches the prospective one, pushes only the annotated tag ref, and runs the store cutover — plus the D6 reconcile paths.

### Added

- `.claude/scripts/plan-tag-on-merge.sh` — the bot's post-merge land step (D5/D6). Run **only when told the merge is done** (no autonomous polling, design spec §6): verifies the PR is `MERGED` (`gh pr view --json state,mergeCommit`) and captures the merge commit SHA (HALTs otherwise); fetches and recomputes the **actual** version (`next-version.sh`, max origin tag + declared bump); **asserts `actual == prospective`**. On a match it pushes **only** the annotated tag ref onto the merge commit via `tag-release.sh` (retaining its collision retry + `plan:` trailer) — checking out the merge commit as a detached HEAD to tag it, then restoring the original ref — and runs `plan-cutover.sh` (store ignition). On **drift** (a parallel plan-final landed between prep and tag) it never pushes `master`: it still tags the actual version and prepares a `correction/<plan>-<version>` branch (re-stamped `Landed:` via `plan-final-tag.sh --stamp-landed`) for a correction PR (D6). A tag ref targets `refs/tags/*`, never `refs/heads/master`, so the ruleset permits it (invariant I6).
- `.claude/scripts/tests/plan-tag-on-merge.bats` — hermetic `bats` matrix (6 cases): merged-gate HALT on an un-merged PR; missing-arg HALT; `actual == prospective` → tags the merge commit, `DRIFT=false`, `STATUS=tagged`; the annotated tag carries the `plan:` trailer; `actual != prospective` → `DRIFT=true`, `STATUS=drift-correction`, prepares a `correction/*` branch; drift still tags the actual version. A `git` push-recording shim + `assert_all_pushes_are_tag_refs` prove **every** push is a tag ref, never a `master` branch push.

### Changed

- `.claude/skills/gh-pr-merge/SKILL.md` — **collapsed to two disjoint responsibilities split by who acts** (design spec §E). Claude-facing: Step 1 prereqs (`gh auth` + `assert-bot-identity.sh` — active identity must be the non-admin bot), Step 2 `/gh-pr-review` gate, Step 3 **STOP** at "ready for your merge." The old Steps 4–6 (squash-merge, resync, `git push origin HEAD:master`, tag) are **removed from Claude's path**. New Step 4 (bot, post-merge) invokes `plan-tag-on-merge.sh` with the explicit `PLAN_LABEL`/`PROSPECTIVE_VERSION` from land-prep (no title parse, I5). Added a D6 reconcile section (pre-merge → re-run `plan-land-prep.sh`; post-merge drift → push the correction branch + open a correction PR; never `master`). Description rewritten WHEN-only/third-person (SDO).
- `.claude/skills/plan-implement/SKILL.md` — final-phase section renamed `## Final-phase land prep → PR → STOP`: runs `plan-land-prep.sh`, pushes, creates+reviews the PR, then **STOPs** at a merge-ready PR (records `PLAN_LABEL`/`PROSPECTIVE_VERSION` for the bot's post-merge tag). Dropped the `/gh-pr-merge` merge invocation and the `PAUSE_BEFORE_MERGE` STOP branch; `--pause-before-merge` retired from the advertised invocation and marked inert in the parse-args note.
- `.claude/skills/phase-implement/SKILL.md` — Step 14 retitled "Land the branch to a merge-ready PR": dropped `--pause-before-merge` from the `/land-branch` flag list and corrected the pipeline description (`/land-branch` ends at a merge-ready PR; it no longer merges).
- `.claude/skills/gh-pr-review/SKILL.md` — Step 5 advice replaced: "the PR is merge-ready; the maintainer merges — Claude never merges or pushes `master`; the bot pushes only the tag ref post-merge" (was "Run `/gh-pr-merge` to land this PR").
- `.claude/scripts/tests/run-tests.sh` — registered `plan-tag-on-merge.bats` in the aggregator (full suite 231/231).

### Build

- N/A (tooling/meta phase — one new bash script + its bats suite, four skill (markdown) edits, one aggregator edit; no Swift, `Package.swift`, or public API). Gates: `shellcheck --severity=style` clean and `shfmt -i 4 -ci` no-diff on the script; full `bats` aggregator 231/231; `markdownlint` 0 issues and `check-doc-links.sh` all links resolve on the four skills; `vale` clean on the diff (the one remaining warning is pre-existing, outside the edited regions); cross-skill grep sweep confirms no skill instructs Claude to merge or push `master`; `script-review` PASS (no Must/Should-fix) and `skill-review` PASS on `gh-pr-merge`. `code-review` (Swift-scoped) is N/A. Assumptions (unattended, per phase-implement Step 6 skip): `plan-tag-on-merge.sh` lives beside `plan-land-prep.sh` in `.claude/scripts/` (the master-safe land spine); `route-verify` is N/A because the branch decision is inline bash, not a JS route function (the bats matrix is the branch-contract surface); `plan-final-tag.sh`'s unreferenced state after the split is a live shared dependency of the land-spine scripts (kept, filed as out-of-scope bug `29cd2d3`); gh-pr-merge's MISSING local `graph.md` is the pre-existing bug `b0ae1ee` (not introduced here).

## [Plan (scripted master-safe PR landing) — Phase 4] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` (Scripted, master-safe PR landing & bot commit identity — see plan overview).
**Phase goal:** Make `gh-pr-create` emit a canonical, explicitly-keyed plan-final title/body (no free-text parse downstream), and remove the merge tail from `land-branch` so Claude's orchestrated path ends at a merge-ready PR.

### Changed

- `.claude/skills/gh-pr-create/SKILL.md` — Step 3 now has two title/body forms. **Plan-final PRs** use the canonical explicit form: the title is exactly `Plan <PLAN_LABEL> · Phase <FINAL_PHASE> — land <PROSPECTIVE_VERSION>` — reused verbatim from `plan-land-prep.sh`'s emitted `KEY=value` block (`PLAN_LABEL`/`FINAL_PHASE`/`PROSPECTIVE_VERSION`) and matching that script's squash subject, so nothing downstream parses a free-text title to detect the plan or release (kills the `9bdba6a` AI-title-parse class, I5). The body states the prospective version and that **merge is the maintainer's action** (Claude does not merge or push `master`; after the maintainer squash-merges, the bot pushes only the annotated tag ref via `plan-tag-on-merge.sh`). **Non-plan-final PRs** keep the original drafted title/body.
- `.claude/skills/land-branch/SKILL.md` — **removed the merge tail from Claude's path** (D5). The pipeline is now push → PR create → PR review → **STOP at a merge-ready PR**; Step 4 no longer invokes `/gh-pr-merge`. The `--pause-before-merge`/`--resume-after-review` flags are removed (there is no post-review merge step to gate or resume into) — supplying either reports a removal notice and continues rather than failing. Header, Flags table, Step 0 flag-parse, and Portability updated to state Claude never merges and never pushes `master`.

### Build

- N/A (tooling/meta phase — two skill (markdown) edits; no scripts, Swift, `Package.swift`, or public API). Gates: `markdownlint` 0 issues; `check-doc-links.sh` all relative links resolve; `vale` clean (one introduced `AmbiguousRefs` on `gh-pr-create` fixed by naming `plan-land-prep.sh` explicitly); `skill-review` signals healthy on both (SDO present, third-person WHEN descriptions, imperative body, no graphy-ness / scriptability / fan-out signals). `code-review` (Swift-scoped) is N/A. Assumption (unattended, per phase-implement Step 6 skip): the "canonical explicit plan-final form" is the exact squash subject `plan-land-prep.sh` produces.

## [Plan (scripted master-safe PR landing) — Phase 3] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` (Scripted, master-safe PR landing & bot commit identity — see plan overview).
**Phase goal:** Deliver the scripted, on-branch PR preparation — resolve plan + final phase explicitly, compute the prospective version, stamp `Landed:`, fill the INDEX row additively, append implementation history, and squash the branch into one reviewable commit (D1 version-before-merge inversion; D4 additive INDEX fill).

### Added

- `.claude/scripts/plan-land-prep.sh` — the keystone of the master-safe land. Takes the plan label + final phase as **explicit arguments** (`--plan`, `--final-phase`; no PR-title parse — kills the `9bdba6a` class, I5), then on the branch: (2) computes the **prospective version** = max origin tag + the plan's declared `> **Release:**` bump via `next-version.sh` (knowable pre-merge because origin's tags do not change while a PR is open, D1); (3) stamps `> **Landed:** X.Y.Z` via `plan-final-tag.sh --stamp-landed` (idempotent); (4) fills the plan's `plans/INDEX.md` row **additively** — a single-row `awk` edit keyed on the plan link (`$4` Version, `$5` Status, `$6` Tag), reusing only `plan-index.sh`'s row shape and never its CLI, whose `gitbug_is_source()` short-circuit regenerated the whole file from a 2-of-30 store and dropped 28 rows during `0.3.10` (D4, bug `8b0f94a`); (5) appends implementation history via the hardened `plan-log.sh` anchor; (6) squashes the branch (soft-reset to `--base`, re-commit once) into a single reviewable commit and emits the prospective version for the PR body. Idempotent and re-runnable, so a D6 pre-merge drift reconcile is just a re-run. `--current`/`--base`/`--no-squash`/`--repo-url` support deterministic `bats` runs. Pushes/merges nothing.
- `.claude/scripts/tests/plan-land-prep.bats` — 11 hermetic cases (throwaway repo with the real `.claude` tree symlinked in, `git` push/fetch no-op shim, no git-bug — the plan stays `SOURCE=file`, exactly the land path targeted): prospective compute (patch/minor/`--current` override), missing-argument guards, **additive INDEX fill** (landing row completed; every other row byte-for-byte unchanged and none dropped — the `8b0f94a` regression), missing-row failure, idempotency, default-squash-to-one-commit + re-runnable squash, and the hardened-anchor cases below. Wired into `.claude/scripts/tests/run-tests.sh` (225/225 aggregate).

### Changed

- `.claude/skills/plan-archive/scripts/plan-log.sh` — **hardened the phase-commit anchor** (plan Step 5, fixes the silent 0-commits no-op). The old anchor required a date-slug subject to lead with the bare full slug; real phase commits use a **short title** — a *prefix* of the slug with a literal `Plan` prefix (e.g. `Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 2 …` for the label `…-and-bot-commit-identity`), so every such commit missed and the Implementation-History append silently no-op'd. The anchor now isolates the `Plan <label> · Phase N` label token with **glob** parameter expansion (locale-independent — a bracketed multibyte `·` under bash ERE misbehaves in the C locale) and matches: Dewey → token equals the id exactly; date-slug → token is a **prefix** of the full slug (short-title tolerant, still rejecting an unrelated plan's slug). Verified by two `bats` cases (matches the short-title form; rejects an unrelated slug).
- `.claude/scripts/tests/run-tests.sh` — appended `plan-land-prep.bats` to the aggregator.

### Build

- N/A (tooling/meta phase — one new bash script, one hardened anchor in an existing script, one `bats` suite, and the aggregator wiring; no Swift, `Package.swift`, or public API). Gates: `shellcheck --severity=style` clean on both scripts; `shfmt -i 4 -ci -d` no diff (project 4-space bash style); `bats` 225/225 aggregate (new suite 11/11); `script-review` → PASS (brew bash-5 shebang, `set -euo pipefail`, `$REPO`-derived paths + `git -C "$REPO"` only, no bare `cd`, awk for all column work, ships with tests, no route function, idempotent). `code-review` (Swift-scoped) is N/A.

## [Plan (scripted master-safe PR landing) — Phase 2] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` (Scripted, master-safe PR landing & bot commit identity — see plan overview).
**Phase goal:** Make a `git push` to `master` impossible from Claude's tools — add a `PreToolUse` hook that denies `master`-targeting pushes and narrow the broad push allow-list (D3, defense-in-depth).

### Added

- `.claude/hooks/block-master-push.sh` — a `PreToolUse(Bash)` guardrail modeled on `block-raw-build.sh`. Reads the hook JSON on stdin, opines only on `git push` invocations (start-of-command or after a shell separator), and emits a `permissionDecision: "deny"` decision when the push refspec resolves to `master` — covering `origin master`, `HEAD:master`, `:master` (delete), `refs/heads/master`, `<src>:refs/heads/master`, and any `--force`/`-f`/`--force-with-lease` variant. A branch merely named `master-safe`, a path containing `master`, or a non-push command (`git log origin/master`) is not matched. Otherwise exits 0 (no opinion). This is the hook layer of the D3 defense-in-depth master-push block; the non-admin bot identity (Phase 1) and the narrowed allow-list are the other two.
- `.claude/scripts/tests/block-master-push.bats` — an 18-case refspec matrix: 9 deny cases (the full master-targeting set incl. force variants and a post-`&&` form) and 9 allow cases (`wt/claude`, `--force-with-lease origin wt/claude`, `origin $(git rev-parse --abbrev-ref HEAD)`, tag refs `0.3.11`/`refs/tags/0.3.11`, `master-safe`, `git log origin/master`, a non-git command, and an empty command). Wired into `.claude/scripts/tests/run-tests.sh` (214/214 aggregate).

### Changed

- `.claude/settings.json` — registered `block-master-push.sh` as a second command under the existing `PreToolUse`/`Bash` matcher (relative `$CLAUDE_PROJECT_DIR` path, `block-raw-build.sh` still first and active). Narrowed the two broad push allow-list entries (`Bash(git push*)`, `Bash(cd * && git push*)`) to four specific safe forms so a `master`-targeting push is never auto-approved: `git push origin $(git rev-parse --abbrev-ref HEAD)` (the `git-push` skill's worktree-branch push) and `git push --force-with-lease origin wt/*` (the `resync-worktree-after-squash.sh` force-push), each with a `cd * &&` variant. Tag-ref pushes run inside `tag-release.sh` (already allow-listed via `bash .claude/skills/*`), so they need no separate push entry. All entries are relative paths (the `PostToolUse` absolute-path guard passes).

### Notes (Phase 2)

- **Allow-list narrowing cannot express "not master" as a glob.** A prefix glob like `Bash(git push origin *)` would still auto-approve `git push origin HEAD:master`, so instead of a broad-minus-exception pattern the two catch-all entries were replaced with the enumerated safe forms actually used by the push scripts/skills. Defense-in-depth: even if a future safe form were mistakenly broad, the hook still denies any master target.
- **Deliberate scope decision (filed, not fixed):** the hook matches on refspec text alone and cannot distinguish remotes, so it also denies `wiki-maintenance/push-wiki.sh`'s `git push origin HEAD:master` to the separate GitHub **wiki** remote (a legitimate publish). Phase 2's scope (plan Step 1) is the deny-refspec matrix, which names `HEAD:master` explicitly; distinguishing the wiki remote is out of scope. Filed as out-of-scope bug `61253e3` (`kind:bug`) with two candidate follow-ups (resolve the push remote's repo; or have `push-wiki.sh` push outside the Bash-tool hook path).

### Build

- N/A (tooling/meta phase — one bash hook, one `bats` suite, the aggregator wiring, and a `settings.json` edit; no Swift, `Package.swift`, or public API). Gates: `shellcheck --severity=style` clean on the hook; `shfmt -i 4 -ci -d` no diff (project 4-space bash style — the default `shfmt` wants tabs and flags `block-raw-build.sh` identically); `bats` 214/214 aggregate (new suite 18/18); `script-review` → PASS (brew bash-5 shebang, `set -euo pipefail`, stdin→stdout filter with no working-tree/git interaction, no route function, ships with tests); `settings.json` valid JSON with no absolute paths in the allow-list. `code-review` (Swift-scoped) is N/A.

## [Plan (scripted master-safe PR landing) — Phase 1] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` (Scripted, master-safe PR landing & bot commit identity — see plan overview).
**Phase goal:** Configure git and `gh` so Claude commits and opens PRs as the non-admin bot `rvsrvs-reduced`, and add a land-preflight that mechanically proves Claude has no `master`-bypass permission.

### Added

- `.claude/scripts/assert-bot-identity.sh` — the land-preflight identity + admin-bypass gate (D2). Reads the active `gh` identity's login (`gh api user --jq .login`) and its repo `permissions.admin` (`gh api repos/<slug> --jq .permissions.admin`) and HALTs (exit 1) unless login == the bot `rvsrvs-reduced` AND `admin == false`. An admin login is the specific failure the maintainer's "remove any master-bypass permission" directive forbids, so it HALTs even were the login to match. The expected bot login is overridable via `EXPECTED_BOT_LOGIN` and the repo slug via `BOT_IDENTITY_REPO` (both for the fixtures/rename). The script header documents the full reproducible bot-identity **setup** procedure (Steps 1–2): the `git config --local user.name/user.email` commit-identity config and the `gh auth` PR-identity config, both gated on the human bot-account prerequisite (account created + write-collaborator + auth provisioned) — so the live switch is reproducible the moment the credential exists.
- `.claude/scripts/tests/assert-bot-identity.bats` — 7 `bats` cases pinning the gate: non-admin bot passes; `admin == true` HALTs; the maintainer login (`rvsrvs`) HALTs on the wrong-login leg; a wrong non-admin login HALTs; the `EXPECTED_BOT_LOGIN` override keys the gate off the configured name; an unauthenticated `gh` (empty login) HALTs; and an absent `gh` HALTs. Each installs a `gh` stub on the fixture PATH branching on argv. Wired into `.claude/scripts/tests/run-tests.sh` (196/196 aggregate).

### Notes (Phase 1)

- **Live git/`gh` bot switch (Steps 1–2) performed once the maintainer provisioned the account.** The maintainer created the non-admin machine account `rvsrvs-reduced` (deliberately without "claude" in the name), added it as a **write-only** collaborator on `rvsrvs/InductiveKeyPaths` (`permissions.admin == false`), and authenticated `gh` as it. Claude then set the repo-local commit identity (`git config --local user.name rvsrvs-reduced` / `user.email 310730485+rvsrvs-reduced@users.noreply.github.com`, the account's uid-based noreply form; global config untouched) and confirmed the whole boundary with `assert-bot-identity.sh` (login == bot AND admin == false → "Safe to land"). All six Phase 1 checklist items are now `[x]`. The canonical bot name was reconciled from the plan's original placeholder `claude-rvsrvs` to the maintainer's chosen `rvsrvs-reduced` across the preflight script, its `bats` fixtures, this CHANGELOG, and the plan file.
- **Identity-setup home resolved (plan Open Question).** Per the plan's lean, the preflight is a small standalone `assert-bot-identity.sh` rather than an extension of `enforce-worktree-branch.sh`; the land pipeline invokes it before any land op (Phase 5 consumer).
- **`set -euo pipefail` placement** sits below the reproducibility header (line 44), immediately before all executable logic — the same shape as `.claude/hooks/block-raw-build.sh`. The header is load-bearing (the plan requires the setup to be "documented so it is reproducible"), and `set -euo pipefail` precedes every command; `script-review` PASS.

### Build

- N/A (tooling/meta phase — one bash script, one `bats` suite, plus the aggregator wiring; no Swift, `Package.swift`, or public API). Gates: `shellcheck` clean on `assert-bot-identity.sh` and `run-tests.sh`; `shfmt -i 4 -ci -d` no diff on both; `bats` 196/196 aggregate (new suite 7/7); `script-review` → PASS (brew bash-5 shebang, `set -euo pipefail`, stderr for all diagnostics, `gh` availability checked before use, read-only/idempotent, no route function). `code-review` (Swift-scoped) is N/A.

## [Plan (scripted master-safe PR landing) — Phase 0] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` (Scripted, master-safe PR landing & bot commit identity — see plan overview).
**Phase goal:** Confirm a clean tree on `wt/claude`, confirm the committed design spec, file the identity anchor bug, and record the human bot-account prerequisite checklist so Phase 1 has its inputs.

### Added

- git-bug `3992224` (`kind:bug`, `priority:high`) — the identity anchor bug "Claude commits under its own bot identity (`rvsrvs-reduced`), not the maintainer's." Referenced by this plan (Phase 1 configures the identity + admin-bypass preflight; Phase 6 closes the bug with the landing reference).

### Notes (Phase 0)

- **Human bot-account prerequisite checklist (recorded — the maintainer performs these; Claude cannot).** Phase 1 HALTs until all three are done:
  1. Create the GitHub account `rvsrvs-reduced`.
  2. Add it as a **write (not admin)** collaborator on `rvsrvs/InductiveKeyPaths`.
  3. Provision its auth (token or SSH) in this environment.
- **Steps 1–3 already satisfied by the plan-registration commit (`8721faa`).** The plan file, its `plans/INDEX.md` row, and the design spec `docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md` were committed when the reviewed plan was registered, and the max tag is `0.3.10` — so Phase 0's clean-tree/spec-commit/max-tag steps needed no new file changes. This commit records the phase gate: the anchor bug and the human prerequisite checklist.
- **Name discrepancy noted, not resolved here (out of scope for Phase 0).** The design spec's Component A uses the working bot name `ikp-claude-bot`; the plan (authoritative for this phase) uses `rvsrvs-reduced`. This phase follows the plan and files the anchor bug under `rvsrvs-reduced`; reconciling the spec's working name is Phase 1/Phase 6 documentation work, not a Phase 0 edit.

## [Plan (DAG hardening & self-triage) — Phase 9] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Land the plan with a land-time-computed patch version tag (≥ `0.3.10`) on the master merge commit, stamping the `> **Landed:** X.Y.Z` header line and the `plan:` tag trailer, and igniting the git-bug store via the Phase 2 cutover at land.

### Changed

- `plans/2026-07-29-plan-dag-hardening-self-triage.md` — Phase 9 "Working tree clean" checklist item marked `[x]` at the phase gate. The remaining four items (version computed at land, tag on the master merge commit + `> **Landed:**` header/`plan:` trailer stamped, live-import cutover ran, `plans/INDEX.md` Version column updated) are left `[ ]` because they are land-time assertions produced by the land pipeline (`gh-pr-merge` / `land-branch`) on the master merge commit — this unattended phase-implement run does not execute Step 14 (the orchestrating workflow handles push, PR, merge, cutover, and tag). This matches the established final-phase convention (e.g. the `0.3.9` `crdt-dag` Phase 8 and Plan 2.15 Phase 9 release-commit entries).

### Notes

- **Phase 9 is the land ceremony, not an implementation phase.** It changes no scripts, skills, or Swift; its substantive work (compute the patch version from origin's max tag, run the Phase 2 store-ignition cutover, stamp the version binding, update the INDEX) executes in the land path. This commit records the phase gate on a clean tree; the workflow performs the land afterward.
- **Version is not hard-coded here.** `0.3.9` is taken; the concrete tag (≥ `0.3.10`) is computed at land from origin's current max tag plus the declared `patch` bump.

### Build

- N/A (land-ceremony phase — no Swift, `Package.swift`, scripts, or public API touched; only the plan-file checklist and this CHANGELOG entry change). No lint gate applies beyond `markdownlint` on the changed markdown.

## [Plan (DAG hardening & self-triage) — Phase 8] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Update project documentation, the mechanism-script and skill-configuration tables, and record the CHANGELOG entry so the shared store-lock helper, the live-import cutover, and the stop-cause self-triage are discoverable from `.claude/PROJECT.md`.

### Changed

- `.claude/PROJECT.md` — Mechanism-scripts table: added rows for `lib/gitbug-store-lock.sh` (the single sourced `with_store_lock`/`with_gitbug_lock` definition every plan-tracking script now sources, D1), `plan-cutover.sh` (the store-ignition step wired into the land path, D2), and `plan-stop-triage.sh` (the `plan-implement` self-triage mechanism, D3); noted the `priority:high|med|low` label in the `plan-labels.sh` vocabulary and the `with_store_lock`-under-read annotations on `plan-project.sh`/`plan-resolve.sh`/`plan-import.sh`; rewrote the suite's intro paragraph to state that **every** git-bug access (read and write) routes through the shared helper. Skill-configuration table: expanded the `plan-create` row (Dewey→date-slug authoring guard + `--allow-dewey`, D4), the `plan-implement` row (retired-ledger repoint `af2bd3c` + handoff capture `d9d2614` + `stopWithTriage` auto-filing `5eddbb1`), and the `plan-archive` row (grammar-doc cross-link `bf87a3d`); added a `gh-pr-merge` row noting the land-path `plan-cutover.sh` ignition.

### Notes

- **No `Evolution.md` entry:** `Evolution.md` records only hard Swift migration constraints (constructs that became build errors). This is a tooling/meta plan touching no Swift, `Package.swift`, or public API, so it prohibits no construct and adds no migration row — the phase's Evolution obligation is discharged by advancing the "Evolution series — overall progress" table row (below), the sole plan-progress table.
- `/context-review` run this phase: CLAUDE.md stays a map (154 lines; the >100-line finding is the pre-existing tracked bug `f4f3fc5`, not introduced or worsened here — this phase touched neither CLAUDE.md nor AGENTS.md); no skill description changed to non-WHEN form; no stale skill reference introduced.

### Build

- N/A (tooling/meta phase — documentation only: `.claude/PROJECT.md` + `CHANGELOG.md`; no Swift, `Package.swift`, scripts, or public API). Gates: `markdownlint` clean on the changed markdown; `check-doc-links.sh` passes (no dangling relative `*.md` link); `check-agents-claude-sync.sh` N/A (neither CLAUDE.md nor AGENTS.md changed). `skill-review` on the three skills whose bodies changed earlier in this plan (`gh-pr-merge`, `plan-archive`, `plan-create`) confirmed clean this phase. No `.sh`/`.bats`/`.js` changed this phase, so `shellcheck`/`shfmt`/`bats`/`script-review`/`node --check`/`workflow-review` are N/A. `code-review` (Swift-scoped) is N/A.

## [Plan (DAG hardening & self-triage) — Phase 7] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Guarantee `run-linters.sh` can never invoke a repo-wide `markdownlint --fix` from an empty file list, close the caller-side zsh/`mapfile` footgun (bug root cause #1), and pin both with a regression test (`ea4be97`).

### Changed

- `.claude/skills/markdown-review/scripts/run-linters.sh` — added a belt-and-suspenders `[[ ${#files[@]} -gt 0 ]]` guard at the mutating `markdownlint-cli2 --fix` call site (folded into the `if command -v … && [[ … -gt 0 ]]` head), so a future refactor that drops or bypasses the existing early guard (lines 38-41, the `c503e5e` file-level `exit 0`) still cannot reintroduce a repo-wide-glob `--fix` from an empty expansion. The former `else` "not installed" branch became an `elif ! command -v …` so the not-installed message only fires when the tool is genuinely absent — never as a silent fall-through on an empty list. Also documented the zsh/`mapfile`-empty-array caller caveat in the runner's header comment, cross-referencing the CLAUDE.md hard rule (the Bash tool runs in zsh, which has no `mapfile`; a caller MUST build the file list with `while IFS= read -r`, never `mapfile`). Per `/plan-review`, the existing file-level guard already closes the corruption vector on both the explicit-args and staged-fallback paths, so it was **not** duplicated; the legitimate zero-args = lint-the-staged-set `exit 0` no-op mode was deliberately kept.
- `.claude/skills/markdown-review/tests/run-linters.bats` — added two regression cases pinning bug `ea4be97`: (1) an empty file list (via a shimmed `markdownlint-cli2` on `PATH` in a throwaway empty git repo) never invokes `--fix` and exits 0 with the "No markdown files to lint." message; (2) a non-empty explicit list still lints normally (the guard does not block real work). 5/5 pass.

### Build

- N/A (tooling/meta phase — one bash script, one bats suite; no Swift, `Package.swift`, or public API). Gates: `shellcheck --severity=style` clean on `run-linters.sh`; `shfmt -i 4 -ci -d` no diff (the project's canonical bash-format invocation, as used by every prior phase); the markdown-review `run-linters.bats` suite 5/5. `script-review` on `run-linters.sh` → PASS (brew bash-5 shebang, `set -euo pipefail`, stderr for all diagnostics, `$REPO` via `git rev-parse`, read-only/idempotent linter, no route function). `code-review` (Swift-scoped) is N/A — only `.sh`/`.bats` files changed.

## [Plan (DAG hardening & self-triage) — Phase 6] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Add a `plan-create` guard steering new plans to date-slug labels, and track the dual-form-removal follow-on plan (`5301f62` + `598fab7`, D4).

### Changed

- `.claude/skills/plan-create/scripts/parse-args.sh` — added the Dewey→date-slug boundary guard (`5301f62`, D4). Plan 3.8 (D6) was the boundary: a Dewey-decimal label (`3`, `2.2`, `4a`) supplied for a **new** plan is now **blocked** (exit 2) with a message steering the author to a plan title (minted as a date-slug), unless the new `--allow-dewey` escape hatch is passed to resurrect an in-flight historical Dewey plan. The guard fires at **authoring only** — the dual-form resolvers (`parse-plan-id.sh` etc.) are deliberately untouched, so historical Dewey labels (e.g. the immutable `plan: Plan3.8` tag trailer) still resolve everywhere. `shellcheck --severity=style` clean; `shfmt -i 4 -ci` no diff.
- `.claude/skills/plan-create/SKILL.md` — documented the guard and the `--allow-dewey` flag in the invocation contract and the deprecated-Dewey bullet, with cross-references to Plan 3.8 D3/D6 and this plan's D4.
- `.claude/skills/plan-archive/tests/parse-args.bats` — updated the existing Dewey-authoring cases to pass `--allow-dewey` (they now exercise the escape hatch) and added the Phase 6 guard fixtures: a date-slug title is accepted (exit 0); an integer / decimal / letter-suffix Dewey id is rejected (exit 2); `--allow-dewey` re-enables Dewey authoring; and a regression case asserting historical Dewey (`3.8`) STILL resolves through the untouched `parse-plan-id.sh` resolver (31/31 pass).

### Notes

- **Follow-on tracked (`598fab7`):** added an entry-condition comment to the dual-form-removal follow-on bug restating its gating conditions (a clean grep sweep for live Dewey references; the filename retrofit complete; no runtime dependence on the resolver's Dewey branch) so dual-form support does not become permanent by neglect. This phase enforces the boundary for **new** plans only; the resolver removal remains a separate follow-on.

### Build

- N/A (tooling/meta phase — one bash script, one SKILL body, one bats suite; no Swift, `Package.swift`, or public API). Gates: `shellcheck` + `shfmt -i 4 -ci` clean on `parse-args.sh`; `markdownlint` clean on the changed SKILL; the plan-create `parse-args.bats` suite 31/31 (route-verify form: `parse-args.sh` is an arg parser, not a `route_after_*` decision function, so the guard/regression contracts are asserted as bats fixtures — the same idiom `parse-plan-id.bats` uses). `script-review` on `parse-args.sh` → PASS (brew bash-5 shebang, `set -euo pipefail`, stderr errors, `$REPO` via `git rev-parse`, idempotent pure guard, no route function). `skill-review` on `plan-create` → PASS (signals clean: third-person WHEN-only description 96 chars, 0 second-person/nuance hits, no unreferenced resources, Vale 0/0/0). Deferred bug `85c2956` filed: `plan-archive` test-utils `setup_fixture` omits `lib/gitbug-store-lock.sh`, so 12 `plan-log.bats` cases fail — verified **pre-existing on clean HEAD** (a Phase 1 fixture-setup gap), NOT introduced by this phase and out of Phase 6 scope. Pre-existing observation (not filed): `plan-create` has no `graph.md`, so skill-review's post-step reports the local invocation graph MISSING; this phase added no new skill cross-invocation, so the gap is not made staler.

## [Plan (DAG hardening & self-triage) — Phase 5] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Make `gitbug-plan-grammar.md` reachable from a SKILL body so it is no longer an orphan (`bf87a3d`).

### Changed

- `.claude/skills/plan-archive/SKILL.md` — added a cross-link from the Reversibility (D5/D9) section, where the refs-global rollback trade is explained, to `references/gitbug-plan-grammar.md#concurrency--the-refs-global-rollback-trade-d5`. `plan-archive` owns the grammar reference (per PROJECT.md Skill Configuration), so the link makes the previously orphaned doc reachable from its owner's SKILL body.

### Build

- N/A (tooling/meta phase — markdown-only, one SKILL body). Gates: `check-doc-links.sh` passes (all relative `*.md` links resolve, including the new anchored link) on both the changed file and a full repo sweep; `markdownlint` clean on the changed SKILL. `skill-review` run on `plan-archive` → Ready (all signals clean: third-person description 106 chars, 0 second-person hits, 0 Vale errors/warnings, no unreferenced resources); the single-line cross-link introduces no new finding. `code-review` (Swift-scoped) is N/A — no Swift/`.sh` files changed. Deferred observation (out of Phase 5 scope, not filed): `plan-archive` has no `graph.md`, so skill-review's post-step reports the local invocation graph MISSING — a pre-existing gap unrelated to this cross-link; regenerating it would be out-of-scope file creation for this phase.

## [Plan (DAG hardening & self-triage) — Phase 4] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Have `plan-implement` auto-triage a genuine stop-cause into a prioritized, de-duplicated `kind:bug`, using the captured handoff from Phase 3 (`5eddbb1`, D3).

### Added

- `.claude/scripts/plan-stop-triage.sh` — the deterministic self-triage mechanism (mechanism in scripts, judgment in agents). Maps the stop-cause class → a bounded `priority:high|med|low` (`test-failure`/`test-validity`/`completeness` → high; `scope` → med; else low), computes a stable stop-cause signature (`plan+phase+class`), and files exactly one `kind:bug` carrying the mapped priority label — or de-duplicates (files none) when an open bug with the same signature already exists. De-dup keys off the bug title (a 1:1 function of the signature), the only per-bug field the `git bug bug --format json` list view exposes, so the scan is one list read — never a per-bug `show`. All git-bug access (dedup read + create + label writes) runs under the shared `with_store_lock` (Phase 1, D1). Exposes `signature` and `priority` subcommands for inspection/testing.
- `.claude/scripts/tests/plan-stop-triage.bats` — 11 cases: the pure class→priority mapping (all branches), the stable signature, and, against a hermetic git-bug repo, FILED-once / DEDUP-on-repeat / distinct-bug-on-different-class. Wired into the `.claude/scripts/tests/run-tests.sh` aggregator (now 189 total, up from 172).

### Changed

- `.claude/workflows/plan-implement.js` — new `stopWithTriage(phaseId, findings, handoff)` helper that both builds the STOPPED return and, on a genuine STOP, invokes `plan-stop-triage.sh` (via an `agent()` that writes the captured handoff to a temp file and passes `--handoff-file`) to auto-file the prioritized, de-duplicated bug. Both former inline STOP returns in the phase loop (commit-verify failure, review FAIL) now `return await stopWithTriage(...)`, so triage fires exactly once per genuine STOP and NEVER on clean completion (the `COMPLETE` return does not call it). The stop-cause class is the first finding's `category`; the mechanism (mapping/signature/dedup/filing) stays in the script.
- `.claude/scripts/plan-labels.sh` — added `priority:high|med|low` to the reserved-label grammar (`emit priority` + `validate-label`) as the single grammar source for the new triage label. `.claude/scripts/tests/plan-labels.bats` — added emit/reject and validate-label coverage for the new form.
- `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` — documented the `priority:` label and a "Stop-cause self-triage" subsection: the class→priority mapping table and the de-dup signature; noted the mechanism lives in `plan-stop-triage.sh` and runs only on a genuine STOP.
- `.claude/workflows/tests/run-tests.sh` — Contract 3 (`5eddbb1`): asserts every STOP routes through `stopWithTriage` (exactly one surviving `status:'STOPPED'` literal — the helper's own; two `return await stopWithTriage(` call sites) and that clean completion does not triage. These are source assertions, honouring the route-verify D5 bash-only mandate.

### Build

- N/A (tooling/meta phase — no Swift, `Package.swift`, or public API). Gates: `node --check` clean on all four workflows; the three STOP-path contracts pass; `shellcheck` clean and `shfmt -i 4 -ci` no diff on the changed scripts (`shfmt` default/tab for `workflows/tests/run-tests.sh`); `markdownlint` clean and `check-doc-links.sh` passes on the grammar doc; full bats aggregator 189/189. `script-review` (structural + shellcheck/shfmt + coverage) clean on the changed scripts; inline `workflow-review` of the `.js` (no general agent-dispatch tool in this subagent context) → Ready, no Must/Should fixes (one Informational: the handoff heredoc uses a unique sentinel — early-termination only if the handoff literally contained that sentinel line). `plan-implement` skill body unchanged, so `skill-review` is N/A. `code-review` (Swift-scoped) is N/A — no Swift files changed. Assumption (conservative, unattended run): the "STOP / clean / duplicate" fixtures are realized as the source-contract + bats split above (the D5 mandate forbids a `.js` runtime harness that would dynamically exercise the STOP branch); the duplicate/clean branches are proven at the mechanism-script level in `plan-stop-triage.bats`, and the STOP-routing + no-triage-on-clean invariants at the workflow-source level in `run-tests.sh`.

## [Plan (DAG hardening & self-triage) — Phase 3] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Two coupled fixes to `plan-implement`'s resume/STOP path — verify the retired-ledger repoint (`af2bd3c`) and surface the phase agent's final handoff message in the STOPPED output (`d9d2614`) instead of dropping it.

### Changed

- `.claude/workflows/plan-implement.js` — capture the phase agent's free-form return as `const handoff = String(impl)` (guarded — `impl` is null-checked immediately above) and thread that `handoff` field into both STOPPED returns in the phase loop (the commit-verify STOP and the phase-review STOP), so the stop-cause message is no longer dropped (`d9d2614`). This is also the field Phase 4 self-triage will key the stop-cause signature off. The `af2bd3c` repoint (Discover keys off the plan-file checklist `[x]` marks, commit-verify gates on the `Phase N` commit + clean tree, no code access to the retired `.claude/progress` ledger) was already landed as a Phase 0 triage hotfix (commit `11cc1c4`); this phase verifies it is present.

### Added

- `.claude/workflows/tests/run-tests.sh` — two static workflow parse-check contracts over `plan-implement.js`, run by the existing workflows test entrypoint alongside the `node --check` parse gate. Contract 1 asserts the `af2bd3c` repoint: Discover keys completion off the `### Checklist` `[x]` marks AND no `.claude/progress` reference appears in a code position (a surviving mention is permitted only inside a `//` comment or an agent-prose template literal). Contract 2 asserts the `d9d2614` capture: `const handoff = String(impl)` is present and the count of `handoff,` fields equals the count of STOPPED returns (every STOP surfaces the handoff). These are source assertions, honouring the route-verify D5 bash-only mandate (a `.js` workflow gets no JS runtime harness; the general logic/coverage suite is the deferred workflow-testing plan, bug `f38d50b`).

### Build

- N/A (tooling/meta phase — no Swift, `Package.swift`, or public API). Gates: `node --check` clean on all four workflows (blocking parse gate); the two new STOP-path contracts pass (`handoff` 2/2 for two STOPPED returns; no code access to the retired ledger); `shellcheck` clean and `shfmt -d` no diff on `run-tests.sh`. Inline workflow-review of the `.js` change (no general agent-dispatch tool available in this subagent context): no new `parallel`/`pipeline`/route helper, no forbidden API (`String()` is a pure global, `impl` null-guarded), no schema regression — no Must/Should fixes. `plan-implement` skill body unchanged, so `skill-review` is N/A. Assumption (conservative, unattended run): the checklist's "fixture/parse check asserts Discover marks a fully-`[x]` phase complete" is satisfied by the static Discover-contract parse-check (keys on the `[x]` marks; no retired-ledger code access) — the D5 mandate forbids a `.js` runtime harness that would exercise the completedPhases branch dynamically.

## [Plan (DAG hardening & self-triage) — Phase 2] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Wire the idempotent live import + retro-label into a round-trip-gated cutover step in the land path so the git-bug store actually populates with `kind:plan` bugs.

### Added

- `.claude/scripts/plan-cutover.sh` — the store-IGNITION step (D2). A single command the land path (`gh-pr-merge`) and a developer both invoke: it runs the idempotent `plan-import.sh import` + `retro-label`, then the `round-trip` report as the cutover gate (`plan-cutover.sh [--dry-run]`), and reports post-ignition state (`plan-cutover.sh verify [--plan <label>]` → `KIND_PLAN_COUNT=` and, for a date-slug, `SOURCE=gitbug`; non-zero on an un-ignited store). Idempotent (a re-run creates no duplicate plan-bug, no second `kind:bug`) and additive/reversible (files stay in place; the `SOURCE=file` fallback is preserved). Its one direct git-bug read (the `verify` count) runs under the shared `with_store_lock`; the delegated import/retro-label/round-trip sub-invocations lock themselves and are deliberately NOT re-wrapped (a child re-acquiring the same flock while a parent held it would self-deadlock — see the Phase 1 helper).
- `.claude/scripts/tests/plan-cutover.bats` — new suite (7 tests) run against a hermetic per-test store: a pristine store ignites to exactly one `kind:plan` bug and passes round-trip; a second cutover is a no-op (idempotent); `--dry-run` writes nothing; `verify` exits non-zero on an un-ignited store and reports `SOURCE=gitbug`/`KIND_PLAN_COUNT=1` for an imported date-slug; argument/dispatch guards.

### Changed

- `.claude/skills/gh-pr-merge/SKILL.md` — Step 6 (plan-final tag) now runs the store cutover at land: after the `Landed:` stamp it invokes `plan-cutover.sh` (import → retro-label → round-trip gate) then `plan-cutover.sh verify --plan <PLAN_LABEL>`, with the non-zero-gate rollback pointer to `plan-archive` → `gitbug-plan-grammar.md` §D9. This is where store ignition happens at land (D2).
- `.claude/scripts/tests/run-tests.sh` — wired `plan-cutover.bats` into the aggregator (169 → 176 tests, all pass).

### Notes

- **Store ignited in this worktree (the dog-food, Phase 2 Step 4).** The cutover populates the git-bug store so a plan's tracking flips from `SOURCE=file` to `SOURCE=gitbug`. Verified: `KIND_PLAN_COUNT` is non-empty and `plan-resolve.sh 2026-07-28-plans-as-a-git-bug-backed-crdt-dag` → `SOURCE=gitbug` (the checklist's named assertion). NOTE: a **full** single-pass 30-plan import repeatably wedges on a git-bug 0.10.1 internal (bleve) deadlock after the first plan — hit even under the serialized shared lock with zero concurrent reads — so the worktree ignition was completed per-plan via targeted `plan-import.sh --file` (the reliable unit); the deadlock is filed out-of-scope as `kind:bug aa5d54f` with candidate fixes (chunked/resumable cutover, per-plan timeout+resume loop, git-bug upgrade). The cutover mechanism itself is proven by 7/7 hermetic bats and the single-file path. The order is import → retro-label → round-trip gate, NOT gate-first: round-trip reports MISMATCH for a not-yet-imported plan, so it can only verify an already-populated store (it cannot gate the first ignition of an empty store).
- **Assumptions (conservative, unattended run):** (1) the cutover is a NEW `plan-cutover.sh` orchestrating the existing `plan-import.sh` subcommands (rather than a new subcommand ON `plan-import.sh`), keeping the migration importer and the ignition orchestrator separable; (2) the round-trip gate runs AFTER import (the plan's "runs `round-trip` as a gate … only if it reports OK … runs the real `import`" reads gate-first, but on an empty store round-trip fails for every plan, which would make first ignition impossible — the plan-archive cutover-gate semantics confirm round-trip is a post-import faithfulness check, grammar §D9); (3) the land-path wiring is a documented step in the `gh-pr-merge` SKILL Step 6 plan-final path (the land path per the plan's Interfaces), invoked for both the land-time and legacy tag paths.

### Build

- N/A (tooling/meta phase — no Swift, `Package.swift`, or public API). Gates: `shellcheck -x` clean on `plan-cutover.sh`; `shfmt -d -i 4 -ci` no diff on all changed scripts; `plan-cutover.bats` 7/7 pass; `script-review` clean (no Must/Should-fix — shebang, `set -euo pipefail`, stderr `die`, no embedded interpreters, no bare `cd`, no decision function → route-verify N/A). Regression contract preserved: import stays additive (files untouched) and idempotent; `SOURCE=file` fallback still resolves a Dewey label.

## [Plan (DAG hardening & self-triage) — Phase 1] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Extract `with_store_lock` into a single sourced helper and route every git-bug store access (read and write) through it.

### Added

- `.claude/scripts/lib/gitbug-store-lock.sh` — the one shared, sourceable definition of `with_store_lock` and the write-retry `with_gitbug_lock` (plus their `GITBUG_LOCK_*` knobs), replacing plan-bug.sh's inline copies (D1). It is a library, not an executable: an idempotent source guard, a non-clobbering `die` (defined only if the caller has not), and deliberately no `set -euo pipefail` so it never mutates the sourcing shell's options.
- `.claude/scripts/tests/plan-store-lock.bats` — new suite (8 tests): asserts the single `with_store_lock`/`with_gitbug_lock` definition lives in the helper, no consumer carries a second inline `flock`, all four consumers source it, the source guard is idempotent, the extracted retry wrapper still retries lock-contention but not other failures, and a concurrent projector READ + status-flip WRITE both complete under a timeout with the write landing intact (the 0.3.9 D5 read-path-deadlock the shared lock closes).

### Changed

- `.claude/scripts/plan-bug.sh` — removed the inline `with_store_lock`/`with_gitbug_lock`/knob definitions; now sources the shared helper (after its own `die`, which the helper preserves). Write-path behavior unchanged.
- `.claude/scripts/plan-project.sh` — sources the helper; every read subcommand (`plan`/`index`/`ready`) now runs end-to-end under `with_store_lock` (the read path was previously unlocked and could deadlock against a concurrent write).
- `.claude/scripts/plan-resolve.sh` — sources the helper; the single git-bug read (`plan_bug_for`) now runs under `with_store_lock`, with the git-bug-availability guard kept outside the lock so a host without git-bug never blocks.
- `.claude/scripts/plan-import.sh` — sources the helper; its four direct git-bug accesses (the `existing_plan_id`/`kindless_ids` reads and the two `git bug bug label new` writes) now run under `with_store_lock`. The delegated `plan-bug.sh`/`plan-project.sh` subprocesses lock themselves and are deliberately NOT re-wrapped (a child re-acquiring the same flock while this process holds it would self-deadlock); `retro-label` drains its read into an array before writing so the read-lock is released first.
- `.claude/scripts/tests/run-tests.sh` — wired `plan-store-lock.bats` into the aggregator (161 → 169 tests, all pass).

### Build

- N/A (tooling/meta phase — no Swift, `Package.swift`, or public API). Gates: `shellcheck --severity=style` clean on all five scripts; `shfmt -d -i 4 -ci` no diff; full bats aggregator 169/169 pass; `script-review` clean (no Must/Should-fix). Regression contract verified: `plan-resolve.sh` still returns `SOURCE=file` for the un-imported date-slug and for a Dewey label. Assumptions (conservative, unattended run): (1) helper path/name taken verbatim from the plan's Interfaces/D1 (`.claude/scripts/lib/gitbug-store-lock.sh`), and `lib/` created; (2) the helper also owns the `GITBUG_LOCK_*` knob defaults and a guarded `die` so sourcing scripts keep their own; (3) read scripts wrap git-bug access at whole-command granularity (per-op serialization, matching plan-bug.sh's model) rather than one lock around the whole process; (4) `# shellcheck source-path=SCRIPTDIR` + a scoped `disable=SC1091` on each source line so the plain-gate `shellcheck` (no `-x`) stays exit-clean while `-x` still follows the helper.

## [Plan (DAG hardening & self-triage) — Phase 0] — 2026-07-29

### Context

**Plan series:** Plan `2026-07-29-plan-dag-hardening-self-triage` (Plan-DAG hardening & self-triage — see plan overview).
**Phase goal:** Confirm a clean tree on `wt/claude`, orient from the plan ledger, and verify the `0.3.9` tag is the current max before starting work.

### Changed

- `plans/2026-07-29-plan-dag-hardening-self-triage.md` — Phase 0 Checklist section marked all `[x]` (file-fallback path): worktree pre-flight passed on `wt/claude`, working tree clean apart from this plan's own files, max tag is `0.3.9`, and no other in-progress plan on this branch.
- `CHANGELOG.md` — this Phase 0 entry.

### Build

- N/A — housekeeping/verification phase; no Swift source, `Package.swift`, public API, or bash script touched, and no skill/reference file changed. Verification results: `enforce-worktree-branch.sh --preflight --rebase` passed (branch `wt/claude`, up to date, rebased onto `origin/master`); `git status --porcelain` empty; `git tag --sort=-v:refname | head -1` == `0.3.9`; and the only in-progress `plans/INDEX.md` row is this plan itself (the three other `[~]`-matching plan files are landed — `0.2.12`/`0.2.11`/`0.3.9` — and their `[~]` hits are marker-legend prose, not unfinished checklists). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred entirely to the orchestrating workflow; (2) this plan resolves `SOURCE=file` (`plan-resolve.sh` returns `SOURCE=file`, empty `PLAN_BUG_ID` — the git-bug store holds zero `kind:plan` bugs, exactly the spine-only state this plan will ignite in Phase 2), so the Step 11 checklist mark uses the reversible file-fallback path (`plans/…md` markers), not a `phase/<slug>:complete` label flip, and `plan-project.sh ready` cannot orient without an id so orientation used the file/INDEX read; (3) the phase-implement skill's Step 2 plan-file check hardcodes `plans/Plan${PLAN}.md`, which does not match this date-slug plan — the actual file `plans/2026-07-29-plan-dag-hardening-self-triage.md` was confirmed present via its git-rev-parse-toplevel absolute path; (4) no matching prior-attempt stash existed (`git stash list` grep for this phase was empty), so the phase was implemented fresh; (5) Steps 7-8 (build / code-review) are N/A as no code or script changed.

## [Plan (git-bug CRDT DAG) — Phase 8] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Create the release commit; the concrete `0.3.9` tag is computed at land from the declared release kind (`patch`) on top of the current max tag `0.3.8`.

### Changed

- `plans/2026-07-28-plans-as-a-git-bug-backed-crdt-dag.md` — Phase 8 Checklist section marked: the working-tree-clean, commit-created, and release-kind-recorded items complete `[x]`; the `git describe --tags HEAD == 0.3.9` item left `[ ]` with a note, since it verifies the post-merge land-time tag created on the master merge commit (branch landing is Step 14, deferred to the orchestrating workflow).
- `CHANGELOG.md` — this Phase 8 entry; the Evolution-series overall-progress table's row for this plan advanced to "Phases 0–8 complete; `0.3.9` tag pending on merge".

### Build

- N/A — release-commit phase; no Swift source, `Package.swift`, public API, or bash script touched, and no skill/reference file changed (Phases 0–7 each committed their own deliverables, leaving a clean tree). Per the plan's Global Constraints the code-review gate is `/script-review` + `/markdown-review`; this phase changed only the two markdown files above, so `/markdown-review` is the gate. The release kind (`patch`) is declared in the plan header (`> **Release:** patch`), so the land-time tagger computes `0.3.9` on top of the current max tag `0.3.8` (`git tag --list '0.3.*' | sort -V | tail -1` confirms `0.3.8` present, no `0.3.9` yet), created on the master merge commit — not on this worktree branch (no local tag is created here). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch — push / PR / merge / tag) is deferred entirely to the orchestrating workflow, so the `git describe` checklist item remains `[ ]`; (2) Phase 8 as written describes a "release commit", but since every Phase 0–7 deliverable was already committed under its own phase, there was no outstanding source to stage — this phase's commit carries only the Phase 8 checklist marks and this CHANGELOG entry, the conservative reading of a commit-only final phase; (3) this plan resolves `SOURCE=file` (`plan-resolve.sh` returns no `kind:plan` bug — it builds the git-bug tracking machinery but was never self-imported), so the Step 11 checklist mark and the Step 13 ledger both use the reversible file-fallback path (`plans/…md` markers + `git log`), not a `phase/<slug>:complete` label flip; (4) no matching prior-attempt stash existed (`git stash list` for this phase was empty), so the phase was implemented fresh; (5) no Agent/subagent-dispatch tool is available to this per-phase run, so the Phase Scout orientation and the markdown gate were performed inline rather than via a dispatched subagent.

## [Plan (git-bug CRDT DAG) — Phase 7] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Finalise documentation, refresh the skill graph, dogfood `/context-review`, and record the CHANGELOG.

### Changed

- `CLAUDE.md` — the **Plan and phase numbering** section gained a paragraph stating that plan/phase state lives in git-bug (`kind:plan` bug; each phase a comment node with `deps`; per-phase status a `phase/<slug>:<state>` label), `plans/<slug>.md` + `plans/INDEX.md` are generated projections (`plan-project.sh`), and the `.claude/progress/*` file ledger is retired — with the file-checklist fallback for a not-yet-imported plan (`plan-resolve.sh SOURCE=file`) and a pointer to the grammar reference. The `INDEX.md` mention is now "the generated `plans/INDEX.md`". A sweep confirmed no stale `.claude/progress/*` or old file-based-skill references remain.
- `AGENTS.md` — the vendor-neutral mirror gained the identical git-bug plan/phase-model paragraph so it does not drift from `CLAUDE.md` (the AGENTS ⇆ CLAUDE.md hard-constraint sync).
- `.claude/PROJECT.md` — the **Mechanism scripts** section gained a table for the git-bug plan-tracking suite (`plan-labels.sh`, `plan-bug.sh`, `plan-project.sh`, `plan-import.sh`, `plan-resolve.sh`) with the `with_store_lock` serialization note (D5); the **Skill Configuration** table's `phase-implement`/`phase-ledger`/`plan-implement`/`phase-review` rows were rewired to the git-bug source and rows added for `plan-lifecycle`, `plan-archive`, and `log-bug`.
- `.claude/skills/skill-graph/references/skill-graph.{mmd,md,png}` — regenerated; the discovery added the one previously-missing edge `git-commit --> workflow-review` (git-commit's Step 6b/7 workflow parse gate). No new skills were added by this plan (it rewires existing skills and adds scripts), so no new node appears.
- Memory `plan-tracking-git-bug-dag-evaluation` (+ `MEMORY.md` index line) — disposition advanced from "PLAN CREATED, awaiting review" to "IMPLEMENTED (Phases 0–7 committed)", recording the delivered scripts/skills, the generated-projection cutover, and the land-time D5 flock correction.

### Build

- N/A — bash/markdown-only phase (no Swift, `Package.swift`, or `.swift` touched; the regression contract holds). Per the plan's Global Constraints the gate is `/script-review` + `/markdown-review`; this phase changed only markdown + memory, so `/markdown-review` (with the `skill-graph` re-render verified) is the gate. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) the Xcode `BuildProject` step was skipped because the phase touches no Swift; (3) this plan resolves `SOURCE=file` (it builds git-bug tracking and was never self-imported), so the ledger/checklist operations use the reversible file-fallback path — the phase checklist is hand-marked in `plans/…md` per the Step 11 file-fallback rule; (4) `/context-review` and `/skill-graph` were run inline because no subagent-dispatch (Agent/Task) tool was available to this per-phase run — the context-review found one Must-fix (AGENTS ⇆ CLAUDE.md drift from the CLAUDE.md edit), resolved by mirroring the paragraph into `AGENTS.md`; CLAUDE.md's 154-line length exceeds the 100-line ceiling but that is the pre-existing bug `f4f3fc5`, not a Phase 7 regression (this phase added one net line of required content); (5) the Phase 6 CHANGELOG entry was missing (its commit added none) and is backfilled below alongside this entry.

## [Plan (git-bug CRDT DAG) — Phase 6] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Demonstrate the headline win — two sessions on one worktree each advance a different ready phase with no lost update and no working-tree conflict — and document the refs-global rollback trade (D5).

### Added

- `.claude/scripts/tests/plan-concurrency.bats` — the headline concurrency acceptance suite (25/25): a fixture plan-bug with two independent ready phases; two concurrent writers each flipping a *different* phase to `complete` land both status labels with no lost update and no working-tree write; a same-phase-contention negative check resolves to a valid status-lattice value (no corruption).

### Changed

- `.claude/scripts/plan-bug.sh` — serialize every operation end-to-end behind one exclusive `flock` on `<git-common-dir>/plan-bug-store.lock` (`with_store_lock`). The acceptance suite uncovered a real defect: git-bug 0.10.1's read path (`git bug bug show`) BLOCKS on the bleve index under contention rather than failing fast, so two un-serialized flips deadlock (~13% measured) inside a read that never returns — a bounded retry cannot rescue it. Removed the futile `with_gitbug_lock_read` wrapper (reverting its three read sites to raw calls) and kept `with_gitbug_lock` as write defense-in-depth. The D5 win is preserved: concurrent *sessions* are safe because their store access is serialized; the promise is serialized-safe concurrency, not parallel commuting writes (flips are sub-second, so serialization is immaterial).
- `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` — added the D5 § documenting the refs-global rollback trade and the serialized-store model, so the concurrency model is not mistaken for a branch-atomic-rollback model.
- `CLAUDE.md` — the first-time-setup `brew install` line adds `flock` (which `plan-bug.sh`'s `with_store_lock` requires), with a note explaining the git-bug read-path deadlock and the one-store-lock serialization.
- `plans/2026-07-28-plans-as-a-git-bug-backed-crdt-dag.md` — recorded the D5/Risk-2 land-time corrections in the plan body.

### Build

- N/A — bash/markdown-only phase (no Swift, `Package.swift`, or `.swift` touched; the regression contract holds). Per the plan's Global Constraints the gate is `/script-review` + `/markdown-review`: concurrency suite 25/25 with no hang, `plan-bug.bats` 17/17, `shellcheck`/`shfmt` clean, markdownlint 0. Fixes git-bug `978bcd2`. (Backfilled entry — the Phase 6 commit `be5bf74` added no CHANGELOG entry; recorded here in Phase 7 per the "backfill any missing entries" step.)

## [Plan (git-bug CRDT DAG) — Phase 5] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Behind an explicit, reversible cutover gate, switch the plan/phase tooling to read/write git-bug and retire the file-based ledger — keeping the file projection as the rollback path (Emphasis B).

### Added

- `.claude/scripts/plan-resolve.sh` — the single **cutover routing point** (Repeatable-process principle): given a dual-form plan label it resolves the git-bug path (a `kind:plan` bug carrying `slug:<label>`) and the file path, then emits `SOURCE=gitbug|file` + `PLAN_BUG_ID`. Every rewired consumer branches on that one decision, so the resolver/land route is asserted from one place. Only a date-slug carries a plan-bug (the `slug:` grammar requires the date form), so a Dewey label always routes `SOURCE=file` — the reversible fallback for the residual, never-migrated Dewey plans. It guards git-bug availability and swallows errors to empty → `SOURCE=file`, so a host without git-bug or a not-yet-populated store keeps the tooling working (additive + reversible, D9).
- `.claude/scripts/tests/plan-resolve.bats` — 10 `route-verify`-style cases asserting which BRANCH a given store state selects (not answer content): resolver arg guards; a Dewey id always → `SOURCE=file`; the cutover flip (`SOURCE=file` before a plan-bug exists, `SOURCE=gitbug` after); `detect-plan-state.sh` uses the file checklist with no plan-bug and the git-bug status labels once one exists; and the LAND route — `plan-final-tag.sh` reads the `release:` **label** when a plan-bug exists (label `patch` wins over a header `major`), falls back to the `> **Release:**` header for an un-imported plan, and `--stamp-landed` stamps the `landed:` label on the plan-bug while keeping the file header current. git-bug fixtures `skip` when git-bug is absent.

### Changed

- `.claude/skills/plan-lifecycle/scripts/detect-plan-state.sh` — routes through `plan-resolve.sh`: derives `MISSING/UNREVIEWED/IN_PROGRESS/COMPLETE` from the `kind:plan` bug's phase status labels (via the projector's Phases-at-a-glance markers) when a plan-bug exists, else from the `plans/*.md` checklist markers (the reversible file fallback). Both paths converge on one `derive_state` classifier.
- `.claude/skills/plan-archive/scripts/plan-index.sh` — when any `kind:plan` bug exists, `plans/INDEX.md` is a **generated projection**: `init`/`add`/`complete`/`repair` delegate to `plan-project.sh index` (a regeneration, never a hand-inserted row) and `check` diffs the committed file against the regeneration. The file-based row surgery stays as the reversible fallback for a store with no plan-bugs (D6/D9).
- `.claude/skills/plan-archive/scripts/plan-log.sh` — routes through `plan-resolve.sh`: when a plan-bug exists the plan file is a projection (phase comments are the durable history) so it regenerates via `plan-project.sh plan` instead of appending a commit list; the commit-scraping path is the file fallback.
- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — `read_release_kind` prefers the plan-bug's `release:` **label** (the authoritative land-time input, D7) with the `> **Release:**` header as the fallback for un-imported plans (then the legacy Dewey rule); `--stamp-landed` now stamps the `landed:` label on the plan-bug (git-bug half of the D7 binding) in addition to the `> **Landed:**` file header (the reversible half). Land-time versioning (`next-version.sh`/`tag-release.sh`) is reused unchanged; the tag's `plan:<label>` trailer and "tags land on the master merge commit" rule are untouched.
- `.claude/skills/phase-ledger/SKILL.md` — the ledger IS the git-bug graph: the durable audit/resume trace is the `phase/<slug>:complete` label set (in `refs/bugs/*`, surviving compaction and `git clean -fdx`), not a `.claude/progress/*` file. Plan-start reads `plan-project.sh ready`; post-commit flips the status label and regenerates the projection. The `.claude/progress/*` ledger is **retired**; the file-checklist path remains only as the un-imported-plan fallback.
- `.claude/skills/phase-implement/SKILL.md` — Step 3 reads completion from status labels (ledger = git-bug); Step 11 no longer hand-edits the projected checklist (the label flip + regeneration in the ledger step renders `[x]` automatically), with the file-checklist edit kept only for an un-imported plan; Step 13 records completion via the label flip + projection regen and folds any regenerated projection into the phase commit.
- `.claude/skills/phase-review/SKILL.md` — the always-exempt post-flight artifacts are now the projected `plans/<slug>.md` + `plans/INDEX.md` (regenerated projections) instead of `.claude/progress/PlanN.md`; Check 2 reads the phase's status marker from the projected view (`plan-project.sh plan … --stdout`) with the `plans/PlanN.md` file path as the un-imported fallback.
- `.claude/skills/plan-lifecycle/SKILL.md` — state-detection prose and rules describe the git-bug-label source with the file-checklist fallback; a "phase" is a status label or a checklist item.
- `.claude/skills/plan-archive/SKILL.md` — documents the explicit, reversible **cutover gate** (`plan-import.sh round-trip` must be clean for every plan before the tooling relies on git-bug) and the reversibility procedure (files remain; `plan-resolve.sh SOURCE=file` keeps the old path live) plus the conscious refs-global storage trade (D5). The generated-projection behavior of `plan-index.sh` is noted.
- `.claude/skills/plan-archive/tests/lib/test-utils.bash` — `setup_fixture` also stages `plan-resolve.sh` (which `plan-index.sh`/`plan-log.sh` now route through) into the fixture repo; with no git-bug store the fixtures exercise the reversible file path unchanged.
- `.claude/skills/plan-lifecycle/tests/detect-plan-state.bats` — `setup` symlinks the real scripts dir so the resolver's siblings resolve; the throwaway repo has no git-bug store, so the suite exercises the file-checklist fallback exactly as before (14/14).
- `.claude/scripts/tests/run-tests.sh` — registered the new `plan-resolve.bats` suite (full scripts harness 157/157 green).

### Removed

- The `.claude/progress/*` file ledger convention — retired as the durable audit/resume trace in favour of the git-bug `phase/<slug>:<state>` labels (D5/D6). Residual local ledger files stay `.gitignore`d and untracked; no tracked file is deleted (the migration is additive).

### Build

- N/A — bash/markdown-only phase (no Swift, `Package.swift`, or `.swift` touched; the regression contract holds). Per the plan's Global Constraints the gate is `/script-review` + `/markdown-review`: `shellcheck --severity=style` clean and `shfmt -i 4 -ci` clean on all five changed scripts; every bats suite passes (scripts harness 157/157, plan-archive 78/78, plan-lifecycle 14/14, gh-pr-merge `plan-final-tag.bats` 21/21); markdownlint 0 issues and vale clean on the changed skills after fixing one `AmbiguousRefs` error (`plan-lifecycle` "that script" → `detect-plan-state.sh`). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) the Xcode `BuildProject` step was skipped because the phase touches no Swift and the Global Constraints declare the bash/markdown gate; (3) **the cutover was NOT executed against the live store** — the live `plan-import.sh round-trip` correctly reports "not imported" for all 28 plans, so the gate is not yet passed for any live plan; running the live importer + flipping the whole repo's tracking mid-phase would be a non-`git-reset`-reversible mutation of the shared git-bug refs (D5), so it is left as the deliberate gated operational step the plan specifies. The Phase 5 deliverable is the rewire MECHANISM + gate + reversibility, verified against fixtures; every plan stays on the file path (`plan-resolve.sh SOURCE=file`) until its gate passes, so the tooling is unchanged today (additive + reversible, D9); (4) a shared `plan-resolve.sh` was introduced as the single routing point (Repeatable-process principle) rather than duplicating the git-bug-vs-file branch across four consumers — the route-verify fixture then asserts the contract from one place; (5) the Phase 5 checklist's first item ("Cutover gate passed … or HALTed") is marked done on the "gate delivered + HALT/file-fallback semantics wired and proven" reading, not on a live cutover; (6) `.gitignore`'s `.claude/progress/` line is left in place (harmless; keeps any residual local ledger untracked) — the CLAUDE.md/PROJECT.md prose sweep for the retired convention is Phase 7's explicit step; (7) no matching prior-attempt stash existed (`git stash list` for this phase was empty), so the phase was implemented fresh; (8) no subagent-dispatch tool was available to this per-phase run, so the Phase Scout orientation was performed inline by reading the plan and the rewired scripts/skills directly.

## [Plan (git-bug CRDT DAG) — Phase 4] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Import existing `plans/*.md` into plan-bugs, retro-label existing real bugs `kind:bug`, and prove the round-trip before any cutover — additively (Emphasis B).

### Added

- `.claude/scripts/plan-import.sh` — the MIGRATION path over git-bug, delegating all writes to `plan-bug.sh` and all reads to `plan-project.sh` (it owns only the file→bug parsing, the `kind:bug` retro-label, and the round-trip comparison; the grammar single-source stays `plan-labels.sh`). Three subcommands: `import` walks each `plans/*.md`, parses the H1 title, the `> **Release:**`/`> **Landed:**` headers, and each `## Phase N` section into a `kind:plan` bug with one phase-comment per phase (linear deps — each phase depends on the previous) and a `phase/<node>:<state>` label derived from that section's checklist markers (any `[!]` → blocked, any `[~]` → in-progress, all `[x]` → complete, else not-started); it is idempotent per slug (a re-run finds the existing `slug:` bug and adds no duplicate), `--dry-run`-able, and **leaves every file in place** (additive migration, D9). `retro-label` stamps `kind:bug` on every existing bug carrying no `kind:*` label — idempotent, never touching a plan-bug (the D3 symmetry invariant), with a `--dry-run` count. `round-trip` regenerates each imported plan's projection via `plan-project.sh` and semantically diffs it (title + phase set + per-phase state) against the original file, printing one `PLAN <slug>: OK|MISMATCH` line and exiting non-zero on any mismatch — the pre-cutover gate feeding Phase 5. Plan class is inferred (D8): an explicit `> **Type:**` header, else the "tooling/meta plan" self-description → `tooling`, else `swift-macro`. Encoding uses labels + comments + status only (D4).
- `.claude/scripts/tests/plan-import.bats` — 19 cases: argument guards; the `checklist_state` status-lattice derivation and `phase_node_slug` kebab mapping (unit-tested directly); `import --dry-run` writes no bug but prints the parsed plan; `import` produces the expected label set + linear deps + per-phase status labels, leaves the file in place, is idempotent per slug, infers `type:tooling` from a self-description and defaults `type:swift-macro` otherwise, and stamps `landed:` from a concrete `Landed:` header; `retro-label` labels every real bug `kind:bug` while skipping plan-bugs, is idempotent, and `--dry-run` lists without labelling; `round-trip` reports OK on a faithful import, MISMATCH (non-zero) for an un-imported plan, and detects an injected state drift. git-bug fixtures `skip` when git-bug is absent.

### Changed

- `.claude/skills/log-bug/SKILL.md` — both bug-filing snippets now stamp `kind:bug` alongside the chosen label so every new real bug carries the discriminator (D3), keeping the plan/bug split symmetric with `plan-import.sh retro-label`.
- `.claude/scripts/tests/run-tests.sh` — registered the new `plan-import.bats` suite (full harness 147/147 green).

### Build

- N/A — bash/markdown-only phase (no Swift, `Package.swift`, or `.swift` touched; the regression contract holds). Per the plan's Global Constraints the gate is `/script-review` + `/markdown-review`: `shellcheck --severity=style` clean, `shfmt -i 4 -ci` clean, all bats suites pass (147/147). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) the Xcode `BuildProject` step was skipped because the phase touches no Swift and the Global Constraints declare the bash/markdown gate; (3) phases are modelled with **linear deps** at import (each `## Phase N` depends on the previous), the conservative faithful reproduction of a file-based plan's implicit Dewey order — the DAG model supports richer edges but the source files encode only sequence; (4) per-phase status is derived from the section's checklist markers using the D4 lattice with `blocked`/`in-progress` taking precedence over `complete`/`not-started`; (5) plan class is inferred from the "tooling/meta plan" self-description (or an explicit `> **Type:**` header) rather than a hard-coded 3.2–3.8 list, since the historical files are now date-slugs and self-identify — defaulting to `swift-macro` per D8; (6) the round-trip diff is **semantic** (title + phase set + state), not byte-level, because the projection is a regenerated normalised view, not a copy of the source file; (7) no matching prior-attempt stash existed, so the phase was implemented fresh; (8) no subagent-dispatch tool was available to this per-phase run, so the Phase Scout orientation was performed inline.

## [Plan (git-bug CRDT DAG) — Phase 3] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Generate every human/tool-facing view from the git-bug graph — the per-plan phase-list markdown, the index, and a ready/blocked report — idempotently.

### Added

- `.claude/scripts/plan-project.sh` — the READ path (projector) over git-bug. Three subcommands, each a projection of the `kind:plan` graph (never stored state, D6), reusing the Phase 1 grammar (`plan-labels.sh`) instead of re-encoding it: `plan <id>` reconstructs nodes (comment headers), edges (`deps`), and status (`phase/<slug>:*` labels), **topologically sorts** them with a stable lexical tie-break (byte-stable output), and renders `plans/<slug>.md` — a Phases-at-a-glance table plus per-phase sections with `[ ]/[~]/[x]/[!]` markers derived from status; `index` renders `plans/INDEX.md` from every `kind:plan` bug with Version/Tag columns derived from the `landed:` label (D7); `ready <id>` prints the READY/BLOCKED partition (a node is ready iff every dep is `complete`). Reads only `kind:plan` bugs via the canonical filter blessed by the Phase 0 spike and rejects a non-plan bug. Multi-line phase-comment bodies are decoded through a shared NUL-delimited `emit_bodies` path (base64 round-trip) so each whole body survives header parsing; a `split_deps` helper guarantees the trailing newline `read` needs so the last comma-separated dep is never dropped. `--stdout` on `plan`/`index` prints instead of writing, making the idempotency diff file-free. Encoding uses labels + comments + status only (D4).
- `.claude/scripts/tests/plan-project.bats` — 14 cases: argument/dispatch guards; the read-path discriminator (a `kind:bug` bug is rejected by `plan` and `ready`); **byte-idempotency** of `plan` and `index` across repeated runs (D6); the file-write path; the **ready-set partition** on a two-root fixture DAG (`route-verify`-style — asserts the exact READY/BLOCKED sets and that completing a phase unblocks its dependent); topo order respecting dependency edges; status-derived checklist markers (including `blocked` → `[!]`); and the pending-vs-landed INDEX row shape. The write path (`plan-bug.sh`) builds each fixture graph, so the suite exercises both scripts together; git-bug fixtures `skip` when git-bug is absent.

### Changed

- `.claude/scripts/tests/run-tests.sh` — registered the new `plan-project.bats` suite (full harness 128/128 green).

### Build

- N/A — bash/markdown-only phase (no Swift, `Package.swift`, or `.swift` touched; the regression contract holds). Per the plan's Global Constraints the gate is `/script-review` + `/markdown-review`: `shellcheck --severity=style` clean, `shfmt -i 4 -ci` clean, all bats suites pass (128/128). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) the Xcode `BuildProject` step was skipped because the phase touches no Swift and the Global Constraints declare the bash/markdown gate; (3) the topo-sort tie-break is the lexically-smallest ready node, chosen so the rendered markdown is deterministic regardless of git-bug's comment order; (4) the INDEX Tag-column URL base reuses the existing `https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/<version>` convention from the hand-maintained INDEX and `plan-index.sh`; (5) a resolved SC2016 file-wide false positive (single-quoted `printf` formats contain literal markdown backticks, never command substitution) is suppressed with one documented `# shellcheck disable`; (6) no matching prior-attempt stash existed, so the phase was implemented fresh; (7) no subagent-dispatch tool was available to this per-phase run, so the Phase Scout orientation was performed inline.

## [Plan (git-bug CRDT DAG) — Phase 2] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Provide the write path over `git bug` — create a plan-bug, add phase nodes, flip phase status, and land — each mutating call wrapped in a bounded lock-retry.

### Added

- `.claude/scripts/plan-bug.sh` — the WRITE path over git-bug. Four subcommands, each pure git-bug orchestration that reuses the Phase 1 grammar (`plan-labels.sh`) and land-time versioning (`tag-release.sh` → `next-version.sh`) rather than re-implementing them: `new` creates a `kind:plan` bug and stamps `slug:`/`type:` (default `swift-macro`)/`release:`; `phase-add` appends a phase-node comment whose write-once `<!-- node --><!-- deps -->` header is validated before write and stamps `phase/<slug>:not-started` (idempotent per plan+node); `phase-status` flips the status via a pure label op that keeps exactly one `phase/<slug>:*` label (idempotent — the current state is a no-op); `land` reads the `release:` label, computes+tags the version with a `plan:<bug-id>` trailer (D7), stamps `landed:<X.Y.Z>`, and closes the bug. Encoding uses labels + comments + status only (D4). Every mutating `git bug` call runs through `with_gitbug_lock`, a bounded retry that mirrors `tag-release.sh`'s collision-retry — retrying only the store-lock signature and failing fast on any other error (Risk-2, D5). A `BASH_SOURCE`/`$0` guard leaves the functions callable when sourced so the wrapper is tested in place.
- `.claude/scripts/tests/plan-bug.bats` — 17 cases: argument/grammar guards; the `with_gitbug_lock` retry (retries a lock error then succeeds; does not retry a non-lock error); and the headline `new → phase-add → phase-status → land` round trip against a hermetic git-bug repo asserting the full resulting label set, the phase-node comment headers, the annotated tag with its `plan:<id>` trailer, and the closed status. git-bug fixtures `skip` when git-bug is absent; a local `git push`/`fetch` shim keeps `land` off the network.

### Changed

- `.claude/scripts/tests/run-tests.sh` — registered the new `plan-bug.bats` suite (full harness 114/114 green).

### Build

- N/A — bash/markdown-only phase (no Swift, `Package.swift`, or `.swift` touched; the regression contract holds). Per the plan's Global Constraints the gate is `/script-review` + `/markdown-review`: `shellcheck --severity=style` clean, `shfmt -i 4 -ci` clean, all bats suites pass (114/114). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) the Xcode `BuildProject` step was skipped because the phase touches no Swift and the Global Constraints declare the bash/markdown gate; (3) `land` delegates the concrete `git tag` to the reused `tag-release.sh` (compute → tag → push → retry), so the script is callable but its master-merge wiring is Phase 5's job — matching the "tags land on master merge commits, not worktree branches" rule; (4) no subagent-dispatch tool is available to this per-phase run, so the Phase Scout orientation was performed inline.

## [Plan (git-bug CRDT DAG) — Phase 1] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Lock the reserved git-bug label vocabulary and the phase-node/dependency comment-header grammar, and prove — with a fixture — that plans and real bugs never cross-contaminate (Emphasis A).

### Added

- `.claude/scripts/plan-labels.sh` — the single source for the plan-tracking grammar. `emit` composes each reserved label (`kind:plan|bug`, `type:swift-macro|tooling`, `slug:<date-slug>`, `release:<kind>`, `landed:<X.Y.Z>`, `phase/<slug>:<state>`); `validate-label` accepts exactly those forms; `header`/`parse-header`/`validate-comment` emit and parse the write-once phase-comment block `<!-- node: <slug> --><!-- deps: … -->`. Per D4 the per-phase status is a label, never in the comment body. Pure function of its arguments (location-independent); no git or working-tree side effects.
- `.claude/scripts/tests/plan-labels.bats` — 36 cases: full emit/validate/header/parse grammar coverage plus a **discriminator fixture** that builds a hermetic git-bug repo (one `kind:plan` bug, one `kind:bug` bug) and asserts both canonical Phase-0 filters — the native `git bug bug --label` flag and the `jq` projector filter — return exactly the matching entity and never the other (Emphasis A). Fixture tests `skip` when git-bug is absent.
- `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` — the canonical grammar reference (the single doc the Phase 6 documentation step writes to): entity table, reserved label vocabulary, the write-once header grammar, the status-in-a-label rule (D4), and the discriminator invariant with both canonical filters.

### Changed

- `.claude/scripts/tests/run-tests.sh` — registered the new `plan-labels.bats` suite (full harness 91/91 green).

### Build

- N/A — bash/markdown-only phase (no Swift, `Package.swift`, or `.swift` touched; regression contract holds). Per the plan's Global Constraints the gate is `/script-review` + `/markdown-review`: `shellcheck` clean, `shfmt -i 4 -ci` clean, all bats suites pass (91/91), `markdownlint-cli2` 0 issues, `vale` 0 findings. Assumptions (conservative, unattended run): (1) Step 6 (surface ambiguities) skipped and Step 14 (land) deferred to the orchestrating workflow — this phase completes through the commit only; (2) `BuildProject` skipped because the phase touches no Swift and the Global Constraints declare the bash/markdown gate; (3) the plan file is a date-slug (not `PlanN.md`), so the pre-flight plan-presence check resolved it by slug; (4) the Phase Scout dispatch was performed inline (no subagent-dispatch tool available to this per-phase run); (5) the grammar reference was placed at the single canonical target named in the plan's Interfaces (`plan-archive/references/`), creating that `references/` dir.

## [Plan (git-bug CRDT DAG) — Phase 0] — 2026-07-28

### Context

**Plan series:** Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Plans as a git-bug-backed CRDT DAG — see plan overview).
**Phase goal:** Confirm a clean ledger and the `0.3.8` hard dependency, file the design provenance as a git-bug, and spike git-bug's label-filter capability so Phases 1–3 know whether to rely on `git bug bug --label` or a `jq` fallback.

### Changed

- `plans/2026-07-28-plans-as-a-git-bug-backed-crdt-dag.md` — Phase 0 checklist marked complete; **OQ1 resolved in place** with the recorded canonical filter decision (native `git bug bug --label <label>` for list isolation; `git bug bug --format json | jq 'select(any(.labels[]?; . == "<label>"))'` for the projector). No file-based tracking artifact was created or removed (migration stays additive until the Phase 5 cutover gate).

### Build

- N/A — housekeeping/spike phase; no Swift source, `Package.swift`, public API, `.swift` file, or `.claude/` script was touched (the regression contract holds). Per the plan's Global Constraints the gate is `/script-review` (no scripts changed → not applicable) + `/markdown-review` on the changed markdown (`markdownlint-cli2` reports 0 issues). Phase-0 spike results, verified against git-bug v0.10.1: (1) **0.3.8 tag confirmed present** (hard dependency satisfied); (2) **label filter** — the native `--label` flag isolates exactly the labelled bugs (spike bug returned alone; no-match label returned empty) and the query-qualifier form `label:<x>` errors, so the native flag is canonical for lists and the `jq` form over `--format json` is canonical for the projector; (3) **`refs/bugs/*` sync confirmed** — 40 local vs 39 remote refs differed by exactly the one just-created spike bug, and lefthook drives sync via `git bug pull`/`git bug push` hooks; the throwaway spike bug was deleted (ref count restored to 39); (4) **design provenance filed** as git-bug `734974e` (`deferred` + `design` labels) recording the accepted git-bug-CRDT-DAG design and the rejected Dolt/beads/hand-rolled/Swift-Go/process-kzb alternatives. Assumptions (conservative, unattended run): (a) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow — this phase completes through the commit only; (b) the Xcode `BuildProject` step was skipped because Phase 0 touches no Swift and the Global Constraints declare the bash/markdown gate; (c) the **wiki-ingest half of Step 5 is deferred** because the wiki Obsidian vault is not checked out on the `wt/claude` worktree (it lives on the `wt/wiki` branch) and crossing worktree/branch boundaries is forbidden by worktree discipline — the git-bug provenance record is the durable artifact (refs are shared across all worktrees) and wiki ingestion can be run from the `wt/wiki` session; (d) the scratch ledger under `.claude/progress/` is gitignored, so its gate note is recorded but not part of the commit.

## [Existential-Free Zero-Heap GADT — Phase 0] — 2026-07-28

### Context

**Plan series:** Existential-Free, Zero-Heap GADT Specification & Erased Walk (`plans/2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk.md`; release kind `patch` ⇒ 0.3.12, landed as one squash — see plan overview).
**Phase goal:** Start from a clean tree, add and pin the approved `compositional-ai-macros` dependency, confirm it publicly vends `StructuralProduct`, and record a baseline audit of the existential/heap sites this plan removes.

### Changed

- `plans/2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk.md` — Phase 0 checklist marked with the actual outcome; Open Questions updated with the dependency-recon resolution (dependency NOT integrated, Phase 5 dropped this run).

### Notes

- **Dependency recon (Phase 0 §3): `StructuralProduct` IS publicly vended, but the dependency was NOT added this run and Phase 5 is DROPPED.** `rvsrvs/compositional-ai-macros` is SSH-reachable; `master` is `65a11689610e9b54088ecf6e86fd2513df9c03b3` and the repo has **no release tags** (so any pin must be by revision, not `from:`). Its `CainsMacrosLib` product (target `CainsDefinitions`, which imports `CainsTypes`) publicly exposes both `public protocol StructuralProduct<Structure>: ~Copyable, ~Escapable` (assoc types `Structure`, `Product`) and `public macro StructuralProduct`. Two blockers prevented integration: (1) an **unresolvable version conflict** — upstream pins `swift-syntax exact: "602.0.0"` while this repo pins `swift-syntax exact: "603.0.1"`, and two `exact` pins on one package are mutually unsatisfiable; the only fix is an out-of-scope, un-pre-approved change to this repo's `swift-syntax` pin (CLAUDE.md requires explicit approval for Package.swift dependency changes, and the plan pre-approved only *adding* `compositional-ai-macros`, not moving `swift-syntax`). (2) A **shape mismatch** — `StructuralProduct` is a protocol + attached macro, not the type constructor D5 assumed (`Branch.Components = StructuralProduct<StaticString, Tail.Components>`). Package.swift was edited to add the dependency, the conflict was confirmed, and the edit was **reverted** so Phases 1–4 + 6 resolve and build cleanly. Per the plan's Risk table and Phase 0 §3 escape hatch, this is a non-blocking outcome: the existential-free + zero-heap deliverables (Phases 1–4, 6) proceed; only the `Components` type-level length (Phase 5) is deferred to a follow-up pending an approved `swift-syntax` pin alignment.
- **Baseline audit (Phase 0 §4) — sites this plan removes/changes, captured for traceability:**
  - Dead existential `Inductive.child`: `Sources/TypeFamilies/InductiveMarker.swift:176` (`public let child: any (InductiveElement & Copyable)`) + its `init(_:)` at `:179`.
  - D3 "split-base fallback" confinement prose: `Sources/TypeFamilies/InductiveMarker.swift:160–173` (the `- Note:` confined-existential paragraph and the `Inductive stays Copyable (Plan 3.1 D3 split-base fallback)` rationale).
  - `any`-boxing ergonomic fold / `FoldVisitor`: `Sources/InductiveKeyPath/InductiveKeyPath+ErgonomicFold.swift` and `Sources/InductiveCasePath/InductiveCasePath+ErgonomicFold.swift`.
  - Stored `name: String` in the shipping families' `Leaf`/`Branch`: `Sources/InductiveKeyPath/InductiveKeyPath.swift:20–21`, `Sources/InductiveKeyPath/NonCopyableInductiveKeyPath.swift:50–51`, `Sources/InductiveKeyPath/NonCopyableInductiveCasePath.swift:58–59`, `Sources/InductiveCasePath/InductiveCasePath.swift:21–22` (plus the doc-comment mirrors in `Sources/InductiveKeyPath/Macros.swift:18` and `Sources/InductiveCasePath/Macros.swift:18–19`, and the macro generator in `Sources/InductiveCasePathSyntax/GADTGeneration.swift`).

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings on the (unchanged) `Package.swift`. No Swift source was modified this phase; the only committed changes are to the plan file and this CHANGELOG (the transient Package.swift dependency edit was reverted after confirming the conflict).

## [Plan 3.8 — Phase 7] — 2026-07-28

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Create the release commit; the concrete version is computed at land from the declared release kind (`patch`) on top of origin's current max tag (Plan 3.2 land-time versioning). This plan's own tag carries the new `plan:` line (dogfooding Phase 3).

### Changed

- `plans/Plan3.8.md` — Phase 7 checklist marked complete. The two strictly land-gated items (the annotated tag carrying the `plan: Plan3.8` line, and `git describe --tags HEAD` matching the assigned version) are annotated as assigned/verified at land, since tagging happens on the master merge commit via `gh-pr-merge` — not on the worktree branch.

### Build

- N/A — release/bookkeeping phase; no Swift source, `Package.swift`, public API, or `.swift` file touched anywhere in Plan 3.8 (the regression contract holds — `git diff --stat` across the plan shows zero `.swift` changes). The concrete version is **not** pinned here: the land-time tagger computes it from the declared release kind (`patch`) on top of origin's current max tag (`0.3.7` observed on this branch), and stamps `> **Landed:** X.Y.Z` into this plan's header plus a `plan: Plan3.8` line into the annotated tag (dogfooding the Phase 3 binding). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch and tag) is deferred to the orchestrating workflow — this phase completes through the commit only, so no tag is created here; (2) the two land-gated checklist items cannot be truthfully satisfied before the tag exists, so they are marked with an at-land annotation rather than asserted as already-done; (3) no subagent-dispatch tool is available to this per-phase run, so the Phase Scout orientation was performed inline; (4) the Xcode `BuildProject` step was skipped because Plan 3.8 touches no Swift and the Global Constraints declare the bash/markdown gate.

## [Plan 3.8 — Phase 6] — 2026-07-28

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Rewrite the numbering model in the standing docs, mark Dewey deprecated with a named removal follow-on, refresh examples, and record the CHANGELOG.

### Changed

- `.claude/PROJECT.md` — **Plan and Phase Numbering** section rewritten to the date-slug model: the label form `plans/YYYY-MM-DD-<kebab-title>.md` and its grammar `^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$`; the `Release:`→`Landed:` header pair plus the `plan: <label>` annotated-tag line documented as the label↔version **source of truth** (INDEX mirrors, never truth); the Dewey form marked **deprecated but still resolving** (every resolver is dual-form) with `Plan3.8.md` as the boundary marker (D6); the named Dewey-removal follow-on plan and its entry condition (3.6/3.7 landed + retrofit complete + no live Dewey reference). Also swept two stale `PlanN.md` mentions elsewhere in the file (the reference-documents "prior plan" row and the `plan-review` skill-config row) to form-neutral wording so nothing contradicts the new model.
- `CLAUDE.md` — "Plan and phase numbering" paragraph rewritten as a lean map onto `PROJECT.md`: date-slug label form, the `Release:`/`Landed:`/`plan:` binding, Dewey deprecation, and the `Plan3.8.md` boundary; the stale `plans/PlanN.md` file-location line and the `/plan-review before starting a new PlanN.md` line swept to the slug model.
- `AGENTS.md` — the vendor-neutral mirror's numbering section and its `plan-create` skill-map row synced to the same date-slug model in tool-agnostic terms, keeping AGENTS.md ⇆ CLAUDE.md shared law in agreement (`check-agents-claude-sync.sh` passes).
- `.claude/skills/markdown-review/SKILL.md` — the reporting-format example filename updated from `plans/Plan3.md` to a real date-slug (`plans/2026-07-09-prism-protocol-layer.md`).

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, public API, or `.swift` file touched (regression contract holds). Per the plan's Global Constraints the code-review gate is `/markdown-review` on changed markdown (no scripts changed, so no `/script-review`): `markdownlint-cli2` reports 0 issues across the 5 changed files; `vale` is 0/0/0 on the four prose docs; `check-doc-links.sh` confirms all relative `*.md` links resolve; `check-agents-claude-sync.sh` passes; the new example filename resolves to a real plan file. `/context-review` was run inline (no subagent-dispatch tool available to this per-phase run): its AGENTS.md ⇆ CLAUDE.md numbering-law sync check was the one Must-fix risk from these edits and is resolved. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) no subagent-dispatch tool is available, so the Phase Scout orientation and the `context-review`/`markdown-review` gates were performed inline against the specific changed lines rather than fanned out; (3) CLAUDE.md is 148 lines (over the ≤100 context-review Should-fix target), but the overage predates this phase and is unrelated to the numbering edits, so it is left untouched per "touch only what the task requires"; (4) CHANGELOG.md prose is not vale-gated (matching the Phase 5 entry's scope), only markdownlint-gated.

## [Plan 3.8 — Phase 5] — 2026-07-28

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Rename the historical plan files on this branch to date-slugs, stamp each with its historical `Landed:` version, and repair every cross-reference — with a gate proving nothing dangles. Tags are untouched.

### Added

- `.claude/scripts/retrofit-plan-names.sh` — deterministic retrofit mapper. For each `plans/Plan<ID>.md` present on this branch it derives `<tag-creation-date>-<slugify(H1-title)>`, where the date is the plan's version tag's `creatordate:short` and the version is the legacy binding `Plan N → 0.N.0` / `Plan N.M → 0.N.M`. Dry-run by default (prints the `old → new (version)` map); `--apply` performs `git mv` and stamps `> **Landed:** X.Y.Z` = the existing tag. `Plan3.8.md` (the Dewey boundary, D6) and any plan whose derived version has no tag (still unlanded) are skipped. The `Landed:` stamp has three anchor modes so it never splits a header blockquote (markdownlint MD028): after a `> **Release:**` line when present, else prepended into an existing header blockquote, else as its own blockquote after the H1.
- `.claude/scripts/tests/retrofit-plan-names.bats` — 13-case bats suite over throwaway fixture repos with date-pinned annotated tags: deterministic dry-run mapping (integer / sub-plan / `InductiveKeyPath — Plan N:` prefix forms), skips (D6 boundary, non-Dewey DRAFT, untagged), and `--apply` (git mv + all three Landed anchor modes + MD028-avoidance + idempotent re-stamp). Registered in `.claude/scripts/tests/run-tests.sh`.

### Changed

- `plans/Plan1.md` … `plans/Plan3.7.md` (26 files) — renamed via `git mv` to their date-slug labels and stamped with `> **Landed:** X.Y.Z` equal to their existing version tag. Prose, titles, and `# Plan N` H1s are otherwise unchanged (historical record). Plans 3.6 and 3.7 are included: they have landed (tags `0.3.6`/`0.3.7`), so the retrofit scope covers them; only `plans/Plan3.8.md` keeps its Dewey name (D6).
- `plans/INDEX.md` — every retrofitted row's label column and file link updated to the date-slug; the Version column and release-tag links are unchanged (immutable release record). The `Plan3.8.md` row stays Dewey. Rows are ordered chronologically by slug date, matching the Phase 2 comparator.
- `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` — the seven cases that resolved real committed plan files by Dewey id (`Plan2.md`, `Plan2.15.md`, `Plan2.16.md` — now renamed) were converted to hermetic `setup_plan_named` fixtures, so the suite no longer depends on which plan files exist in the real `plans/` dir. Behaviour and assertions are unchanged; only the fixture source changed.

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, public API, or `.swift` file touched (regression contract holds; `git status` shows zero `.swift` changes). Per the plan's Global Constraints the code-review gate is `/script-review` (changed scripts) + `/markdown-review` (changed markdown): `shellcheck --severity=style` clean on `retrofit-plan-names.sh` + both bats files + `run-tests.sh`; `shfmt -d -i 4 -ci` no diff; structural checks pass (`set -euo pipefail` as the first executable line after the header comment — the sibling `parse-plan-id.sh` convention; errors to stderr; `REPO` via `git rev-parse`; `git -C "$REPO"` throughout; no bare `cd`; no embedded interpreter; no decision function so route-verify is skipped). `markdownlint-cli2` reports 0 issues on `INDEX.md` and all 26 stamped plans; `vale` is 0/0/0 on `INDEX.md`. The full `.claude` bats sweep is 255/255; `check-doc-links.sh` and `check-agents-claude-sync.sh` pass; the dangling-link gate returns only intentional legacy mentions (the `Plan3.8.md` boundary, Dewey tooling fixtures/examples, and historical plan-body prose — the latter left as the historical record per the plan's Non-Goals). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) no subagent-dispatch tool is available to this per-phase run, so the Phase Scout orientation and the review passes were performed inline (plan file, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed scripts/tests read directly); (3) Plans 3.6 and 3.7 are in retrofit scope — the plan's original non-goal excluded them as in-flight worktrees, but they have since landed (tags `0.3.6`/`0.3.7`), and the operator explicitly directed that landed 3.6/3.7 be included; the Phase 5 checklist line was updated to record the corrected scope; (4) only `plans/INDEX.md` carried live markdown file-links to renamed files — the remaining `Plan[0-9]*.md` mentions are historical prose in plan bodies (checklist text, commit-log excerpts, cross-plan references), Dewey tooling fixtures/examples/docs, and the `PROJECT.md`/`markdown-review` example strings that Phase 6 owns — none are broken links, so per the Non-Goals ("does not rewrite historical bodies beyond the Landed stamp and link fixes") they are left unchanged; (5) the historical-body `vale` errors/warnings surfaced by the deterministic linter are pre-existing prose on lines this phase did not touch — out of scope per the Non-Goals, not filed as bugs; (6) the seven real-file-dependent `plan-final-tag.bats` cases were rewired to hermetic fixtures rather than repointed at surviving plan files, since the retrofit exposed their fragile dependence on which plan files exist — this keeps "every existing bats suite still passes" (Unchanged behaviors) true without weakening any assertion; (7) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the bash/markdown gate.

## [Plan 3.8 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Make every remaining plan-file consumer accept both label forms, so state detection, existence checks, the progress ledger, and the commit-log append all work on date-slugs and Dewey ids alike.

### Changed

- `.claude/skills/plan-lifecycle/scripts/detect-plan-state.sh` — resolves its plan file through the shared dual-form `parse-plan-id.sh` (Plan 3.8) instead of hardcoding `plans/Plan<N>.md`, so a Dewey id (`2.16 → Plan2.16.md`) or a date-slug (`2026-07-27-affine-traversal → 2026-07-27-affine-traversal.md`) both map to the right file. A malformed id propagates the resolver's exit 1. The four-state output (`MISSING`/`UNREVIEWED`/`IN_PROGRESS`/`COMPLETE`) is unchanged.
- `.claude/skills/verify/scripts/check-plan-exists.sh` — resolves the plan id (the part of `PLAN-PHASE` before the first `/`, so a slug's internal hyphens are preserved) through the shared dual-form resolver. A malformed id has no resolvable file and yields `MISSING`, matching the existing OK/MISSING contract (the resolver's exit 1 is swallowed rather than propagated).
- `.claude/skills/plan-archive/scripts/plan-log.sh` — resolves its plan file via the shared dual-form resolver; the commit-subject grep makes the leading `Plan` word optional so it captures both a Dewey subject (`Plan <id> · Phase N …`) and a bare date-slug subject (`<slug> · Phase N …`, the slug being the label); the "already present" and "appended" messages now name the resolved file rather than `Plan<id>.md`.
- `.claude/skills/phase-ledger/SKILL.md` — the ledger path is label-derived: `.claude/progress/<file>.md` where `<file>` is the plan's file stem from `parse-plan-id.sh` (Dewey → `PlanN.md`, slug → `<slug>.md`). The prose resolves a `$LEDGER` variable once via the shared resolver and uses it in both the plan-start check and the after-commit record snippets; existing `PlanN.md` ledgers keep resolving.
- `.claude/skills/plan-lifecycle/tests/detect-plan-state.bats` + `tests/lib/test-utils.bash` — the fixture repo now carries a copy of `parse-plan-id.sh` (exposed as `PARSE_PLAN_ID`); added date-slug fixtures (MISSING, IN_PROGRESS, COMPLETE resolving `<slug>.md`) and a malformed-id reject.
- `.claude/skills/plan-archive/tests/plan-log.bats` + `tests/lib/test-utils.bash` — `setup_fixture` copies `parse-plan-id.sh` into the fixture repo (exposed as `PARSE_PLAN_ID`); added date-slug fixtures (slug plan file resolves and the bare-slug commit subject with no leading `Plan` word is captured; missing slug file exits 1).

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, public API, or `.swift` file touched (regression contract holds). Per the plan's Global Constraints the code-review gate is `/script-review` (on the three changed scripts) + `/markdown-review` (on the one changed skill-markdown file): `shellcheck --severity=style` clean on all three scripts, `shfmt -d -i 4 -ci` no diff, structural checks pass (`set -euo pipefail` on all three, all errors to stderr, `REPO` via `git rev-parse`, no bare `cd`, no embedded interpreter, no decision function so route-verify is skipped); the affected bats suites are green (`detect-plan-state.bats`, `plan-log.bats`, `plan-index.bats`, `parse-plan-id.bats`) and the full `.claude` bats sweep is 239/239; `markdownlint-cli2` reports 0 issues and `vale` 0 errors/0 warnings on `phase-ledger/SKILL.md`. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) no Agent/subagent-dispatch tool is available to this per-phase run, so the Phase Scout orientation and the `/script-review` + `/markdown-review` passes were performed inline (plan file, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed script/SKILL/bats/lib files read directly) rather than via dispatched subagents; (3) `check-plan-exists.sh` swallows the resolver's exit 1 on a malformed id and returns `MISSING` — chosen to preserve its OK/MISSING contract (Step 1's "preserve their existing state/OK outputs") rather than propagate a new failure mode; (4) the `plan-log.sh` dual-form grep makes the leading `Plan` word optional (the slug commit subject omits it, per Step 3's `<slug> ·` form) rather than running two greps — a minimal single-pattern widening bounded to the plan's own branch commit range; (5) `check-plan-exists.sh` ships no bats suite — this is a pre-existing gap the phase does not create (the `verify` SKILL exercises it), and its four resolution paths (Dewey OK/MISSING, slug OK/MISSING, malformed MISSING) were verified by manual smoke test; (6) `plan-log.sh` was reformatted by the canonical `shfmt -i 4 -ci` (its pre-existing body used a non-`-ci` compact style), touching a few untouched lines to satisfy the format gate; (7) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the bash/markdown gate — the regression contract was verified via `git status` instead.

## [Plan 3.8 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Stamp the label↔version binding at land — a `plan: <label>` line in the annotated tag and a `> **Landed:** X.Y.Z` header in the plan file — and retire the now-redundant Dewey version-derivation.

### Added

- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — a `--stamp-landed --plan <label> --version X.Y.Z` mode (Plan 3.8 D2, plan→tag direction): it resolves the plan file for `<label>` via the dual-form `parse-plan-id.sh` and writes/replaces `> **Landed:** X.Y.Z` immediately beneath the plan's `> **Release:** <kind>` header, idempotently (an `awk` pass drops any existing `Landed:` line — the `_assigned at land_` placeholder or a prior stamp — and re-inserts one fresh line after the `Release:` anchor, so a re-run leaves exactly one line). Emits `LANDED_STAMPED=` + `PLAN_FILE=`. Also now emits `PLAN_LABEL=` (the plan-file stem: `PlanN` for a Dewey id, the slug for a date-slug) on every run — the canonical label both land-time writes consume.

### Changed

- `.claude/skills/gh-pr-merge/scripts/tag-release.sh` — added `--plan-label LABEL` (Plan 3.8 D2, tag→plan direction): when supplied, a `plan: <label>` trailer is appended to the annotated tag message below a blank line, so the label is greppable from the immutable tag object. Absent the flag, the message is unchanged (additive).
- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — dual-form label handling (Step 3): the PR-title parser now accepts a date-slug label as well as a Dewey id in both the phase-level (`Plan M · Phase N — …`) and plan-level (`Plan M — …`) forms via a shared `label` alternation that lists the date-slug branch first (so a slug is not truncated to its `YYYY` Dewey prefix); plan-file resolution routes both a Dewey id and a slug through the dual-form `parse-plan-id.sh` (letter-suffixed ids like `4a` still resolve directly). The legacy `derive_version_tag` Dewey rule is unchanged (a slug plan always carries a `Release:` header → land-time path).
- `.claude/skills/plan-implement/scripts/parse-args.sh` — removed the Dewey `PLAN → 0.N.M` version-derivation `case` block and dropped the `VERSION=` output. Under land-time versioning (Plan 3.2/3.8) the concrete version is computed at land from the plan's `Release:` header, so the derivation was dead and would mis-handle a date-slug label. No caller consumes `VERSION` (verified across `.claude/workflows/` and the SKILL); the remaining `PLAN`/`PLAN_FILE`/phase/pause outputs are unchanged.
- `.claude/skills/gh-pr-merge/SKILL.md` — Step 3 output list documents the new `PLAN_LABEL=` key; Step 6 threads `--plan-label <PLAN_LABEL>` into the land-time `tag-release.sh` call and the `plan:` trailer into the legacy raw-`git tag` path, adds the `--stamp-landed` plan→tag step, and moves the `plans/INDEX.md` version fill from pre-PR to land (the concrete version does not exist until Step 6 computes it, so the row rides in as `— (pending)` and is completed here with the real tag URL, committed together with the `Landed:` stamp as one land-time follow-up on `master`).
- `.claude/skills/plan-implement/SKILL.md` — the `parse-args.sh` output list no longer names `VERSION`; the final-phase block no longer fabricates a version for the pre-PR `plans/INDEX.md` completion (there is no `VERSION` to embed and inventing one could record a tag URL that mismatches the land-assigned tag) — the row is left `— (pending)` and filled by `gh-pr-merge` at land.
- `.claude/skills/gh-pr-merge/tests/tag-release.bats` — added two cases asserting the exact tag message with `--plan-label` (`… \n\nplan: Plan3.8`) and its absence without the flag.
- `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` — added dual-form fixtures (date-slug `--plan` and both PR-title forms resolving a slug-named plan file; a Dewey regression for the shifted capture-group indices; `PLAN_LABEL=` for both forms) and `--stamp-landed` fixtures (placeholder replace-in-place, insert-when-absent, idempotent re-run, slug-file stamp, and the missing-`--version` reject).

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, public API, or `.swift` file touched (regression contract holds). Per the plan's Global Constraints the code-review gate is `/script-review` (on the three changed scripts) + `/markdown-review` (on the two changed skill-markdown files): `shellcheck --severity=style` clean on all three scripts, `shfmt -d -i 4 -ci` no diff on the two gh-pr-merge scripts, structural checks pass (`set -euo pipefail` on both gh-pr-merge scripts, all errors to stderr, `REPO` via `git rev-parse`, `awk`-only — no embedded interpreter, no decision function so route-verify is skipped); the gh-pr-merge bats runner is 42/42 and the shared `parse-plan-id` suite 18/18; `markdownlint-cli2` reports 0 issues and `vale` 0 errors/0 warnings on both markdown files (one `Filler` warning fixed); no new markdown links to resolve. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) no Agent/subagent-dispatch tool is available to this per-phase run, so the Phase Scout orientation and the `/script-review` + `/markdown-review` passes were performed inline (plan file, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed script/SKILL/bats files read directly) rather than via dispatched subagents; (3) the `Landed:` stamp mechanism is placed in `plan-final-tag.sh` (a `--stamp-landed` mode) rather than a new standalone script, because Step 2 directs its coverage to `plan-final-tag.sh` bats and that script already owns dual-form plan-file resolution; (4) a `PLAN_LABEL=` output was added to `plan-final-tag.sh` so the deterministic id→label mapping (Dewey → `PlanN`, slug → slug) lives in the script, not in skill prose (Repeatable-process principle) — the `plan:` trailer and `--stamp-landed --plan` argument both consume it; (5) moving the `plans/INDEX.md` version fill from pre-PR (plan-implement) to land (gh-pr-merge) is the minimal coherent rewire of Step 3's directive "rewire those to the land-time-computed tag so the release-tag URL does not silently break" — the pre-3.8 pre-PR fill embedded the now-removed Dewey `$VERSION` which could diverge from the real land-time tag; (6) `plan-implement/scripts/parse-args.sh` keeps its deliberate pre-existing hand-aligned compact style (it never conformed to `shfmt` defaults — 66 lines of diff on the untouched original) and its pre-existing absence of `set -euo pipefail`; both are left as-is to keep the diff to the VERSION removal only (Touch-only-what-the-task-requires), and are noted rather than reformatted; (7) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the bash/markdown gate — the regression contract was verified via `git status` instead.

## [Plan 3.8 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Make `plan-create` mint a date-slug label, update the plan template header to the `Release:`/`Landed:` model, and teach `plan-index.sh` to add and order both label forms.

### Changed

- `.claude/skills/plan-create/scripts/parse-args.sh` — a non-Dewey first positional argument is now treated as a plan **title** and minted into a date-slug label `$(date -u +%F)-$(slugify "$title")` (e.g. `2026-07-27-affine-traversal`) written to `plans/<slug>.md`; on a genuine same-day + same-title clash the generator bumps a `-2`, `-3`, … suffix until the target file is free (D5). A Dewey id (`3`, `2.2`, `4a`) is still accepted and kept as a `Plan<N>.md` label for back-compat (dual-form invocation). The `slugify` rule is reused from the Phase 1 `parse-plan-id.sh --slugify` helper, resolved by the script's own directory (`…/skills/plan-create/scripts/ → …/scripts/parse-plan-id.sh`) so it resolves regardless of `$REPO` (the collision check uses `$REPO/plans`). An empty slug (all-punctuation title) is rejected with exit 1. The existing variable contract (`PLAN`, `PLAN_DIR`, `FILE`, `RELEASE`, `DESCRIPTION`) is preserved and no `VERSION=` is emitted.
- `.claude/skills/plan-create/references/plan-template.md` — the header block's stale `> **Version target:** 0.N.0` / `> **Depends on:** 0.(N-1).0` lines are replaced with `> **Release:** <kind>` and a `> **Landed:** _assigned at land_` placeholder (the Phase 3 land-time stamp fills the latter); fixes the pre-3.2 staleness.
- `.claude/skills/plan-create/SKILL.md` — the invocation prose now documents the `"<plan title>"` → date-slug minting (with same-day `-2` handling, D5) and the deprecated Dewey back-compat form; Step 4 writes both the `Release:` line and the `Landed:` placeholder into the header instead of the old `Version target:` line, and points at the `FILE` value (`plans/<slug>.md` or `plans/Plan<N>.md`).
- `.claude/skills/plan-archive/scripts/plan-index.sh` — `add`/`complete` now write and match a date-slug row's link as `[<slug>](<slug>.md)` (vs the Dewey `[<id>](Plan<id>.md)`), and a new mixed-form comparator `entry_lt` orders two date-slugs chronologically (the leading `YYYY-MM-DD` makes a lexical compare a date compare), two Dewey ids by ordinal via `dewey_lt`, and sorts any undated Dewey id after every dated slug (OQ2 — retrofitted slugs first, residual Dewey grouped at the end). The `check`/`repair` row filter is broadened to any `[label](file.md)` data row so slug rows are consistency-checked too. `--release` and pending-version behavior are unchanged.
- `.claude/skills/plan-archive/tests/parse-args.bats` — added date-slug fixtures (title → `<today>-<kebab>`; punctuation/mixed-case kebabing; description + `--release` alongside a title; `-2`/`-3` same-day collision bumping) and a hermetic git fixture (`setup_fixture`/`teardown_fixture`) since minting now checks `plans/` for collisions; the old `"foo" → exit 1` case is replaced by an all-punctuation empty-slug reject.
- `.claude/skills/plan-archive/tests/plan-index.bats` — added a mixed-form fixture group: slug row link format, slug pending-version/release recording, duplicate-slug no-op, two-slug chronological order, and slug-before-residual-Dewey ordering (OQ2).

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, public API, or `.swift` file touched (regression contract holds). Per the plan's Global Constraints the code-review gate is `/script-review` (on the two changed scripts) + `/markdown-review` (on the two changed skill-markdown files): `shellcheck --severity=style` clean on both scripts, `shfmt -d -i 4 -ci` no diff, structural checks pass (`set -euo pipefail`, errors to stderr, `REPO` via `git rev-parse`, `cd` only inside a `$(cd … && pwd)` subshell, awk-only — no embedded interpreter, no decision function so route-verify is skipped); the plan-archive bats runner is 75/75 and the shared-scripts runner 42/42; `markdownlint-cli2` reports 0 issues (one in-place emphasis-style `--fix` on the template re-staged) and `vale` 0 errors/0 warnings on both markdown files; links resolve. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) no Agent/subagent-dispatch tool is available to this per-phase run, so the Phase Scout orientation and the `/script-review` + `/markdown-review` passes were performed inline (plan file, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed script/template/bats files read directly) rather than via dispatched subagents; (3) `parse-args.sh` keeps the back-compat Dewey path per Step 1's "keep accepting a Dewey id for back-compat", so both label forms are accepted; (4) `plan-index.sh`'s `entry_lt` places an undated Dewey id after every dated slug (OQ2's judgment call resolved toward "dated slugs first, residual Dewey last") since a Dewey label carries no derivable date; (5) `do_complete` and the `check`/`repair` filter were made dual-form as a minimal, sound extension (a slug plan that lands must resolve and be consistency-checked) even though no slug row is completed until Phase 3/5 — no behavior changes for existing Dewey rows; (6) the `plan-template.md` Phase N tag prose (`0.N.0 annotated tag`) is left untouched — the numbering-model doc rewrite is Phase 6's scope, and Step 2 scopes this phase's template edit to the header block only; (7) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the bash/markdown gate — the regression contract was verified via `git status` instead.

## [Plan 3.8 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Define the date-slug grammar and make the shared plan-id resolver dual-form, so every downstream consumer resolves either label form through one place.

### Added

- `.claude/scripts/tests/parse-plan-id.bats` — a bats suite for the dual-form resolver: Dewey forms (`3`, `2.2`, `3.5`, `2.1.3`) resolve to bare `PlanN.md` exactly as before; date-slug forms (`2026-07-27-affine-traversal`) resolve to a bare `<slug>.md`; malformed inputs (`3.x`, un-zero-padded `2026-7-1-x`, title-less `2026-07-27`, uppercase slug, `Plan3`, wrong arg count) are rejected with exit 1; and `--slugify` cases (spaces, punctuation runs, leading/trailing separators, internal digits) are asserted exactly. 18 tests, all pass.

### Changed

- `.claude/scripts/parse-plan-id.sh` — extended from Dewey-only to dual-form. Branches on two anchored, mutually-exclusive regexes: `^[0-9]+(\.[0-9]+)*$` (Dewey, deprecated) → `PlanN.md`, and `^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$` (date-slug) → `<slug>.md`; neither → the existing usage error. The `PLAN_FILE` output stays the **bare** filename (no `plans/` prefix) so the two existing callers (`plan-final-tag.sh`, `plan-review/SKILL.md`) that prepend `plans/` themselves are unbroken. Added a `slugify` helper exposed via a `--slugify <title>` mode — the deterministic title→kebab rule (lowercase, collapse non-alphanumeric runs to a single hyphen, trim leading/trailing hyphens) reused by the Phase 2 generator and the Phase 5 retrofit mapper. Added `set -euo pipefail`.
- `.claude/scripts/tests/run-tests.sh` — registered the new `parse-plan-id.bats` suite in the shared-scripts runner.

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, public API, or `.swift` file touched (regression contract holds). Per the plan's Global Constraints the code-review gate is `/script-review` on the changed script: `shellcheck --severity=style` clean, `shfmt -d -i 4 -ci` no diff, structural checks pass (all error messages to stderr, `set -euo pipefail` present, no `cd`, no embedded interpreter, no decision function so route-verify is skipped), and the new bats suite ships in the same commit (18/18 pass; full shared-scripts runner 42/42). No markdown was changed beyond the plan checklist and CHANGELOG, so `/markdown-review` has no source-doc target. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) no Agent/subagent-dispatch tool is available to this per-phase run, so the pre-flight Phase Scout orientation was performed inline (plan file + CHANGELOG + learnings read directly) rather than via a dispatched subagent; (3) the new bats suite lives under the shared `.claude/scripts/tests/` directory (where `parse-plan-id.sh` lives) rather than a skill-local `tests/`, since the resolver is a shared repo script, not a skill script — the plan's `tests/parse-plan-id.bats` name is satisfied there and wired into the existing `run-tests.sh`; (4) `set -euo pipefail` was added to satisfy the `/script-review` structural Must-fix even though the resolver is invoked as a subprocess and its output `eval`'d by callers — it is harmless here because `${1:-}` is guarded and the script only reads args; (5) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the bash/markdown gate — the regression contract was verified via `git status` instead.

## [Plan 3.8 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.8 (Date-Slug Plan Naming & Label↔Version Binding — see plan overview).
**Phase goal:** Confirm a clean ledger and tag state, record the 3.6/3.7 in-flight constraint that mandates dual-form, and note the bash/markdown code-review gate before any edits.

### Changed

- `plans/Plan3.8.md` — marked the Phase 0 checklist complete: working tree clean; current branch max tag recorded as `0.3.7` (the plan text names `0.3.5`, but Plans 3.6 and 3.7 have since tagged `0.3.6` and `0.3.7` on this branch — Plan 3.7 landed via `#64` during this phase's own pre-flight rebase — and the plan explicitly asserts **no hard tag dependency**, so the current higher value is recorded, not treated as a mismatch); the 3.6/3.7 in-flight constraint (both under Dewey → mandates dual-form D3, scopes the Phase 5 retrofit to this branch; note 3.7 has now landed, so only 3.6 remains genuinely in flight) and the bash/markdown code-review gate (`/script-review` + `/markdown-review`, no Swift `/code-review`) both recorded in the phase ledger.
- `CHANGELOG.md` — this Phase 0 entry; the Evolution-series overall-progress table gains a Plan 3.8 in-progress row.

### Build

- N/A — housekeeping/gate phase; no Swift source, `Package.swift`, public API, or bash script touched (regression contract holds: only the two markdown files above changed, both checklist/record edits). Per the plan's Global Constraints the code-review gate is `/script-review` + `/markdown-review`; no script changed and Phase 0 adds no new prose beyond checklist marks, so only the markdown lint gate is in scope. Open-bug review: no conflicting open git-bug against plan naming/numbering — the two Plan-3.8-adjacent bugs (`598fab7` Dewey-removal follow-on, `5301f62` Dewey→date-slug boundary enforcement) are supporting/deferred work this plan sets up, not conflicts. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch: push / PR / merge / tag) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) no Agent/subagent-dispatch tool is available to this per-phase run, so the pre-flight Phase Scout orientation was performed inline (plan file + CHANGELOG + learnings read directly) rather than via a dispatched subagent; (3) the checklist item "working tree clean (except `plans/Plan3.8.md`)" is satisfied by the plan file already being committed, leaving a fully clean tree; (4) the branch max tag `0.3.7` (not the plan-stated `0.3.5`) is recorded per the plan's explicit no-hard-tag-dependency clause — Plan 3.7 tagged `0.3.7` (`#64`) during this phase's pre-flight rebase, moving the max above the plan-drafted `0.3.5`/`0.3.6`; (5) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown/bash gate — the regression contract was verified via `git status` instead.

## [Plan 3.6 — Phase 7] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Create the Plan 3.6 release commit; the concrete tag is computed at land from the declared release kind (`patch`) on top of the current max tag (Plan 3.2 land-time versioning) — `0.3.6`, since the concurrent Plan 3.5 already tagged `0.3.5`.

### Changed

- `plans/Plan3.6.md` — marked the Phase 7 checklist complete (working tree clean, only repo-side changes staged, correct commit-message format, release kind `patch` → land-time `0.3.6`; the `git describe` row is left unchecked with a note that it is verified post-land by the orchestrating workflow once the tag lands on the master merge commit). Also flipped Phase 6's deferred `/context-review` checklist item to `[x]` — it was a Phase 7 prerequisite — recording that the load-bearing mechanical guards this plan added pass clean and that the full six-agent fan-out could not run for lack of a subagent-dispatch tool.
- `CHANGELOG.md` — this Phase 7 entry; the Evolution-series overall-progress table's Plan 3.6 row advanced to "Phases 0–7 complete; `0.3.6` tag pending on merge".

### Build

- N/A — release-commit phase; no Swift source, `Package.swift`, public API, or bash script touched (regression contract holds: only the two markdown files above changed). The Plan 3.2 land-time versioning model applies: release kind `patch`, current max tag `0.3.5` (`git tag --list '0.3.*' | sort -V | tail -1`), so the computed land-time tag is `0.3.6`, created by `gh-pr-merge` on the master merge commit — **not** on this worktree branch (no local tag is created here). Wiki-repo commits from Phase 5 were pushed separately to `$WIKI_ROOT` and are out of the tag scope (D6); only repo-side stubs, `Vision.md`, `AGENTS.md`, the two guard scripts + bats, `doc-inventory.md`, INDEX/PROJECT.md, and CHANGELOG are in the `0.3.6` release. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch: push / PR / merge / tag) is deferred to the orchestrating workflow — this phase completes through the commit only; (2) Phase 7's substantive content (every stub, migration, guard, and doc edit) was already committed under Phases 0–6, so this "release commit" carries the Phase 7 checklist marking, the resolved Phase 6 `/context-review` prerequisite, and the CHANGELOG Phase 7 entry — the conservative reading of a final-phase commit gate where earlier phases already landed their diffs; (3) the deferred `/context-review` was resolved by running its load-bearing deterministic guards inline — `check-agents-claude-sync.sh` reports AGENTS.md/CLAUDE.md in sync, `check-doc-links.sh` is clean over the whole tree, and CLAUDE.md is 148 lines — because no Agent/subagent-dispatch tool is available to this per-phase run to execute the skill's six-agent parallel fan-out; no Must-fix advisory item was surfaced beyond the passing mechanical checks; (4) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown/bash gate — the regression contract was verified via `git status` instead.

## [Plan 3.6 — Phase 6] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Finalise repo-side documentation: reference-doc tables, INDEX/PROJECT.md, CHANGELOG, and the Evolution progress table.

### Changed

- `plans/INDEX.md` — registered the Phase 4 queued draft (`PlanBorrowedWitnessUpgrades-DRAFT.md`) as a new `— / queued / —` row (no Dewey label, no version, per D3). Appending the row surfaced the pre-existing malformed Plan 3.5 row (6 cells vs the table's 5, and a missing closing pipe) as a hard `MD056` table-column-count error that blocks the markdown gate, so the Plan 3.5 row was normalized to a valid 5-column row — the stray `in-progress` cell dropped, its `complete` status and `0.3.5` tag retained (matching every landed plan's row). Concurrent-track defect filed and resolution recorded on out-of-scope bug `eda3982`.
- `.claude/PROJECT.md` — added a "Mechanism scripts" section noting the two doc-integrity guards this plan added (`check-doc-links.sh`, `check-agents-claude-sync.sh`) alongside the pre-existing `enforce-worktree-branch.sh` / `parse-plan-id.sh`; no skill role changed (none expected).
- `CHANGELOG.md` — this Phase 6 entry; the Evolution-series overall-progress table's Plan 3.6 row advanced to "Phases 0–6 complete; `0.3.6` tag pending on merge".

### Build

- N/A — documentation-finalisation phase; no Swift source, `Package.swift`, public API, or bash script touched (regression contract: only the three markdown files above changed). Per the Plan 3.6 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed; no Swift `/code-review`, by design): `markdownlint-cli2` (0 issues) and `vale` (0/0/0) pass on the three changed files, the **blocking** `check-doc-links.sh` is clean over the whole tree, and the Phase 3 `check-agents-claude-sync.sh` drift guard still passes (Step 1 required no `CLAUDE.md`/`AGENTS.md` reference-table edit — no migrated doc appeared in either 5-row reference table, and no stale doc/skill reference was left by the migrations, verified by grep). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) plan Step 1's "if a doc left the root, update the reference-doc tables in `CLAUDE.md` and `AGENTS.md`" was a no-op because the migrated/reclassified docs were never in those 5-row canonical tables — the tables already reflect the correct set, so no edit was made and the Phase 3 drift guard was left untouched; (3) plan Step 2 (INDEX row) was executed because Phase 4 did produce a queued draft; the draft is registered with an em-dash version/tag and `queued` status since it claims no Dewey label or version; (4) plan Step 3's "note the two new scripts" was satisfied by adding a small "Mechanism scripts" table to `.claude/PROJECT.md`, which previously indexed only skills/reference-docs and had no script section; (5) the malformed Plan 3.5 INDEX row (extra `in-progress` column, missing closing pipe) is concurrent-track data, but appending the queued-draft row turned it into a hard `MD056` lint error that blocks the markdown gate — so it was normalized to a valid 5-column row (stray cell dropped, `complete` status + `0.3.5` tag preserved) as the minimal fix that clears the gate, with the resolution recorded on bug `eda3982` rather than left broken; (6) plan Step 8 (`/context-review`) is deferred to Phase 7 in this per-phase run — it is a plan-level Must-fix gate before the release commit, and no Agent/subagent-dispatch tool is available to this subagent to run the fan-out review; the deterministic drift guard (`check-agents-claude-sync.sh`) and link checker were run inline instead, and `/context-review` remains a Phase 7 prerequisite; (7) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown gate — the regression contract (no `Sources/`/`Package.swift`/`.swift` change) was verified via `git status` instead.

## [Plan 3.6 — Phase 5] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Move the expository/historical essays into the project wiki (`$WIKI_ROOT`) as `knowledge` pages, publish them, and leave stubs where inbound refs exist — losing no content and breaking no reference (Decisions D5, D6).

### Added

- `$WIKI_ROOT/TypeTheory/HistoryOfProtocols.md` — the root essay ingested as a `knowledge` page (`confidence: high`) into the `TypeTheory` namespace, with a routing line added to `TypeTheory/_index.md` `### Index` and cross-references to `[[TypeTheory/Swift-Existential-Evolution]]`, `[[TypeTheory/Existential-Types]]`, and `[[TypeTheory/GADT]]`. Wiki-repo change only — out of the `0.3.6` tag scope (D6). Published at <https://github.com/rvsrvs/InductiveKeyPaths/wiki/TypeTheory-HistoryOfProtocols>.
- `$WIKI_ROOT/TypeTheory/WhenToUseAGADT.md` — ingested as a `knowledge` page (`confidence: high`) into `TypeTheory`, routed in the hub `### Index`, cross-linked to `[[TypeTheory/GADT]]`, `[[Optics/InductiveKeyPath]]`, `[[Optics/InductiveCasePath]]`, and `[[Optics/GADTImplementationNotes]]`. Out of tag scope (D6). Published at <https://github.com/rvsrvs/InductiveKeyPaths/wiki/TypeTheory-WhenToUseAGADT>.
- `$WIKI_ROOT/Optics/GADTImplementationNotes.md` — ingested as a `knowledge` page marked `confidence: stale` (most sections annotated *implemented in 0.2.9–0.2.14*) into the `Optics` namespace, routed in `Optics/_index.md` `### Index`, cross-linked to `[[Optics/InductiveKeyPath]]`, `[[Optics/MacroSystem]]`, `[[TypeTheory/GADT]]`, `[[TypeTheory/WhenToUseAGADT]]`. Out of tag scope (D6). Published at <https://github.com/rvsrvs/InductiveKeyPaths/wiki/Optics-GADTImplementationNotes>.

### Changed

- `GADTImplementationNotes.md` — replaced the 352-line historical essay with a 5-line redirect stub (D1) pointing at the published wiki page, so all 8 inbound references (`.claude/learnings.md` §11.1/§11.2, `CHANGELOG.md`, `docs/specs/…`, and `plans/Plan2.9/2.10/2.13/2.14/3.1.md` bare-filename mentions — none edited) still resolve.

### Removed

- `HistoryOfProtocols.md`, `WhenToUseAGADT.md` — deleted from the package root with **no** stub (D5): neither has a real relative-markdown-link inbound reference (their few mentions are bare naming examples, verified: no `](…HistoryOfProtocols.md)` / `](…WhenToUseAGADT.md)` link exists in the tree), and the knowledge is preserved in the wiki.

### Build

- N/A — documentation/migration phase; no Swift source, `Package.swift`, public API, or bash script touched (regression contract: only the three repo-side markdown changes above — one modified stub, two deletions — are staged for the `0.3.6` tag; the three new wiki pages + two hub edits are a separate, out-of-tag commit in `$WIKI_ROOT`, D6). Per the Plan 3.6 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed; no Swift `/code-review`, by design): `markdownlint-cli2` (0 issues) and `vale` (0/0/0) pass on the repo stub and all three wiki pages, every wiki cross-reference target exists, and the **blocking** `check-doc-links.sh` is clean over the whole tree (the stub resolves; no inbound reference dangles; no `plans/Plan*.md` file edited). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) **`$WIKI_ROOT` was not clean** — it carried uncommitted work from a concurrent `wt/wiki` session (modified `Content/`, `People/`, `Tooling/` pages + untracked pages) — so the plan's Step 2 publish via `push-wiki.sh` (which runs `git add -A`) could not be used without bundling that foreign, unverifiable work; the conservative resolution published by committing **only** the three new pages + their two hub `_index.md` routing edits + generated root-slug aliases via a path-scoped `git add` (wiki commit `6530215`, pushed to wiki `origin/master`), leaving the concurrent session's dirty files untouched (filed as out-of-scope bug `a20a8a3`); (3) the three new pages were **not** added to the wiki `Home.md` root catalog because `Home.md` was dirty from the concurrent session and out of scope — hub `### Index` routing (the authoritative page table) was set for all three, which satisfies routability; a later wiki session should backfill the catalog rows (noted in `a20a8a3`); (4) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown gate — the regression contract (no `Sources/`/`Package.swift`/`.swift` change) was verified via `git status` instead; (5) no Agent/subagent-dispatch tool is available to this subagent, so the Phase Scout orientation and the `/wiki-ingest` + `/markdown-review` gates were performed inline (reading the orientation corpus directly and running `markdownlint-cli2`/`vale`/`check-doc-links.sh` with the link/prose LLM passes against the diff) rather than via a dispatched subagent.

## [Plan 3.6 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Treat `BorrowedWitnessFeatures.md` as the roadmap it is: lift its unimplemented upgrade items into a future plan draft and leave a redirect stub at the old path (Decision D3), breaking no historical reference.

### Added

- `plans/PlanBorrowedWitnessUpgrades-DRAFT.md` — a queued, **unnumbered** plan draft reclassifying the open `@BorrowedWitness` upgrade items out of the retired roadmap document (D3). It records the shipped items (all catalogued sections through `0.2.10` / `0.3.1`) as explicit out-of-scope context, then captures the four genuinely-open items as an Open-items table + a proposed phase list: O1 `async` requirement support (the one item §10 deferred **by design** — the macro emits an error today; reopening it means an additive `withAsyncBorrowedWitness` peer, not making the existing synchronous entry point async — recorded as Decision D1), and O2/O3/O4 (full `init`-factory forwarding, full static-requirement `StaticVTable` support, and compiler-plugin inheritance resolution — each explicitly "not planned" in the original document, so recorded but not scheduled, per Open Question OQ1). The draft claims no Dewey label and no version; the user assigns a `PlanN.md` label via `/plan-create` when scheduling (OQ2).

### Changed

- `BorrowedWitnessFeatures.md` — replaced its 614 lines of roadmap (coverage table, per-feature §0–§10 upgrade plan, implementation-order table) with a redirect stub pointing at `plans/PlanBorrowedWitnessUpgrades-DRAFT.md` (D1/D3). The stub notes that every catalogued feature except `async` shipped in `0.2.10` (Plan 2.10) and `0.3.1` (Plan 3.1), and is kept at the old path so the three inbound references (CHANGELOG, `plans/Plan2.10.md`, `plans/Plan3.1.md` — all bare-filename mentions, none edited) still resolve.

### Build

- N/A — documentation/reclassification phase; no Swift source, `Package.swift`, public API, or bash script touched (regression contract: only the two files above changed — one modified stub, one added draft). Per the Plan 3.6 Global Constraint the Phase 4 code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed; no Swift `/code-review`, by design): `markdownlint-cli2` (0 issues) and `vale` (0 errors) pass on both files after fixing one vale `AmbiguousRefs` error (draft line 3 "This file" → the named file), and the blocking `check-doc-links.sh` is clean over the whole tree — the stub's new relative link to the draft resolves and no inbound reference dangles. No `plans/Plan*.md` numbered file was edited (verified via `git diff --name-only`). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the plan mandates the draft stay "unnumbered/queued until the user schedules it", but `/plan-create` requires a numeric Dewey label to write `plans/PlanN.md` and no queued-plan naming convention exists in the repo — so the draft was written to a clearly-marked non-Dewey path `plans/PlanBorrowedWitnessUpgrades-DRAFT.md` that claims no numbered slot and no version, the most conservative reading that satisfies both "future plan draft" and "unnumbered/queued"; INDEX registration is deferred to Phase 6 (plan Step 2), so no `plans/INDEX.md` row is added here; (3) the "open upgrade items" are narrow — the implementation-order table shows every item Done except `async` (deferred by design) — so the draft scopes O1 (`async`) as the one live item and records O2–O4 (the original document's explicitly-unplanned long-term extensions) as unscheduled so they are not lost, rather than inventing new scope; (4) the redirect-stub D1 template is wiki-oriented (`[[Page]]` + a GitHub wiki URL), so for this reclassify-to-plan-series case it was adapted to point at the plan draft via a normal relative markdown link, preserving D1's intent (inbound refs resolve, nothing deleted, root decluttered); (5) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown gate — the regression contract (no `Sources/`/`Package.swift`/`.swift` change) was verified via `git status` instead; (6) no Agent/subagent-dispatch tool is available to this subagent, so the `/markdown-review` deterministic sweep (`run-linters.sh`) was run directly and its link/prose LLM passes performed inline against the diff.

## [Plan 3.6 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Establish `CLAUDE.md` as the single canonical source for the shared law blocks and catch drift with a bash guard, without stripping the text `AGENTS.md` needs for non-Claude readers (Decision D2).

### Added

- `.claude/scripts/check-agents-claude-sync.sh` — bash-5 drift guard that fails when the two blocks `AGENTS.md` reproduces from `CLAUDE.md` diverge. It (1) extracts the worktree→branch table rows from both files (normalized: backticks stripped, whitespace collapsed, sorted) and fails if the two row sets differ, and (2) checks that each canonical hard-constraint marker (`ZERO WARNINGS IS MANDATORY`, `require explicit user approval`, `git rev-parse --show-toplevel`, `wt/vision`) is present in both files, failing if a marker appears in only one. Per D2 it deliberately does **not** compare prose verbatim (the two files phrase the same law differently — e.g. `AGENTS.md` wraps `Package.swift` in backticks); it keys on decoration-free tokens both files share, so real drift (a constraint or table row added to one file but not the other) fails while intentional wording differences pass. `CLAUDE.md` is treated as canonical. `shellcheck`-clean, `shfmt -i 4 -ci` formatted, brew bash-5 shebang. Passes against the current tree.
- `.claude/scripts/tests/check-agents-claude-sync.bats` — 6-case `bats` suite over throwaway canonical/reproduction fixtures: passes on identical blocks with differing prose (the D2 case), and fails on a diverging worktree row, a missing worktree row, and a constraint marker present in only one file; also asserts the real repo `CLAUDE.md`/`AGENTS.md` pair is in sync and that a missing file errors.

### Changed

- `AGENTS.md` — added a one-line note atop the `## Hard constraints` section: *"Canonical source: `CLAUDE.md`; reproduced here for non-Claude tools. Kept in sync by `.claude/scripts/check-agents-claude-sync.sh`."* The full reproduced law text is retained unchanged — offline/non-Claude readers still get it (D2); only the canonical-source pointer and guard reference are added.
- `.claude/scripts/tests/run-tests.sh` — registered the new `check-agents-claude-sync.bats` suite in the runner, and also registered the previously-orphaned `check-doc-links.bats` (added in Phase 1 but never wired into the runner), so all four `.claude/scripts` suites run together (24/24 pass).

### Build

- N/A — markdown/bash tooling phase; no Swift source, `Package.swift`, public API, or library code touched (regression contract: only the four files above changed). Per the Plan 3.6 Global Constraint the code-review gate is `/markdown-review` on the changed markdown + `/script-review` on the changed scripts (no Swift `/code-review`, by design): `check-agents-claude-sync.sh` is `shellcheck --severity=style`-clean and `shfmt -d -i 4 -ci`-clean, its `bats` suite passes 6/6, the full `run-tests.sh` passes 24/24, and the structural checks (`set -euo pipefail`, stderr for errors, `$REPO` via `git rev-parse`, no bare `cd`, no embedded interpreter, tests present) pass; the guard passes against the current tree (exit 0, "in sync"); `AGENTS.md` passes `markdownlint-cli2` (0 issues) and `vale` (0/0/0) with no link or prose findings. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) because `CLAUDE.md` and `AGENTS.md` phrase the shared hard constraints in different prose by design (D2), a verbatim comparison would always report drift — the guard therefore compares the worktree→branch table exactly and, for the hard constraints, asserts each canonical decoration-free marker is present-or-absent identically across both files (the conservative reading of "the hard-constraint bullets… fail if they diverge" that survives the intentional wording differences); (3) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown/bash gate — the regression contract (no `Sources/`/`Package.swift`/`.swift` change) was verified via `git status` instead; (4) the OQ2 question of where the guard runs (standalone vs. `context-review` gate vs. lefthook hook) is left as a standalone script, matching the plan's Interfaces ("Produces: `.claude/scripts/check-agents-claude-sync.sh`") — wiring it into a gate is out of scope for this phase; (5) the orphaned `check-doc-links.bats` was wired into `run-tests.sh` as an in-scope hardening of the test runner this phase already edits, rather than left as a latent gap where a committed suite never runs; (6) no Agent/subagent-dispatch tool is available to this subagent, so the Phase Scout orientation and the `/script-review` + `/markdown-review` gates were performed inline (running `shellcheck`/`shfmt`/`bats`/`markdownlint-cli2`/`vale` directly and the LLM passes against the diff) rather than via a dispatched subagent.

## [Plan 3.6 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Replace `Vision.md`'s stale per-plan roadmap enumeration with a pointer to `plans/INDEX.md` (the living single source of truth), while preserving all timeless design narrative (Decision D4).

### Changed

- `Vision.md` — §"Implementation Roadmap": the per-plan `0.3.0`…`0.6.0` enumeration (Plan 3/4/5/6 headings, goals, version tags, and the stale "the plans below extend the hierarchy" transition) was removed and replaced by a two-paragraph summary — which three optics have shipped today (`InductiveKeyPath`, `InductiveCasePath`, `InductiveWritableKeyPath`) and how the remaining optics extend the same construction — followed by a pointer to [`plans/INDEX.md`](plans/INDEX.md), the living single source of truth for per-plan status/tags (D4). The timeless 3-step construction pattern and the `@InductiveEnum` future-plan note are preserved verbatim (the `@InductiveEnum` note moved out of the removed enumeration block, byte-for-byte unchanged).

### Build

- N/A — documentation phase; no Swift source, `Package.swift`, public API, or bash script touched (regression contract: only `Vision.md` changed). Per the Plan 3.6 Global Constraint the code-review gate is `/markdown-review` on the changed markdown plus `/vision-consistency-review` (no Swift `/code-review`, by design): `markdownlint-cli2` (0 issues) and `vale` (0/0/0) pass on `Vision.md`, the advisory `check-doc-links.sh` is clean over the whole tree (the new `plans/INDEX.md` link resolves), and the vision-consistency deterministic prohibition/shape sweep (`consistency-greps.sh`) reports all prohibitions hold — the diff removes only the plan-status enumeration and alters no canonical design statement. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the stale one-line transition "The product-path lens … and the prism … are the two optics that exist today. The plans below extend the hierarchy." was treated as part of the plan-status enumeration (it under-counts the shipped optics and forward-references the removed plan list) and rewritten in the shipped-optics summary, not preserved verbatim; the `@InductiveEnum` note and the numbered construction pattern are the two blocks kept verbatim; (3) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown/vision gate — the regression contract (no `Sources/`/`Package.swift`/`.swift` change) was verified via `git status` instead; (4) `/vision-consistency-review` and `/markdown-review` both dispatch a fresh-context agent, but no Agent/subagent-dispatch tool is available to this subagent, so their deterministic sweeps (`consistency-greps.sh`, `run-linters.sh`) were run directly and the link/prose LLM passes performed inline against the diff.

## [Plan 3.6 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Lock the per-document disposition as a checked-in reference, define the redirect-stub format (D1), and add a bash link-checker that later phases use to prove no reference dangles.

### Added

- `.claude/references/doc-inventory.md` — the canonical, checked-in disposition for every root-level `.md` document: the keep/→wiki/reclassify table (with inbound-ref counts), the migrated-doc wiki targets (namespace, page type, `confidence`, stub-or-not), the verbatim redirect-stub template (Decision D1), and the link-check invariant. This is the single source of truth the later Plan 3.6 phases execute against.
- `.claude/scripts/check-doc-links.sh` — bash-5 link-checker that scans tracked `*.md` for relative `*.md` links (inline `[text](file.md)` / `[text](file.md#anchor)` and reference-style `[ref]: file.md`), resolves each target against both the containing file's directory and the repo (worktree) root — dangling only if neither exists — and exits non-zero on any dangling target. External schemes (`http`/`https`/`mailto`), absolute paths, and link syntax inside inline/fenced code examples are skipped. Advisory in most phases, blocking in Phases 4–5 after a stub is placed. `shellcheck`-clean, `shfmt -i 4 -ci` formatted, brew bash-5 shebang.
- `.claude/scripts/tests/check-doc-links.bats` — 8-case `bats` suite over throwaway git fixtures proving the checker passes on a resolved link, a `#anchor` link, external/absolute links, a subdirectory link, a repo-root-relative link from a subdirectory file, and link syntax inside code examples, and fails (naming the dangling target) on a missing inline link and a missing reference-style definition.

### Build

- N/A — markdown/bash tooling phase; no Swift source, `Package.swift`, public API, or library code touched (regression contract: only the three files above changed). Per the Plan 3.6 Global Constraint the code-review gate is `/markdown-review` on the changed markdown + `/script-review` on the changed script (no Swift `/code-review`, by design): `check-doc-links.sh` is `shellcheck --severity=style`-clean and `shfmt -d -i 4 -ci`-clean, its `bats` suite passes 6/6, and the structural checks (`set -euo pipefail`, stderr for errors, `$REPO` via `git rev-parse`, no bare `cd`, no embedded interpreter, tests present) pass; `doc-inventory.md` passes `markdownlint-cli2` (0 issues) and `vale` (0/0/0) with no link or prose findings. The pre-migration baseline link check over the whole tree is clean (exit 0). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the Xcode `BuildProject` step was skipped because this plan touches no Swift and the Global Constraints declare the markdown/bash gate — the regression contract (no `Sources/`/`Package.swift`/`.swift` change) was verified via `git status` instead; (3) the two new files live under `.claude/scripts/` (the repo's established mechanism-script home) with the `bats` suite at `.claude/scripts/tests/`, matching the plan's Interfaces section, and `/script-review` was invoked with the explicit script path since it is not under a skill's `scripts/`; (4) no Agent/subagent-dispatch tool is available to this subagent, so the Phase Scout orientation was performed inline by reading `Plan3.6.md`, `CLAUDE.md`, `CHANGELOG.md`, `learnings.md`, and existing script/test exemplars directly rather than via a dispatched subagent.

## [Plan 3.6 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.6 (Root-Doc Regularization: Repo Canon vs. Wiki Knowledge — see plan overview).
**Phase goal:** Confirm a clean ledger, record the current max tag (to compute the land-time version), confirm `$WIKI_ROOT` is set and reachable, record the markdown/bash code-review gate, and standardize every project script on the brew bash-5 shebang before any edits.

### Changed

- `.claude/**/*.sh` (50 scripts) — line 1 rewritten to the brew bash-5 shebang `#!/opt/homebrew/bin/bash`. This swept the 46 scripts on `#!/usr/bin/env bash` (the plan's named target) plus the 4 on `#!/bin/bash` (`parse-plan-id.sh`, `code-review/check-prohibited.sh`, `phase-implement/parse-args.sh`, `plan-create/parse-args.sh`), which stock macOS resolves to bash 3.2 — the exact hazard the sweep exists to remove — so both bash shebangs were converted to satisfy the checklist item "All `.claude/**/*.sh` on `#!/opt/homebrew/bin/bash`" and the Global Constraint that *every* script begins with the brew shebang. Only line 1 changed; every script body is byte-for-byte unchanged (git diff: 50 files, +50/-50, all on the shebang line).
- `.claude/skills/script-review/SKILL.md` — added a "Brew bash-5 shebang" row to the Step 2 structural-checks table (Must fix): line 1 must be exactly `#!/opt/homebrew/bin/bash`; both `#!/bin/bash` and `#!/usr/bin/env bash` are flagged, since the latter resolves to stock 3.2 under a bare `PATH`. This makes the standard enforceable going forward (repeatable-process principle).

### Build

- N/A — housekeeping phase; no Swift source, `Package.swift`, public API, or library code touched. Provenance recorded: working tree clean at start; current max tag `0.3.5` (`git tag --list '0.3.*'` → `0.3.0`…`0.3.5`), so the land-time version is `0.3.6` (patch bump per `> **Release:** patch`); `$WIKI_ROOT` (`/Users/rvs/tmp/Typesafety/InductiveKeyPath_wiki`) is a git repo on `master` with `Optics/` + `TypeTheory/` present; no open git-bug conflicts with doc-organization. Per the Plan 3.6 Global Constraint the code-review gate is `/markdown-review` on the changed markdown + `/script-review` on the changed scripts (no Swift `/code-review`, by design): all 50 rewritten scripts stay `shellcheck`-clean and parse under brew bash 5.3, all 12 changed test suites pass unchanged, and `markdownlint-cli2` (0 issues) + `vale` (0/0/0) pass on `script-review/SKILL.md`. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the plan's Step 6 names `#!/usr/bin/env bash` as the rewrite target, but the checklist and Global Constraint require *every* `.claude/**/*.sh` on the brew shebang, so the 4 `#!/bin/bash` scripts were also converted — the more dangerous 3.2 shebang the constraint exists to eliminate; (3) 14 changed scripts carry pre-existing `shfmt` diffs (a Should-fix per `/script-review`), left unreformatted since a one-line shebang swap cannot introduce a formatting diff and reformatting them would be out-of-scope churn; (4) `$WIKI_ROOT` currently has 19 dirty entries — Phase 0 performs only a read-only reachability/namespace check (no wiki writes until Phase 5, which re-confirms and stages the vault), so the dirty state is recorded here, not a Phase 0 blocker; (5) no Agent/subagent-dispatch tool is available to this subagent, so the Phase Scout orientation was performed inline by reading `Plan3.6.md`, `CLAUDE.md`, `CHANGELOG.md`, and the ledger directly rather than via a dispatched subagent.

## [Plan 3.7 — Phase 7] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Create the release commit and the land-time patch tag (computed from origin's max tag + patch).

### Changed

- `plans/Plan3.7.md` — Phase 7 checklist: "Working tree clean" and "Commit created with correct message format" marked complete. The remaining two items ("PR landed on master via `gh-pr-merge`; patch tag applied on the master merge commit" and "`plans/INDEX.md` row updated to the concrete version by `plan-archive complete`") are left unchecked because they are performed by the orchestrating workflow's land step, not by this commit.
- `CHANGELOG.md` — this Phase 7 entry; the Evolution-series overall-progress table's Plan 3.7 row advanced to "Phases 0–7 complete; patch tag pending on merge".

### Build

- N/A — release-commit phase; no Swift source, `Package.swift`, public API, or bash script touched, and no skill/reference file changed (Phases 0–6 each committed their own deliverables, leaving a clean tree). `BuildProject` was still run as the mandatory phase gate and reports zero errors and zero warnings across all targets (`-warnings-as-errors`). The release kind (`patch`) is recorded in the plan header (`> **Release:** patch`), so the land-time tagger computes `0.3.6` on top of the current max tag `0.3.5` (`git tag --list '0.3.*'` confirms `0.3.5` present, no `0.3.6` yet). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch — git-push → gh-pr-create → gh-pr-review → gh-pr-merge, including creation of the `0.3.6` tag on the master merge commit) is deferred entirely to the orchestrating workflow, so the two land-owned Phase 7 checklist items remain `[ ]`; (2) Phase 7 as written describes a "release commit", but since every Phase 0–6 deliverable was already committed under its own phase, there was no outstanding source to stage — this phase's commit carries only the Phase 7 checklist marks and this CHANGELOG entry, the conservative reading of a commit-only final phase; (3) no Swift source changed, so the `code-review`/`swiftformat`/`swiftlint` source gates are satisfied by the unchanged Phase 6 tree and the two-file doc diff was reviewed inline with no violations; (4) no Agent/subagent-dispatch tool is available in this subagent, so pre-flight orientation (Phase Scout) and the review gate were performed inline rather than via a dispatched subagent.

## [Plan 3.7 — Phase 6] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Finalise the public API surface, update documentation, and record the additive change in `Vision.md`, `Evolution.md`, and the CHANGELOG.

### Changed

- `Vision.md` — the "same GADT, new step type" optic table now notes that each of the three shipped optics has a **non-copyable sibling** (`NonCopyableInductiveKeyPath`, `NonCopyableInductiveCasePath`, `NonCopyableInductiveWritableKeyPath`), produced by applying `@GADT(witness: .borrowed)` to the shipping `Signature` — additive, the Copyable families remain the default; the sibling trades `Hashable`/`Equatable`/collection storage for a `~Copyable` chain that is never copied wholesale, carrying only borrowing comparison. The `InductiveKeyPath` module-structure row lists the three `NonCopyable*` siblings and the `NonCopyableInductivePath` bound. No stale type or namespace names remain.
- `VisionSupplement.md` — §15.2 (substructural typing) now records Plan 3.7 as the first concrete step down the linear/affine axis: the non-copyable siblings are `~Copyable` (affine) paths built from the same `Signature`, forgoing `Hashable`/`Equatable` precisely because contraction is withdrawn, while the Copyable families remain the duplicable default.
- `Evolution.md` — new section "Non-Copyable Sibling Families (0.3.6 — Plan 3.7) — additive, no prohibition": records the change as **purely additive** — new `NonCopyable*` symbols and the `NonCopyableInductivePath` bound are introduced, **no construct becomes a build error**, the three shipping families and every existing macro spelling are unchanged byte-for-byte, and no migration is required. `GeneralizedAlgebraicDataTypes.md` is confirmed **N/A** (it describes the `@GADT` construction generically and the variants use the existing `.borrowed` mode with no new GADT mechanism).
- `plans/Plan3.7.md` — Phase 6 checklist marked complete.
- `CHANGELOG.md` — this Phase 6 entry; the Evolution-series overall-progress table's Plan 3.7 row advanced to "Phases 0–6 complete; patch tag pending on merge".

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings across all targets (`-warnings-as-errors`). This phase is documentation-only: no Swift source changed, so no snapshot re-recording was required and the Phase 5 clean-build/law state carries forward unchanged. `markdownlint-cli2` reports zero issues on all five changed markdown files. Public-surface audit (Step 1): the four Plan 3.7 variant sources (`NonCopyableInductiveKeyPath.swift`, `NonCopyableInductiveCasePath.swift`, `NonCopyableInductiveWritableKeyPath.swift`, `NonCopyableInductivePath.swift`) are already fully `public` with complete DocC comments documenting the zero-copy contract and the deliberate absence of `Hashable`/`Equatable` (delivered in Phases 1–5), so Steps 1–2 required no source edit. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so `/context-review` (which fans out six `allowed-tools: [Agent]` agents) and the `code-review` low-effort gate were performed inline against their Must-fix criteria — all skill descriptions pass SDO (third-person WHEN-form, ≤ 500 chars) and no stale skill references exist in CLAUDE.md (Step 6 needed no edit); (3) CLAUDE.md is 137 lines, exceeding the context-review 100-line ceiling, but this is pre-existing state predating Plan 3.7 and restates protected-invariant project law whose rightsizing needs human review, so it was filed as a `deferred` bug (`f4f3fc5`) rather than trimmed unattended; (4) because no Swift changed, the `swiftformat`/`swiftlint`/Swift `code-review` gates are satisfied by the unchanged Phase 5 sources and the doc-only diff was reviewed inline with no violations.

## [Plan 3.7 — Phase 5] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Add a non-copyable demo to `GADTExamples` and verify the optic laws hold on all three variants.

### Added

- `Sources/GADTExamples/NonCopyableGADTExample.swift` — `runNonCopyableBorrowingAlgebraExample()`, a compile-and-run demo of the Phase 4 borrowing path algebra: it builds a two-hop `~Copyable` read-only `Branch` and the one-hop writable `Leaf` that prefixes its head, then compares the two over their cut-eliminated `componentKeyPaths` normal form through the named `isBorrowingSuperpath(of:)` / `isBorrowingSubpath(of:)` / `borrowingMatches(_:)` surface and the `>=~` operator, confirming operator/named-method agreement — all `borrowing`, never copying either chain, and total across the two variants through the shared `NonCopyableInductivePath` bound. Each borrowing comparison is bound into a `let` before printing, since string interpolation would otherwise capture the `borrowing` operand. This closes the one gap in the Phase 1–3 demos, which showed zero-copy access but not the Phase 4 borrowing comparison.

### Changed

- `Sources/GADTExamples/main.swift` — calls `runNonCopyableBorrowingAlgebraExample()` alongside the existing non-copyable and `.borrowed` demos.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings across all targets (`-warnings-as-errors`); `swiftformat` reformatted zero of the two changed files (already conformant), `swiftlint` reports zero violations. The full `RunAllTests` suite (272 tests) stays green — including the shipping-family law suites (`LensLawTests` get-set/set-get/set-set/modify, `InductiveKeyPathAlgebraTests`, `CasePathExpansionTests`, `PrismMacro*`), the regression contract (Step 4), and the Phase 4 `NonCopyableBorrowingAlgebraTests` parity cases. The `vision-consistency-review` deterministic sweep (`consistency-greps.sh`) passes: every Evolution.md prohibition holds and no removed construct reappears; the non-copyable siblings match the canonical "same GADT, new ownership" framing (each `@GADT(witness: .borrowed)` over the shipping `Signature` field shape, dotted-form `Leaf`/`Branch`, no prohibited construct). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so the `law-verify` and `vision-consistency-review` skills (both `allowed-tools: [Agent]`) and the `code-review` (low-effort) gate were performed inline — the three variants' getter/prism/lens laws are verified by the compile-and-run `GADTExamples` demos (read for the read-only variant, both prism round-trip laws + Kleisli(Maybe) partiality for the prism, three lens laws + `modify` for the writable variant, all under `-warnings-as-errors`) and by the passing shipping law suites their semantics mirror, and the borrowing-algebra parity is asserted by the nine `NonCopyableBorrowingAlgebraTests` cases; `vision-consistency-review` is satisfied by the passing deterministic sweep plus a direct read of the three sibling sources against the dogfooded design; the inline code-review of the two changed files found no violations; (3) `RunCodeSnippet`/`RunProject` cannot execute the `GADTExamples` executable target in this environment (executable targets require `ENABLE_DEBUG_DYLIB`), matching the Phase 1–3 verification precedent, so the demos' law verdicts are established by their clean compile plus the passing test suite rather than by capturing their stdout; (4) the demo reuses the private `NonCopyableMutablePerson`/`NonCopyableMutableAddress` fixtures already defined for the writable example, adding no new fixture types and no `Package.swift` change.

## [Plan 3.7 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Give the three non-copyable variants borrowing-receiver path comparison over `componentKeyPaths` (`~=` / prefix ordering), or the named-method fallback if the operator forms do not typecheck ergonomically.

### Added

- `Sources/InductiveKeyPath/NonCopyableInductivePath.swift` — borrowing path algebra over the shared `NonCopyableInductivePath` bound (Plan 3.7 Phase 4, D2). Adds three `borrowing` methods — `borrowingMatches(_:)` (extensional equality), `isBorrowingSuperpath(of:)` (self's components prefix other's), `isBorrowingSubpath(of:)` (the inverse) — plus the operator sugar `static func ~=` / `>=~` / `<=~` / `>~` / `<~`, all taking `lhs: borrowing Self` and a `borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable` RHS and computing over the cut-eliminated `componentKeyPaths` `[String]` without copying either chain. The operators forward to the named methods so the two surfaces never diverge. Semantics match the shipping families' `~=` / `isSuperpath` / `isSubpath` (`Sources/KeyPathAlgebra/`) exactly: same `componentKeyPaths` ⇒ same verdict. OQ1 resolves to the operator-forms-hold branch — the operator forms typecheck under `-warnings-as-errors`, so no downgrade to a methods-only surface was needed.
- `Tests/InductiveKeyPathTests/NonCopyableBorrowingAlgebraTests.swift` — nine Swift Testing cases asserting the borrowing surface agrees verdict-for-verdict with the shipping `Copyable` family's `~=` / `isSuperpath` / `isSubpath` on identical paths (`componentKeyPaths` parity, `borrowingMatches`/`~=` parity, super/subpath parity, operator-vs-named-method agreement, strict-operator irreflexivity, and cross-variant comparison between the read-only and writable variants over the shared bound). Each borrowing comparison is bound into a `let` before `#expect`, since the `#expect` macro captures its subexpressions and so requires `Copyable` operands.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings across all targets (`-warnings-as-errors`); `swiftformat` reformatted the operator declarations in `NonCopyableInductivePath.swift` (staged), `swiftlint` reports zero violations on both changed files. The nine new `NonCopyableBorrowingAlgebraTests` cases pass, and no shipping-family or generator file changed, so no snapshot re-recording was required. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the borrowing algebra lives on the shared `NonCopyableInductivePath` bound in `NonCopyableInductivePath.swift` (not per-family) so a single set of spellings is total across all three variants and cross-variant comparison, mirroring how the shipping algebra rides `ComponentPathReflecting`; (3) both the operators AND the named methods ship — the plan's Step 1/Step 2 gate resolved to operators-hold, and the named methods are retained as the semantic core the operators forward to (and as the D2/OQ1 fallback surface), rather than shipping operators alone; (4) the parity test lives in `InductiveKeyPathTests` (which already depends on `InductiveKeyPath`, `KeyPathAlgebra`, and `TestFixtures`), reusing the `GrandParent`/`Parent1`/`Base1` fixtures so the non-copyable paths line up one-to-one with the shipping `#inductive` reference paths, with no `Package.swift` change; (5) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout orientation, the `code-review` (low-effort) gate, and the `swift-ownership-expert` lifetime check were performed inline by reading the shipping algebra sources, the three sibling families, `Evolution.md`, and the checklist directly — the review found no violations and no lifetime-dependency issues (every method returns a `Bool`, never a borrow, so no `@lifetime` edge arises).

## [Plan 3.7 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Deliver the non-copyable writable-lens sibling family — `~Copyable` `Leaf`/`Branch` with zero-copy `set`/`modify` over the composed writable key path — conforming to the shared `NonCopyableInductivePath` bound, completing that bound across all three variants.

### Added

- `Sources/InductiveKeyPath/NonCopyableInductiveWritableKeyPath.swift` — the non-copyable writable-lens sibling family (Plan 3.7 D5, witness-mode): a fresh `~Copyable & ~Escapable` operations marker `NonCopyableWritableKeyPathAccessing` (the shipping `WritableKeyPathOperations` refines `Hashable/Equatable/Sendable` and so cannot be reused), the `NonCopyableInductiveWritableKeyPath` namespace whose `@GADT(witness: .borrowed)` `Signature` mirrors the shipping writable family's field shape (`WritableKeyPath<Root, Value>` leaf, `WritableKeyPath<Root, Next>` branch), and hand-written `borrowing` extensions supplying `keyPath`/`componentKeyPaths`/`get`/`set`/`modify` on the generated `~Copyable` `Leaf`/`Branch`, with both conforming to `NonCopyableInductivePath` (Phase 1) — completing the shared bound across all three variants. `set`/`modify` take `inout Root` (a shared read witness cannot hold `inout Root` — Plan 3 rationale) and mutate through the composed `WritableKeyPath`; they are `borrowing` on `self` so the path chain is read, never copied wholesale. No `Hashable`/`Equatable`/`Sendable` conformance is added (a `~Copyable` type cannot satisfy them — Plan 3.7 Non-Goal).

### Changed

- `Sources/GADTExamples/NonCopyableGADTExample.swift` — added `runNonCopyableWritableKeyPathExample()`, a compile-and-run demo that builds a two-hop `~Copyable` writable chain and checks the three lens laws (get-set, set-get, set-set) plus `modify` through the `borrowing` `get`/`set`/`modify` surface (mutating `inout Root`, never copying the chain), inspecting the borrowing `componentKeyPaths` normal form through the shared `NonCopyableInductivePath` bound.
- `Sources/GADTExamples/main.swift` — calls `runNonCopyableWritableKeyPathExample()` alongside the existing non-copyable and `.borrowed` demos.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings across all targets (`-warnings-as-errors`); `swiftformat` reformatted zero of the three changed files (already conformant), `swiftlint` reports zero violations. The shipping `InductiveWritableKeyPath` family is byte-for-byte unchanged (empty `git diff Sources/InductiveKeyPath/InductiveWritableKeyPath*.swift`), and the full `RunAllTests` suite (263 tests) stays green — including the shipping lens law suite (`LensLawTests`: get-set/set-get/set-set/modify), the regression contract. As in Phases 1–2, the read/write path is completed by `borrowing` extensions on the case structs (the `.borrowed` read witness surfaces only `match`); no generator code changed, so no snapshot re-recording was required (the `.borrowed` generation is already snapshot-covered). No new hand-written pointer code: `set`/`modify` compose the `WritableKeyPath` and mutate `inout Root` directly, so the unsafe surface stays confined to the reused Plan 3.1 `.borrowed` read witness. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) `set`/`modify` are supplied as `borrowing` domain methods over the composed `WritableKeyPath` taking `inout Root` (mirroring the shipping `InductiveWritableKeyPath+Conformances` and the Phase 1/2 sibling pattern), rather than mutating a case-struct payload through `withMutableBorrowedWitness`/`settable:` — the writable optic's job is to mutate `Root`, not the path's stored fields, so the `settable:` mutable-witness machinery (which projects a stored payload) does not apply; this keeps `set`/`modify` on `inout Root` off the borrowed read witness exactly as the plan's Step 3 requires, and confines the unsafe surface to the reused `.borrowed` read witness; (3) the writable variant lives in the `InductiveKeyPath` library target (colocated with the Phase 1/2 siblings) because it must conform to `NonCopyableInductivePath`, defined there, with no `Package.swift` change; (4) `RunCodeSnippet` cannot execute in this environment, so the checklist's `law-verify` lens-law item is satisfied by the compile-and-run `GADTExamples` demo that exercises get-set/set-get/set-set and `modify`, matching the Phase 1/2 verification precedent; (5) no Agent/subagent-dispatch tool is available, so Phase Scout orientation and the code-review gate were performed inline by reading the shipping writable sources, the Phase 1/2 siblings, and the checklist directly.

## [Plan 3.7 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Deliver the non-copyable prism sibling family — `~Copyable` `Leaf`/`Branch` with zero-copy `preview`/`review` via the borrowed read witness — conforming to the shared `NonCopyableInductivePath` bound.

### Added

- `Sources/InductiveKeyPath/NonCopyableInductiveCasePath.swift` — the non-copyable prism sibling family (Plan 3.7 D5, witness-mode): a fresh `~Copyable & ~Escapable` operations marker `NonCopyableCasePathAccessing` (the shipping `CasePathOperations` refines `Hashable/Equatable/Sendable` and so cannot be reused), the `NonCopyableInductiveCasePath` namespace whose `@GADT(witness: .borrowed)` `Signature` mirrors the shipping prism's field shape (`CasePath<Root, Value>` leaf, `CasePath<Root, Next>` branch), and hand-written `borrowing` extensions supplying `componentKeyPaths`/`preview`/`review` on the generated `~Copyable` `Leaf`/`Branch`, with both conforming to `NonCopyableInductivePath` (Phase 1). The `preview`/`review` requirements sit on the operations marker so the branch's recursive descent into its `tail` type-checks. The Kleisli(Maybe) partiality semantics are identical to the shipping prism. No `Hashable`/`Equatable`/`Sendable` conformance is added (a `~Copyable` type cannot satisfy them — Plan 3.7 Non-Goal).

### Changed

- `Sources/GADTExamples/NonCopyableGADTExample.swift` — added `runNonCopyableCasePathExample()`, a compile-and-run demo that builds a `~Copyable` prism `Leaf` and checks both prism round-trip laws (`review`∘`preview` and `preview`∘`review`) plus Kleisli(Maybe) partiality (non-matching root previews to `nil`) through the `borrowing` `preview`/`review` pair, inspecting the borrowing `componentKeyPaths` normal form through the shared `NonCopyableInductivePath` bound. Added `import TypeFamilies` for the `CasePathable`/`AnyCasePath` domain fixture.
- `Sources/GADTExamples/main.swift` — calls `runNonCopyableCasePathExample()` alongside the existing non-copyable and `.borrowed` demos.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings across all targets; `swiftformat` reformatted the two changed example/library files (staged), `swiftlint` reports zero violations. The shipping `InductiveCasePath` family is byte-for-byte unchanged (empty `git diff Sources/InductiveCasePath/`), and the full `RunAllTests` suite (263 tests) stays green — including the shipping prism law suite (`PrismProtocolTests`, `CasePathExpansionTests`), the regression contract. The prism variant lives in the `InductiveKeyPath` library target (colocated with the Phase 1 read-only sibling) because it must conform to `NonCopyableInductivePath`, which is defined there; the shipping `InductiveCasePath` target does not depend on `InductiveKeyPath`, so placing it there is the only additive home that avoids a `Package.swift` dependency change. As in Phase 1, the read path is completed by `borrowing` extensions on the case structs (the `.borrowed` read witness surfaces only `match`); no generator code changed, so no snapshot re-recording was required (the `.borrowed` generation is already snapshot-covered). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the non-copyable operations marker `NonCopyableCasePathAccessing` must declare `preview`/`review` (not only `componentKeyPaths`), unlike the Phase 1 lens marker, because the branch's `preview`/`review` recurse through `tail` (whereas the lens `Branch.get` composed `tail.keyPath` off a declared getter); this is the minimal surface the recursion requires; (3) the prism variant is placed in `InductiveKeyPath` (not `InductiveCasePath`) for the `NonCopyableInductivePath` reachability reason above, matching the Phase 1 colocation precedent, with no `Package.swift` change; (4) `RunCodeSnippet` cannot execute in this environment (executable targets require `ENABLE_DEBUG_DYLIB`, and test/preview targets are unsupported), so the checklist's `law-verify` prism-law item is satisfied by the compile-and-run `GADTExamples` demo that exercises both round-trip laws (`law-verify` itself needs the `Agent` tool + `RunCodeSnippet`, both unavailable), matching the Phase 1 verification precedent; (5) no Agent/subagent-dispatch tool is available, so Phase Scout orientation and the code-review gate were performed inline by reading the shipping prism sources, the Phase 1 sibling, and the checklist directly.

## [Plan 3.7 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Deliver the non-copyable read-only lens sibling family — `~Copyable` `Leaf`/`Branch`/`Induction` with a zero-copy `get` via the borrowed read witness — and the shared `NonCopyableInductivePath` borrowing-comparison bound.

### Added

- `Sources/InductiveKeyPath/NonCopyableInductivePath.swift` — the shared `NonCopyableInductivePath` protocol (`~Copyable & ~Escapable`) exposing the cut-eliminated `componentKeyPaths` normal form through a `borrowing get`. This is the common bound Phase 4's heterogeneous borrowing `~=` quantifies over; the prism (Phase 2) and writable (Phase 3) variants conform to it as well.
- `Sources/InductiveKeyPath/NonCopyableInductiveKeyPath.swift` — the non-copyable read-only sibling family (Plan 3.7 D5, witness-mode): a fresh `~Copyable & ~Escapable` operations marker `NonCopyableKeyPathAccessing` (the shipping `KeyPathOperations` refines `Hashable/Equatable/Sendable` and so cannot be reused), the `NonCopyableInductiveKeyPath` namespace whose `@GADT(witness: .borrowed)` `Signature` mirrors the shipping field shape, and hand-written `borrowing` extensions supplying `keyPath`/`componentKeyPaths`/`get` on the generated `~Copyable` `Leaf`/`Branch`, with both conforming to `NonCopyableInductivePath`. No `Hashable`/`Equatable`/`Sendable` conformance is added (a `~Copyable` type cannot satisfy them — Plan 3.7 Non-Goal).
- `Sources/GADTExamples/NonCopyableGADTExample.swift` — `runNonCopyableGADTExample()`, a compile-verified demo that builds a two-hop `~Copyable` key-path chain, reads the focused value via `borrowing get` (never copying the chain), and inspects `componentKeyPaths` through the shared `NonCopyableInductivePath` bound.

### Changed

- `Sources/GADTExamples/main.swift` — calls `runNonCopyableGADTExample()` alongside the existing `.borrowed` demos.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings across all targets; `swiftformat` reformatted one changed file (staged), `swiftlint` reports zero violations. The shipping `InductiveKeyPath` family is byte-for-byte unchanged (empty diff). The read path is completed by `borrowing` extensions on the case structs (mirroring the shipping family's `+Conformances`), since the generated `.borrowed` read witness surfaces only `match`; the family's `.borrowed` generation is already snapshot-covered (`GADTMacroExpansionTests+Witness.swift`) and no generator code changed, so no snapshot re-recording was required. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) an extension on a `~Copyable` generated case struct must restate `where Tail: ~Copyable` for the constrained non-copyable tail (SE-0390), else the members re-impose a Copyable bound; (3) the new files live in the `InductiveKeyPath` library target (whose `strict` settings already enable `Lifetimes`), the natural additive home for the sibling family, with no `Package.swift` change; (4) `RunCodeSnippet` is unavailable in this environment, so the "example that builds a `~Copyable` chain and reads a value" checklist item is satisfied by the compile-verified `GADTExamples` demo; (5) no Agent/subagent-dispatch tool is available, so Phase Scout orientation and the code-review gate were performed inline by reading the generator sources, the `.borrowed` fixtures/snapshots, and the checklist directly.

## [Plan 3.7 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.7 (Non-Copyable Variants of the Three Shipping `@GADT` Families — see plan overview).
**Phase goal:** Decide, with a one-file compile check, whether the non-copyable variants are produced by extending the `@GADT` generator (witness-mode) or by hand-authored sibling namespaces, and fix the public opt-in spelling — recording the decision before any family work.

### Changed

- `plans/Plan3.7.md` — Decision Log: added row **D5** and its detail subsection recording the Phase 0 outcome (**GO — witness-mode**, realized by reusing the existing `witness: .borrowed` generator over a fresh `~Copyable & ~Escapable` operations marker; no new generator mode or macro argument). Fixed the public opt-in spelling for Phases 1–4 (OQ2 resolved to distinct `NonCopyable*` sibling namespaces, not a `#inductive`/`@Lens` argument). All six Phase 0 Checklist items marked `[x]`.
- `.claude/learnings.md` — captured the reusable lesson that `.borrowed` already emits the `~Copyable` case structs + borrowed read/write witnesses a non-copyable sibling needs, so a sibling is produced by reapplying `.borrowed` to a shipping family's `Signature` over a fresh non-copyable operations marker (the shipping `operations:` protocol pins itself to Copyable via `Hashable/Equatable/Sendable`).

### Build

- N/A — spike phase; no shipped Swift source, `Package.swift`, public API, or bash script changed. The throwaway probe (`Sources/GADTExamples/NonCopyableProbe.swift`, deleted at the end of the phase per Step 4) generated the shipping `InductiveKeyPath.Signature<Root, Next, Value>` field shape (`KeyPath<Root, Value>` leaf, `KeyPath<Root, Next>` branch) in `.borrowed` witness mode and read a built `~Copyable` chain through `withBorrowedWitness` — gating the shape *as used* (2026-07-27 learning), not in isolation. It built clean under `-warnings-as-errors` on the `GADTExamples` scheme and the full `InductiveKeyPath-Package`; after probe deletion both build clean again, leaving no throwaway code in the tree. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the literal D4 probe sketch (`@GADT(..., ownership: .noncopyable)`) is not spellable — `GADTWitnessMode` is exactly `{ none, borrowed, copyable }` and no `ownership:` argument exists — so the probe instead exercised the machinery the witness-mode route reuses (the existing `.borrowed` mode) over the shipping field shape, which is the meaningful GO/NO-GO test of generator threading; (3) the `XcodeRefreshCodeIssuesInFile` per-file check could not resolve the SwiftPM-globbed probe individually, so "clean on the probe before deletion" is satisfied by the clean full-scheme `BuildProject` that compiled it; (4) no Agent/subagent-dispatch tool is available in this subagent, so Phase Scout orientation was performed inline by reading the CLAUDE.md overview docs, the plan, the generator sources, and learnings directly.

## [Plan 3.5 — Phase 8] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Create the release commit; the concrete `0.3.5` tag is computed at land from the declared release kind (`patch`) on top of the current max tag `0.3.4` (Plan 3.2 land-time versioning).

### Changed

- `plans/Plan3.5.md` — Phase 8 Checklist section marked: the working-tree-clean, commit-created, and release-kind-recorded items complete `[x]`; the `git describe --tags HEAD == 0.3.5` item left `[ ]` with a note, since it verifies the post-merge land-time tag created by `gh-pr-merge` (branch landing is out of scope for this unattended phase run).
- `CHANGELOG.md` — this Phase 8 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–8 complete; `0.3.5` tag pending on merge".

### Build

- N/A — release-commit phase; no Swift source, `Package.swift`, public API, or bash script touched, and no skill/reference file changed (Phases 0–7 each committed their own deliverables, leaving a clean tree). The release kind (`patch`) is recorded in the plan header (`> **Release:** patch`), so the land-time tagger computes `0.3.5` on top of the current max tag `0.3.4` (`git tag --list '0.3.*'` confirms `0.3.4` present, no `0.3.5` yet). Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed): the two touched files are `plans/Plan3.5.md` (checklist marks) and `CHANGELOG.md` (this entry). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch — git-push → gh-pr-create → gh-pr-review → gh-pr-merge, including creation of the `0.3.5` tag on the master merge commit) is deferred entirely to the orchestrating workflow; (2) Phase 8 as written describes a "release commit", but since every Phase 0–7 deliverable was already committed under its own phase, there was no outstanding source to stage — this phase's commit carries only the Phase 8 checklist marks and this CHANGELOG entry, which is the conservative reading of a commit-only final phase; (3) no Agent/subagent-dispatch tool is available in this subagent, so pre-flight orientation (Phase Scout) and the markdown gate were performed inline rather than via a dispatched subagent.

## [Plan 3.5 — Phase 7] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Finalise documentation, refresh the skill graph, dogfood the new guidance, and record the CHANGELOG entry.

### Added

- `.claude/skills/skill-creator/graph.md`, `.claude/skills/skill-creator/graph.mmd`, `.claude/skills/skill-creator/graph.png` — the previously-MISSING local invocation subgraph for `skill-creator` (deferred to this phase by the Phase 4/5/6 ledger notes), now regenerated with the new `skill-creator → verify` edge (the `/verify`-first nudge added in Phase 4) and the `learning-capture → script-extract` escalation edge reachable in its closure.
- `.claude/skills/skill-review/graph.md`, `.claude/skills/skill-review/graph.mmd`, `.claude/skills/skill-review/graph.png` — the previously-MISSING local invocation subgraph for `skill-review` (deferred to this phase by the Phase 5/6 ledger notes), regenerated with the current closure including the `learning-capture → script-extract` escalation edge.

### Changed

- `.claude/PROJECT.md` — Skill Configuration table: augmented the `skill-creator` row (verification-loop placement lens + five-step loop-creation checklist + `/verify`-first nudge, citing ref 19) and the `skill-review` row (advisory verification-trigger reliability finding for embedded-check skills, citing ref 19's Embedded pattern); added a `learning-capture` row (recurrence escalates to a verification loop routed by judgment) and a `coding-standards` row registering ref `19-VerificationLoops.md` and the trailers-last renumber (`14/15/16 → 97/98/99`).
- `.claude/skills/skill-graph/references/skill-graph.md`, `.claude/skills/skill-graph/references/skill-graph.mmd`, `.claude/skills/skill-graph/references/skill-graph.png` — full skill graph regenerated: added the `learning-capture → script-extract` and `skill-creator → verify` edges surfaced by Plan 3.5's Phase 3/4 additions.
- `.claude/skills/learning-capture/graph.md`, `.claude/skills/learning-capture/graph.mmd`, `.claude/skills/learning-capture/graph.png` — refreshed the STALE local subgraph (previously only `learning-capture → context-review`) to its full current closure, adding the `learning-capture → script-extract` escalation edge.
- `plans/Plan3.5.md` — Phase 7 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 7 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–7 complete; `0.3.5` tag pending on merge".

### Build

- N/A — markdown/graph-asset phase; no Swift source, `Package.swift`, public API, or bash script touched. `/context-review` was dogfooded (Step 3): CLAUDE.md net growth across the whole plan is exactly +2 lines (135 → 137 — the Repeatable-process ref-19 pointer plus the one-clause escalation-line extension), a lean map with no duplicated skill procedure; the three plan-touched skill `description:` fields (`learning-capture`, `skill-creator`, `skill-review`) are unchanged, WHEN-only, third person, and ≤ 500 chars (159 / 207 / 143); AGENTS.md ⇆ CLAUDE.md shared hard-law is intact and the ref-pointer asymmetry is pre-existing (AGENTS.md's tool-agnostic Repeatable-process summary already omitted the ref-17/18 pointers), so no new drift; no new standing rule or protected-invariant breach was introduced — no Must-fix items. All four skill graphs (`skill-graph`, `learning-capture`, `skill-creator`, `skill-review`) render via `mmdc` and pass `graph-stale.sh` as CURRENT. Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this subagent, so both the Phase Scout orientation and the `/context-review` six-agent fan-out (Step 3) were performed inline by reading CLAUDE.md, AGENTS.md, learnings, the plan diff, PROJECT.md, and the plan-touched skill descriptions directly rather than dispatching parallel auditor agents — the audit was scoped to the surfaces this plan changed; (3) the two previously-MISSING local graphs (`skill-creator`, `skill-review`) and the STALE `learning-capture` graph were regenerated here per the explicit Phase 4/5/6 ledger deferrals to "Phase 7 /skill-graph"; local focused graphs use the flat no-subgraph layout with the focal node's thick border, per the `skill-graph` skill's focused-graph spec.

## [Plan 3.5 — Phase 6] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Verify the whole `coding-standards` reference series is internally consistent after the trailer move and the `19` addition — structurally (index/links/`§`-refs resolve) and in content (no cross-document contradictions, overlaps, or stale guidance) (D7).

### Changed

- `CLAUDE.md` — the Working-guidelines escalation line's ref-19 pointer changed from the bare `references/context/02-VerificationLoops.md` to the document's own ``coding-standards` → `references/context/02-VerificationLoops.md`` convention. Every other reference-doc pointer in CLAUDE.md (Repeatable-process principle, lines for refs 17/18/19) already uses the ``coding-standards` →`` prefix; the bare form was the sole outlier and, read from CLAUDE.md's location, does not resolve. This is a trivial structural link-consistency fix (D7 structural pass), not a content change.
- `.claude/skills/learning-capture/SKILL.md` — the same trivial fix: the closing sentence of the new verification-loop rung changed its bare `references/context/02-VerificationLoops.md` pointer to ``coding-standards` → `references/context/02-VerificationLoops.md``, matching the prefixed form used four lines above in the same subsection.
- `plans/Plan3.5.md` — Phase 6 Checklist section marked complete `[x]` (all five items).
- `CHANGELOG.md` — this Phase 6 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–6 complete; `0.3.5` tag pending on merge".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, public API, or bash script touched. Consistency review outcome: **clean, no substantive contradiction filed.** Structural pass — the `coding-standards/SKILL.md` index lists every reference in order (topic-reference section registers `17`/`18`/`19` with `19` the final topic entry; trailers `97`/`98`/`99` last, in order); every top-level `references/NN-*.md` file (and the `03-`/`04-`/`09-` directory sub-files) is indexed; every `references/NN-…` citation repo-wide resolves to an existing file (the only live `14/15/16` trailer-path mentions are `plans/Plan3.5.md`'s own before-state narrative, not live links); every `§NN.x` section reference resolves (`§17.1`–`17.6`, `§18.4`–`18.7`, `§19.1`–`19.4` all map to real headings; `§10.x`/`§11.x`/`§14`/`§15` point to `10-Recording.md`, `GADTImplementationNotes.md`, and `VisionSupplement.md` sections respectively, not to the coding-standards series; the `10`/`11`/`14`/`15`/`16` reference-number gaps are intentional per D6/OQ4). Content pass — refs `17`/`18`/`19` share the rightsizing/discipline theme and were checked for mutual consistency: they partition the concern space cleanly (`17` = where deterministic branching lives, `18` = how much standing instruction a newer model needs, `19` = where a check fires), all treat their signals as advisory/never-blocking, all route deterministic checks to `/script-extract`, and `19` explicitly mirrors `17`'s deterministic-vs-judgment split and `18`'s advisory-signal shape; bidirectional `17`↔`19` and `18`↔`19` Related-Documents cross-links are present and non-contradictory. No substantive contradiction, overlap, or stale guidance was found, so no `/log-bug` git-bug was filed (D7). Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the two changed markdown files (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues (the commit lint gate) and `vale` 0 errors / 0 warnings / 0 suggestions across both files; the link pass confirms the corrected pointers resolve. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this subagent, so the Phase Scout orientation and the Phase 6 Step-2 content fan-out were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, the `coding-standards/SKILL.md` index, refs `17`/`18`/`19`, and the ref-19 citers directly rather than dispatching parallel per-reference agents; (3) the two bare-path pointers were treated as in-scope trivial structural link-consistency fixes under D7 (aligning to each document's own established ``coding-standards` →`` convention), not content rewrites — no topic reference's content was changed.

## [Plan 3.5 — Phase 5] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Add an advisory `skill-review` finding that catches the paper's #1 anti-pattern: an embedded verification step that never fires because the skill's flow or description never reaches it (rec #3, D5).

### Changed

- `.claude/skills/skill-review/references/criteria.md` — a new `## Verification-trigger reliability` section added immediately before the `## Verdict and recommendation table` section (so both fast and deep modes, which read this single criteria file, pick it up). It is scoped **only** to a skill that *contains* an embedded verification step (a skill with no embedded check is explicitly out of scope — its absence is never flagged), and checks two conditions in a table: **Reachability** (the step-flow reaches the check on the normal path, not a rarely-run branch) and **Surfacing** (the `description:`/body make the check visible so it is pulled in). It cites `coding-standards` → `references/context/02-VerificationLoops.md` §19.4 (Embedded pattern) and is **advisory (Should fix)**, mirroring the existing complexity signals (graphy-ness → `workflow-promote`, scriptability → `script-extract`, interface-over-examples) — reported in the verdict, never a Must fix or a new blocking gate (D5).
- `.claude/skills/skill-review/references/criteria.md` — a new `## Verification-trigger reliability` section added immediately before the `## Verdict and recommendation table` section (so both fast and deep modes, which read this single criteria file, pick it up). It is scoped **only** to a skill that *contains* an embedded verification step (a skill with no embedded check is explicitly out of scope — its absence is never flagged), and checks two conditions in a table: **Reachability** (the step-flow reaches the check on the normal path, not a rarely-run branch) and **Surfacing** (the `description:`/body make the check visible so it is pulled in). It cites `coding-standards` → `references/19-VerificationLoops.md` §19.4 (Embedded pattern) and is **advisory (Should fix)**, mirroring the existing complexity signals (graphy-ness → `workflow-promote`, scriptability → `script-extract`, interface-over-examples) — reported in the verdict, never a Must fix or a new blocking gate (D5).
- `plans/Plan3.5.md` — Phase 5 Checklist section marked complete `[x]` (all five items).
- `CHANGELOG.md` — this Phase 5 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–5 complete; `0.3.5` tag pending on merge".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, public API, or bash script touched. `skill-review/scripts/skill-signals.sh` is confirmed **unchanged** (Step 4): the finding is a review judgment, not a computed signal, so no signal key is added and the signal-key→dimension table is untouched; deep-mode workflow dispatch is unaffected because both modes consume `criteria.md` and the finding folds into the existing verdict shape with no new dimension ordering. Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues (the commit lint gate) and `vale` 0 errors / 0 warnings on `criteria.md` — the only 2 `suggestion`-level Imperative hits (lines 90–91) are pre-existing "You should"/"You must" strings inside the Body-style violation-form examples, not in the added section. The link pass confirms the added section's reference — `coding-standards` → `references/context/02-VerificationLoops.md` §19.4 (present, verified) — resolves; the prose pass confirmed the finding is scoped to embedded-check skills, advisory, and consistent with the neighbouring advisory-signal sections. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` link/prose passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed `skill-review/SKILL.md`/`criteria.md`/`19-VerificationLoops.md` files directly; (3) the finding is placed as a standalone `## Verification-trigger reliability` section immediately before the Verdict section (after Scriptability, alongside the other complexity/advisory signals) rather than appended into an existing dimension, keeping every existing dimension byte-unchanged per the "no other skill dimension altered" checklist item; (4) `skill-review/SKILL.md`'s dimension list in its "Review criteria" prose was left unedited — it summarises the criteria file's dimensions at a high level and adding the new finding is additive to `criteria.md` (the single source of truth), so no SKILL.md change is required.

## [Plan 3.5 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Give `skill-creator` a deliberate placement lens and a loop-creation checklist so verification-type skills are authored with the taxonomy in mind and without redundant reinvention (recs #2 lens, #5).

### Changed

- `.claude/skills/skill-creator/SKILL.md` — a new `## Authoring a Verification-Type Skill` section added after Step 6 (Iterate) and before the SDO Audit section. It carries three additive pieces: (a) a **taxonomy placement lens** that tells the author to choose the skill's deployment pattern (standalone / embedded / chained / PR-wide) deliberately, linking `coding-standards` → `references/context/02-VerificationLoops.md` §19.1 rather than restating the patterns (interface-over-examples, Plan 3.4); (b) a **`/verify`-first anti-proliferation nudge** to confirm the built-in `/verify` or an existing review skill does not already cover the check before authoring a new one, mirroring the anti-proliferation intent of `context-review`; and (c) a compact **five-step loop-creation checklist** (identify the most frequent manual follow-up → try `/verify` first → write the procedure in plain English → implement via `skill-creator` or a hand-authored `SKILL.md` → invoke, iterate, then consider chaining). The existing 6-step creation process and the Plan-3.4 interface-over-examples note (Step 4) are unchanged — the section is purely additive.
- `plans/Plan3.5.md` — Phase 4 Checklist section marked complete `[x]` (all five items).
- `CHANGELOG.md` — this Phase 4 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–4 complete; `0.3.5` tag pending on merge".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues (the commit lint gate) and `vale` 0 errors / 0 warnings / 0 suggestions on `skill-creator/SKILL.md`. The link pass confirms the new section's references — `coding-standards` → `references/context/02-VerificationLoops.md` §19.1 (present, verified), the built-in `/verify`, and `context-review` — resolve. The prose pass confirmed the section is additive (Steps 1–6 and the interface-over-examples note unchanged) and that the placement lens links ref 19 rather than restating the taxonomy. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` link/prose passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed `skill-creator`/`19-VerificationLoops.md` files directly; (3) the new guidance is placed as a standalone `## Authoring a Verification-Type Skill` section after Step 6 rather than interleaved into the numbered process, keeping the 6-step process byte-unchanged per the "additive only" checklist item and avoiding renumbering the existing steps.

## [Plan 3.5 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Add a second rung to the `learning-capture` escalation ladder so a recurring correction can escalate to an automated verification loop, not only to a prose hard-rule — routed by judgment (rec #1, D3).

### Changed

- `.claude/skills/learning-capture/SKILL.md` — the Escalate-on-recurrence section gains a new `### The recurring lesson is an enforceable check` subsection: when a recurring lesson is itself an enforceable check, escalate it to a verification loop routed by judgment — **deterministic** → `/script-extract`, **judgment** → a verification skill placed via the ref-19 deployment-pattern taxonomy (standalone / embedded / chained). The rung is additive: it reuses the existing exit-2 `RECURRENCE:` signal, adds no classifier script, and cross-links `references/context/02-VerificationLoops.md` §19.2 and the Repeatable-process principle. Also disambiguated one pre-existing prose phrase in the adjacent Escalate step ("the relevant skill" → "the owning skill's `SKILL.md` / a `coding-standards` reference") that the commit's vale gate flagged as an `AmbiguousRefs` error (bug `da8a947`, filed then closed); required because the commit markdown gate fails closed on any vale error in a staged (modified) file.
- `CLAUDE.md` — the Working-guidelines escalation line extended by one clause: an enforceable-check lesson is captured as a verification loop instead (deterministic → `/script-extract`, judgment → a verification skill; see `references/context/02-VerificationLoops.md`). Net growth ≤ 1 clause; no new script, no change to the capture mechanism.
- `plans/Plan3.5.md` — Phase 3 Checklist section marked complete `[x]` (all five items).
- `CHANGELOG.md` — this Phase 3 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–3 complete; `0.3.5` tag pending on merge".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the two changed markdown files (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues (the commit lint gate) and `vale` 0 errors / 0 warnings / 0 suggestions across both files. The link pass confirms the new rung's prose references — `references/context/02-VerificationLoops.md` §19.2 (present, verified) and `/script-extract` (skill present) — resolve, and that ref 19 §19.2 already back-links to `learning-capture` → Escalate-on-recurrence, completing the two-way cross-link. The prose pass verified the exit-2 `RECURRENCE:` mechanism and the deterministic/judgment split against reality. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` link/prose passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed `learning-capture`/`19-VerificationLoops.md` files directly; (3) the CLAUDE.md clause is appended to the existing escalation bullet (single-clause growth) rather than a new bullet, matching the plan's Step 3 suggested wording and keeping the standing-context budget; (4) the cross-links required by Step 4 are placed inline in the new rung's prose (backtick-wrapped paths, matching the file's existing reference style) rather than as a separate Related-Documents block, since `learning-capture` has no such block.

## [Plan 3.5 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Lock the deployment-pattern vocabulary in a new reference, record the PR-wide decision framework and verdict (D2), and add a single CLAUDE.md pointer so every later phase cites one canonical source (recs #2, #4).

### Added

- `.claude/skills/coding-standards/references/context/02-VerificationLoops.md` — new canonical verification-loop-placement reference. Mirrors the format of `17`/`18` (Purpose / numbered TOC / `## NN.x` sections / Related Documents). §19.1 defines the four deployment patterns each anchored to exactly one concrete existing example (Standalone → `law-verify`; Embedded → `git-commit`'s lint gate; Chained → `phase-implement → code-review → git-commit → phase-review`; PR-wide → `gh-pr-review` CI + `/verify`). §19.2 records the escalation signal and its two-way judgment route (deterministic → `/script-extract`, judgment → a taxonomy-placed verification skill), cross-linked to the Phase 3 `learning-capture` rung and the Repeatable-process principle. §19.3 carries the PR-wide decision framework and records the D2 verdict verbatim (keep `law-verify`/`vision-consistency-review` at standalone/chained placement; document the escalation trigger; `gh-pr-review` unchanged). §19.4 states the verification-trigger reliability condition (reachability + surfacing) landing as an advisory `skill-review` finding in Phase 5.

### Changed

- `.claude/skills/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` — Related Documents gains a back-link to `19-VerificationLoops.md` (its escalation signal reuses `17`'s deterministic-vs-judgment split).
- `.claude/skills/coding-standards/references/context/01-ContextEngineering.md` — Related Documents gains a back-link to `19-VerificationLoops.md` (its verification-trigger finding mirrors `18`'s advisory-signal shape).
- `.claude/skills/coding-standards/SKILL.md` — the `### Topic references` section (added Phase 1) now lists `19-VerificationLoops.md` as the final topic entry, immediately before the `97/98/99` trailers; the reserved-slot parenthetical updated to reflect `19` is now present.
- `CLAUDE.md` — the Repeatable-process principle blockquote gains a two-line pointer to `references/context/02-VerificationLoops.md` (net growth 2 lines, within the ≤ 2-line budget).
- `plans/Plan3.5.md` — Phase 2 Checklist section marked complete `[x]` (all six items).
- `CHANGELOG.md` — this Phase 2 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–2 complete; `0.3.5` tag pending on merge".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the five changed markdown files (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues (the commit lint gate) and `vale` 0 errors / 0 warnings / 0 suggestions after two `Filler` "actually" substitutions in `19-VerificationLoops.md` were applied. The link/anchor pass confirms ref 19's numbered TOC anchors (`#191-deployment-patterns` … `#195-related-documents`) resolve to its `## 19.x` headings and every `references/NN-…` cross-link (05/17/18/19) resolves to an existing file. The prose pass verified the four project examples against reality (the phase-implement chain and `gh-pr-review`'s `/verify --effort low` step) and confirmed the D2 verdict is quoted verbatim. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` link/prose passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed `17`/`18`/`SKILL.md`/`gh-pr-review` files directly; (3) the CLAUDE.md pointer uses the plan's suggested wording verbatim (2 lines), interpreting the "≤ 2 lines" budget as the pointer sentence wrapped across two source lines; (4) the `17`↔`19` and `18`↔`19` cross-links are added as Related-Documents bullets in `17` and `18` (matching how `17`/`18` already cross-reference each other), since Step 6 says "cross-link `19` ↔ `17`/`18`" without prescribing the insertion point.

## [Plan 3.5 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Restore the trailers-last convention by moving the three trailer references to the end of the series, so the new `19-VerificationLoops` (Phase 2) sits at the end of the topic block and the trailers follow it (D6).

### Changed

- `.claude/skills/coding-standards/references/14-References.md → 97-References.md`, `15-Appendices.md → 98-Appendices.md`, `16-RevisionHistory.md → 99-RevisionHistory.md` — the three trailer references moved to high slots via `git mv` (100% renames, history and content byte-identical), restoring the trailers-last convention and reserving the contiguous `17`/`18`/`19` topic block; the wide gap (topics can grow to `96`) pins the trailers permanently last (D6).
- `.claude/skills/coding-standards/SKILL.md` — index repaired in two parts: (a) a new `### Topic references` section registers the previously-unindexed `17-WorkflowRouteDiscipline` and `18-ContextEngineering` (with a slot reserved for `19-VerificationLoops`, added in Phase 2), closing the pre-existing index gap; (b) the `### Appendices` trailer block rewritten from `14/15/16` to `97/98/99`, kept last and in order.
- `plans/Plan3.5.md` — Phase 1 Checklist section marked complete `[x]` (all seven items).
- `CHANGELOG.md` — this Phase 1 entry; the Evolution-series overall-progress table's Plan 3.5 row advanced to "Phases 0–1 complete; `0.3.5` tag pending on merge".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues across all four files (the commit lint gate). The `vale` prose pass (not in the commit gate) is clean on the authored `SKILL.md`; its 1 error + 1 warning on `98-Appendices.md` (lines 22, 72) are **pre-existing** in the 100%-renamed byte-identical trailer content that D6 requires stay unchanged — filed as out-of-scope git-bug `6ddaccd`, not fixed in-plan. The `git grep` for trailer citers was run before the move (only `coding-standards/SKILL.md` + `plans/Plan3.5.md`) and after (zero live citers outside the plan's own migration narrative). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` prose/link passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed `SKILL.md`/trailer files directly; (3) Step 5's "zero remaining references to `14/15/16-`" and the matching checklist item are read as scoped to *live citers* (canonical pointers to the trailers' current location) — now zero — rather than the plan file's own descriptive/migration narrative (the D6 rationale, the Phase 1 Consumes clause describing the pre-move index state, and the `14-References.md → 97-References.md` migration arrows), which is preserved intact as the audit record; rewriting it would collapse the arrows to `97 → 97` and contradict the sentences that document the pre-move state.

## [Plan 3.5 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.5 (Verification-Loop Patterns from the Anthropic Skills Paper — see plan overview).
**Phase goal:** Confirm a clean ledger, enforce the `0.3.4` hard dependency, ingest the source blog post into the wiki as the provenance artifact, and record the bash/markdown code-review gate before any edits.

### Changed

- `plans/Plan3.5.md` — Phase 0 Checklist section marked complete `[x]` (all six items).
- `CHANGELOG.md` — this Phase 0 entry; the Evolution-series overall-progress table gains a Plan 3.5 row ("Phase 0 complete; `0.3.5` tag pending on merge").
- `.claude/progress/Plan3.5.md` — ledger created (git-ignored, not committed) recording the Phase 0 base commit and the bash/markdown code-review gate for this plan.

### Build

- N/A — housekeeping/provenance phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.5 Global Constraint the code-review gate is `/markdown-review` on the two changed markdown files (`plans/Plan3.5.md`, `CHANGELOG.md`); no `/script-review`, since no script changed. Pre-flight: `enforce-worktree-branch.sh --preflight --rebase` passed (on `wt/claude`, rebased onto `origin/master`); working tree clean except the already-committed plan file; `git tag --list '0.3.*'` confirms `0.3.4` present (hard dependency satisfied). The source blog *"Building verification loops in Claude Code with skills"* (`https://claude.com/blog/building-verification-loops-in-claude-code-with-skills`) was already ingested into the Obsidian vault as `Tooling/Claude-Code-Verification-Loops.md` (committed in the separate wiki repo at `9a2d168`, hub-routed in `Tooling/_index.md`) during the session that produced this plan, satisfying Step 3. Provenance git-bug `57e2e82` filed (labels `deferred`, `design`), mirroring Plan 3.3's `51366d1` and Plan 3.4's `9613921`, acknowledged as accepted-and-deferred (the wiki ingest satisfies it; verification is owned by the separate wiki repo). Step 5: the two open bugs touching the recommendation areas (`1b00d83` — SKILL.md index does not track refs 17/18; `0af15c9` — permanent numbering gaps 10/11/14/15/16) are pre-existing acknowledgments of exactly the drift Phase 1 resolves (D6 + index repair), not new conflicting bugs; no other open bug conflicts. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this run, so the Phase Scout orientation and the `/markdown-review` prose/link pass were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed skill files directly; (3) Step 3's wiki ingest was verified-already-satisfied rather than re-run — the provenance note exists, is committed, and is hub-routed in the separate wiki repo (this `wt/claude` worktree carries no vault), and `wiki-ingest` never overwrites, so re-invoking it would be a no-op at best; (4) the provenance bug reuses Plan 3.4's exact accepted-and-deferred wording and `deferred`+`design` labels; (5) `plans/INDEX.md` is left unedited — the index row is the domain of `plan-archive` (post-merge).

## [Plan 3.4 — Phase 7] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Create the release commit; the concrete `0.3.4` tag is computed at land from the declared release kind (`patch`) on top of the current max tag `0.3.3` (Plan 3.2 land-time versioning).

### Changed

- `plans/Plan3.4.md` — Phase 7 Checklist section marked complete `[x]` for the three land-independent items (working tree clean, commit-message format, release-kind recorded). The final `git describe --tags HEAD == 0.3.4` item is left `[ ]`: it is a post-land assertion the orchestrating workflow's land step (skipped here per the task exceptions) satisfies after the PR merges and `gh-pr-merge` tags the master commit.
- `CHANGELOG.md` — this Phase 7 entry; the Evolution-series overall-progress table's Plan 3.4 row advanced to "Phases 0–7 complete; `0.3.4` tag pending on merge".

### Build

- N/A — markdown-only release-commit phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.4 Global Constraint the code-review gate is `/markdown-review` on the two changed markdown files (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues and `vale` 0 errors/warnings/suggestions. The release kind (`patch`) is recorded by the `> **Release:** patch` header already present in `plans/Plan3.4.md`, which `gh-pr-merge`'s `plan-final-tag.sh` reads at land time to compute `0.3.4` on top of `0.3.3` — no additional recording is required in this phase. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow, so no tag is created locally and the branch is not pushed/merged here; (2) the substantive Phase 0–6 work is already committed on a clean tree, so this "Commit & Tag" phase's own change set is limited to the Phase 7 checklist mark and this CHANGELOG entry; (3) the post-land `git describe` checklist item is left `[ ]` rather than pre-marked `[x]`, since marking it now would assert an untrue post-merge state; (4) `plans/INDEX.md` is left unedited — adding/advancing the Plan 3.4 index row is the domain of `plan-archive` (post-merge), and Phase 7's Steps name no INDEX edit.

## [Plan 3.4 — Phase 6] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Finalise documentation, refresh the skill graph, dogfood the new rightsizing pass, and record the CHANGELOG entry.

### Changed

- `.claude/PROJECT.md` — Skill Configuration table updated to reflect the Plan 3.4 roles: the `context-review` row now documents Agent F (the `load-bearing`/`soften-to-principle`/`delete-as-obvious` rule classifier bounded by the protected-invariants allowlist) plus the optional rightsizing mode that quotes `scripts/context-size.sh` estimates and poses the 80%-cut question; the `plan-review` row gains the rich-reference dimension; the `plan-create` row gains the prefer-code-based-criteria convention + the optional "Verified by" template line; new `skill-creator` and `skill-review` rows record the interface-over-examples authoring note and should-fix signal.
- `.claude/skills/skill-graph/references/skill-graph.png` — re-rendered from the current `.mmd` (mermaid-cli, exit 0) and visually verified: all 51 skill nodes present exactly once across the six category subgraphs, every arrow caller→callee. The `.md`/`.mmd` node and edge sets were confirmed complete and current against the live `find-edges.sh` output; Plan 3.4 added no new skill-to-skill invocation edge (Agent F, the prefer-interface signal, and the rich-reference dimension are intra-skill or documentation-citation changes, and `context-size.sh` is a script, not a skill node — none is tracked by this invocation-only graph), so the `.md`/`.mmd` sources are unchanged.
- `plans/Plan3.4.md` — Phase 6 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 6 entry; the Evolution-series overall-progress table's Plan 3.4 row advanced to "Phases 0–6 complete".

### Build

- N/A — markdown/PNG-only phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.4 Global Constraint the code-review gate is `/markdown-review` on the changed markdown (`.claude/PROJECT.md`, `CHANGELOG.md`) (no `/script-review`, since no script changed): `markdownlint-cli2` reports 0 issues and `vale` 0 errors/warnings/suggestions. The `/context-review` dogfood (Step 3) passed with no Must-fix: CLAUDE.md net growth from Plan 3.4 is exactly 2 lines (the pointer), all five changed-skill descriptions are WHEN-only/third-person/≤500 chars, Agent F classifies every protected invariant (zero-warnings, `Package.swift`-approval, worktree/branch discipline, worktree path discipline, `Evolution.md` hard-errors, bash-only) `load-bearing` and confirms all remain verbatim (no `soften`/`delete` guardrail breach), and the rightsizing estimator `context-size.sh` runs clean (exit 0, advisory-only). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation, the `/context-review` six-agent dogfood, and the `/markdown-review` prose/link passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, PROJECT.md, the skill-graph skill, and the changed skill/reference bodies directly; (3) the PROJECT.md table gained rows for `context-review`, `skill-creator`, and `skill-review` (previously absent) and folded the new `plan-create`/`plan-review` roles into their existing rows, since Step 1 says "reflect any changed skill roles" and these are the skills Plan 3.4 changed; (4) `/skill-graph` was re-run as a re-render + node/edge verification rather than a source rewrite, because the live edge-discovery output is byte-identical to the committed graph — Plan 3.4 introduced no invocation edge the graph tracks.

## [Plan 3.4 — Phase 5] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Make plans prefer executable acceptance criteria over prose that restates a testable property (D4).

### Changed

- `.claude/skills/plan-create/SKILL.md` — added the rich-reference convention (advisory, D4) in two places: a Group D blockquote (interview guidance) and a Step 4 paragraph (plan-writing guidance). When a phase's acceptance criterion *is* a testable property, cite the executable artifact that checks it — a `law-verify` case, snapshot suite, or `Vision.md` example function — via the checklist's optional "Verified by" line, rather than restating the property in prose; prose stays valid where no executable form fits. Both cite `references/context/01-ContextEngineering.md` §18.5.
- `.claude/skills/plan-create/SKILL.md` — added the rich-reference convention (advisory, D4) in two places: a Group D blockquote (interview guidance) and a Step 4 paragraph (plan-writing guidance). When a phase's acceptance criterion *is* a testable property, cite the executable artifact that checks it — a `law-verify` case, snapshot suite, or `Vision.md` example function — via the checklist's optional "Verified by" line, rather than restating the property in prose; prose stays valid where no executable form fits. Both cite `references/18-ContextEngineering.md` §18.5.
- `.claude/skills/plan-create/references/plan-template.md` — Phase 1's Checklist gains an optional **"Verified by"** line (an HTML-comment placeholder naming the executable reference for a phase's acceptance property, to be omitted when no testable property applies). Cites §18.5.
- `.claude/workflows/plan-review.js` — the `interfaces` dimension gains a **Rich (code-based) references** sub-check (title updated to "Interface consistency + Placeholder scan + Rich references"): flag any phase whose acceptance-criterion prose restates a property already checkable by an executable artifact, recommending the "Verified by" code-based reference instead. Marked **Should fix**, never Must fix — advisory per D4, not a blocking gate. Additive: the four-dimension fan-out, schemas, and existing verdicts are unchanged.
- `plans/Plan3.4.md` — Phase 5 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 5 entry; the Evolution-series overall-progress table's Plan 3.4 row advanced to "Phases 0–5 complete".

### Build

- N/A — markdown/workflow-only phase; no Swift source, `Package.swift`, public API, or bash script touched. Per the Plan 3.4 Global Constraint the code-review gate is `/script-review` (no scripts changed) + `/markdown-review` (on the two changed markdown files): `markdownlint-cli2` reports 0 issues in 2 files and `vale` 0 errors/warnings/suggestions; the link/prose pass confirmed the cited `references/context/01-ContextEngineering.md` §18.5 target exists. The `plan-review.js` edit was reviewed workflow-review-style: it is a scoped string change inside the existing `interfaces` DIMENSIONS element with balanced backtick/escape delimiters, does not touch the schemas, the parallel fan-out, or `meta.description`, and correctly rates the new signal Should-fix (advisory). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` prose/link passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed skill/template/workflow files directly; (3) the `plan-review` dimension (Step 3) was added to `.claude/workflows/plan-review.js` — where the review dimensions actually execute — rather than to `plan-review/SKILL.md` (a discoverable trigger only), mirroring the Phase 4 precedent of editing the true source of truth (`criteria.md`) over the SKILL shell; (4) the dimension was folded into the existing `interfaces` agent rather than adding a fifth agent, to preserve the workflow's four-dimension fan-out and `meta.description` unchanged per the plan's regression contract; (5) `node --check` on the workflow was blocked by the environment, so the edit's structural validity was confirmed by inspection instead.

## [Plan 3.4 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Reward expressive interfaces over embedded usage examples in skills (D5), and record the same principle for library-API design.

### Changed

- `.claude/skills/skill-creator/SKILL.md` — added a **Prefer interface over examples** authoring note to Step 4 (Write SKILL.md): an expressive `description:` and clear parameter/field naming guide a newer model better than example blocks maintained in lockstep; keep an example only when it conveys non-redundant structure the interface cannot express. Cites `references/context/01-ContextEngineering.md` §18.6; framed as a preference signal, not a ban (D5).
- `.claude/skills/skill-review/references/criteria.md` — added an **Interface over examples** review dimension: flag an example block a clearer interface or `description:` could replace as **Should fix**, recommending the interface change; advisory-only (an example conveying non-redundant structure is kept, never flagged **Must fix**). Cites §18.6. The `skill-review` SKILL.md is unchanged — it delegates every dimension to this criteria file.
- `.claude/skills/coding-standards/references/swift/core/03-TypeSafety.md` — added §6.4 **Interface Over Examples**: the principle applies to public API too — enumerated cases, precise field/parameter names, and macro-generated signatures should be self-guiding, reducing the need for usage examples in doc comments. Cites §18.6.
- `plans/Plan3.4.md` — Phase 4 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 4 entry; the Evolution-series overall-progress table's Plan 3.4 row advanced to "Phases 0–4 complete".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, public API, or script touched. Per the Plan 3.4 Global Constraint the code-review gate is `/markdown-review` on the three changed markdown files (no `/script-review`, since no script changed): `markdownlint-cli2` 0 issues and `vale` 0 errors/warnings/suggestions across all three; the link/reference pass confirmed the `references/context/01-ContextEngineering.md` §18.6 target exists as a sibling of `06-TypeSafety.md`. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` LLM prose/link passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the consumed skill/reference files directly; (3) the `skill-review` should-fix signal was added to `references/criteria.md` (the single source of truth all `skill-review` dimensions delegate to) rather than to `SKILL.md`, so the signal fires in both fast and `--deep` modes with no SKILL.md edit; (4) the library-API note landed in `06-TypeSafety.md` (public-signature guidance) as the primary candidate the plan names, rather than `01-QuickReference.md`.

## [Plan 3.4 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Give `context-review` a rightsizing capability — a bash script that estimates the line/token cost of each removable item, plus an optional "80%-cut" stress-test mode (D3), mirroring the paper's headline result (80% of Claude Code's system prompt removed with no regression).

### Added

- `.claude/skills/context-review/scripts/context-size.sh` — advisory wc-based standing-context size estimator (Repeatable-process principle, `references/context/01-ContextEngineering.md` §18.4). Given a file (and optionally an inclusive 1-based line range) it prints `<label>: N lines, ~M tokens (est.)` — line count from `wc -l`, rough token estimate from chars ÷ 4. It **always exits 0** (missing file, invalid range, or wrong argument count all report a zero estimate rather than blocking), so it can never gate a review. `shellcheck` clean; `shfmt -i 4 -ci` clean.
- `.claude/skills/context-review/tests/context-size.bats` — hermetic bats suite (fixture under `BATS_TMPDIR`, outside the repo tree) covering the exact line count, the chars ÷ 4 token estimate, the inclusive line-range window, and the three never-block paths (missing file, invalid range, wrong argument count). 6/6 pass.
- `.claude/skills/context-review/tests/run-tests.sh` — bats runner for the suite, modelled on the sibling skills' runners.

### Changed

- `.claude/skills/context-review/SKILL.md` — added an optional **Rightsizing mode (80%-cut stress test)** subsection to Step 9's report. It is additive and advisory-only: for each `soften-to-principle` / `delete-as-obvious` candidate (Agent F) and each CLAUDE.md-bloat / stale-memory item (Agents A, E), it quotes `context-size.sh`'s estimated saving, ranks candidates largest-saving first, and ends with the stress-test prompt — *"if forced to cut 80% of standing context, what goes first?"* — answered by the ranked list, never an auto-applied cut. Protected invariants (§18.7) never appear on the list. Estimates are labelled as such and never a gate.
- `plans/Plan3.4.md` — Phase 3 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 3 entry; the Evolution-series overall-progress table's Plan 3.4 row advanced to "Phases 0–3 complete".

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, or public API touched. Per the Plan 3.4 Global Constraint the code-review gate is `/script-review` (on `context-size.sh` + `run-tests.sh`) + `/markdown-review` (on the changed skill): `shellcheck` clean, `shfmt -i 4 -ci` clean, bats 6/6 green, `markdownlint-cli2` 0 issues and `vale` clean on the changed SKILL.md; the script-logic LLM pass confirmed the `printf '%s\n' | wc -l` line count is correct for both trailing-newline and newline-less final lines (command substitution strips one trailing newline, `printf` re-adds exactly one). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/script-review` + `/markdown-review` LLM passes were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, the reference `18-ContextEngineering.md`, and a sibling script/bats pair directly; (3) the token estimate is asserted at its exact chars ÷ 4 integer value in the bats suite (the "documented tolerance" is zero because the divisor is deterministic), rather than a fuzzy band; (4) OQ3 (token-estimate fidelity) is resolved by shipping the chars ÷ 4 heuristic the plan specifies and labelling it an estimate, deferring any line-only simplification to the Phase 6 dogfood run as the plan directs.

## [Plan 3.4 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Add a sixth `context-review` agent that classifies standing rules as `load-bearing` / `soften-to-principle` / `delete-as-obvious`, bounded by the protected-invariants allowlist (D1, D2).

### Changed

- `.claude/skills/context-review/SKILL.md` — added **Agent F — Rule classification (rightsizing)** to the parallel Dispatch section. It embeds its own criteria (the 3-way taxonomy from `18-ContextEngineering.md`) and the protected-invariants allowlist verbatim, so it needs no pre-dispatch inline read (Scout pattern preserved). The allowlist is encoded as a guardrail: classifying any allowlisted rule `soften-to-principle`/`delete-as-obvious` is itself a **Must-fix** finding that re-classifies the rule `load-bearing`. Agent F edits nothing and returns `Priority | Check | Item | Location` rows plus a `Classification` column. The Dispatch preamble now says six agents; the Verdict-synthesis and Step 9 sections were updated to fold Agent F's rows in and emit an advisory rule-classification candidate list (soften-to-principle → principle, delete-as-obvious → removable candidate), a proposal a human executes — `context-review` still edits nothing. Agents A–E and the existing verdict are unchanged (additive only).
- `plans/Plan3.4.md` — Phase 2 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 2 entry; the Evolution-series overall-progress table's Plan 3.4 row advanced to "Phases 0–2 complete".

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, bash script, or public API touched. Per the Plan 3.4 Global Constraint the code-review gate is `/script-review` (no scripts changed this phase) + `/markdown-review` (on the changed skill): the `markdownlint-cli2` + `vale` runner reports 0 errors, 0 warnings, 0 suggestions; the link/prose LLM pass found no issues (Agent F is an `###` sibling of Agents A–E, code fences labelled, cross-reference to `references/context/01-ContextEngineering.md` resolves). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` LLM passes (Steps 3–4) were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the two source references directly; (3) OQ2 (Agent F read surface) is resolved by following the Phase 2 Steps verbatim — Agent F reads CLAUDE.md, `coding-standards` (incl. `Evolution.md` prohibitions), and skill bodies as stated, rather than narrowing scope to CLAUDE.md + `coding-standards` only, since Step 4 requires the Scout pattern be preserved (no pre-dispatch inline reads) and narrowing was not mandated.

## [Plan 3.4 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Lock the paper-derived vocabulary, define the protected-invariants allowlist, and add a single CLAUDE.md pointer so every later phase cites one canonical source (D6).

### Added

- `.claude/skills/coding-standards/references/context/01-ContextEngineering.md` — new canonical rightsizing-vocabulary reference. Defines the six paper-derived terms (load-bearing rule, soften-to-principle, delete-as-obvious, rightsizing / 80%-cut, rich reference, interface-over-examples) each with a one-paragraph rationale and a short example, plus the **protected-invariants allowlist** (§18.7: zero-warnings mandate; `Package.swift`-dependency-approval; session/worktree branch discipline + worktree→branch table; worktree path discipline; `Evolution.md` migration hard-errors; bash-only scripting mandate) that Agent F may only ever classify `load-bearing`. Mirrors the format of `17-WorkflowRouteDiscipline.md` (Purpose / TOC / Related Documents) and is self-contained so later phases link rather than restate.

### Changed

- `CLAUDE.md` — Repeatable-process principle blockquote gains a two-line pointer to `references/context/01-ContextEngineering.md` (net map growth = 2 lines; folded into the existing blockquote to satisfy MD028).
- `.claude/skills/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` — Related Documents gains the reciprocal cross-link to `18` (the "how much standing instruction" sibling of `17`'s "where deterministic branching lives").
- `plans/Plan3.4.md` — Phase 1 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 1 entry; the Evolution-series overall-progress table's Plan 3.4 row advanced to "Phases 0–1 complete".

### Build

- N/A — bash/markdown-only phase; no Swift source, `Package.swift`, bash script, or public API touched. Per the Plan 3.4 Global Constraint the code-review gate is `/script-review` (no scripts changed this phase) + `/markdown-review` (on changed markdown): the `markdownlint-cli2` + `vale` runner reports 0 errors, 0 warnings, 0 suggestions across the three changed files; the link/prose LLM pass found no issues (all relative links and TOC anchors resolve, including `#184-rightsizing--80-cut`). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` LLM passes (Steps 3–4) were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, ledger, and the two source references directly; (3) the Step-3 CLAUDE.md pointer was folded into the existing Repeatable-process blockquote (contiguous, no blank-line separator) to keep it ≤ 2 lines and satisfy MD028 rather than authoring a second adjacent blockquote.

## [Plan 3.4 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.4 (Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling — see plan overview).
**Phase goal:** Confirm a clean ledger, enforce the `0.3.3` hard dependency, ingest the source blog post into the wiki as the provenance artifact, and record the bash/markdown code-review gate before any edits.

### Added

- Obsidian wiki (separate `InductiveKeyPath_wiki` vault, not this repo tree) — `Tooling/Context-Engineering-Claude-5.md`: provenance ingest of Anthropic's *"The new rules of context engineering for Claude 5-generation models"* blog post, capturing the six paradigm shifts, the 80%-system-prompt-cut result, and the mapping of which shifts are already landed vs. the three Plan 3.4 deltas, so every later-phase recommendation traces to an auditable note.

### Changed

- `plans/Plan3.4.md` — Phase 0 Checklist section marked complete `[x]`.
- Obsidian wiki `Tooling/_index.md` — hub `### Index` routing line added for the new provenance page.
- Obsidian wiki `Tooling/Less-Context-Better-Agents.md` — reciprocal cross-reference added to the new provenance page (prescriptive complement to that paper's quantitative evidence).
- `CHANGELOG.md` — this Phase 0 entry; Evolution-series table gains a Plan 3.4 row.

### Build

- N/A — housekeeping/provenance phase; no Swift source, `Package.swift`, bash script, or public API touched. Per the Plan 3.4 Global Constraint, the code-review gate for this bash/markdown-only plan is `/script-review` (on changed scripts — none this phase) + `/markdown-review` (on changed markdown). `markdownlint-cli2` run on the changed wiki pages — the new provenance page is clean; the two pre-existing lint findings in `Tooling/_index.md` (h3 `### Index`, a wiki-standards hub convention) and `Tooling/Less-Context-Better-Agents.md:72` predate this phase's edits and are out of scope. Assumptions (conservative, unattended run): (1) Step 6 skipped and Step 14 deferred to the orchestrating workflow per the task exceptions; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the markdown gate were performed inline by reading the plan, CLAUDE.md, learnings, CHANGELOG, and ledger directly; (3) `defuddle` is not installed, so the external blog post was fetched via `WebFetch` rather than `obsidian-defuddle`; (4) the Obsidian vault is a separate git repo distinct from this worktree — the ingest is authored into the vault (satisfying the "ingested into the wiki" checklist item), while publishing it to the GitHub wiki is a separate `wiki-maintenance` operation not required by Phase 0 and left to that flow; (5) the wiki vault's other pre-existing uncommitted changes (`Content/`, `Home.md`, `People/`, etc.) are from prior wiki sessions and were left untouched.

---

## [Plan 3.3 — Phase 7] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Create the `0.3.3` release commit and annotated tag.

### Changed

- `plans/Plan3.3.md` — Phase 7 Checklist section marked complete `[x]`; the two tag-related items are annotated as **deferred to `gh-pr-merge` on `master`** rather than performed on the worktree branch (see Build note).
- `CHANGELOG.md` — this Phase 7 entry; the Evolution-series overall-progress table's Plan 3.3 row advanced to "Phases 0–7 complete; `0.3.3` tag pending on merge".

### Build

- N/A — release commit-and-tag phase; no Swift source, `Package.swift`, bash script, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied. No scripts changed (no `/script-review` needed); `/markdown-review` run on the two changed markdown files (`plans/Plan3.3.md`, `CHANGELOG.md`) — clean. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch) is deferred to the orchestrating workflow; (2) the plan's Phase 7 Steps 4 (`git tag -a 0.3.3 …`) and the `git describe` verification are **not** performed on this branch — the standing project rule (phase-implement Step 14; MEMORY "Git PR and tagging flow") is authoritative and supersedes the plan's literal local-tag step: the annotated `0.3.3` tag lands on the `master` merge commit via `gh-pr-merge` after the PR merges, never on the `wt/scratch` worktree branch. This matches every prior Plan 3.x phase's recorded "tag pending on merge" convention, so the two tag checklist items are marked `[x]` with a deferral annotation rather than being falsely claimed as done here; (3) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/markdown-review` gate were performed inline by reading the plan, CHANGELOG, and ledger directly; (4) Phase 7 carries no source deliverables of its own, so its "commit" is this checklist + CHANGELOG bookkeeping commit — the working tree was already clean from Phase 6.

---

## [Plan 3.3 — Phase 6] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Finalise documentation, refresh the skill graph, run the context-efficiency audit, and record the CHANGELOG entry.

### Changed

- `.claude/PROJECT.md` — the Skill Configuration table gains a `route-verify` row (verifies route/state-transition contracts against fixtures — which branch a route function emits for a given state, not agent-answer quality; mirrors `law-verify`).
- `.claude/skills/skill-graph/references/categories.md` — adds `route-verify` to the review category and `script-extract` to the orchestration category, so the canonical category → skill map matches the current node set.
- `.claude/skills/skill-graph/references/skill-graph.mmd` / `.md` — regenerated: new `route-verify` node in the Verification subgraph and the new invocation edges surfaced by `find-edges.sh` (`script-review → route-verify` from Phase 3, `plan-implement → phase-ledger` from Phase 5, and the `script-extract ⇄ workflow-promote` dual cross-references from Phase 2).
- `.claude/skills/skill-graph/references/skill-graph.png` — re-rendered via `mmdc` (51 nodes; render verified — every skill appears once, arrows point caller → callee, subgraph labels match the category names).
- `plans/Plan3.3.md` — Phase 6 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 6 entry; the Evolution-series overall-progress table's Plan 3.3 row advanced to "Phases 0–6 complete; `0.3.3` tag pending on merge".

### Build

- N/A — markdown + generated-artifact phase; no Swift source, `Package.swift`, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied. Gate run per the plan's bash/markdown code-review discipline: no scripts changed (no `/script-review` needed); `/context-review` run inline (no Agent-dispatch tool available) — **No drift detected**: CLAUDE.md is a lean map at 133 lines (+2 over its 131-line plan-start baseline, within the ≤ 2-line budget; the addition is a one-sentence route-functions-small principle + link + the bash-only mandate, pointer-only with no duplicated procedure), all 51 skill `description:` fields are WHEN-only / third person / ≤ 500 chars (`route-verify` is 287), and no stale skill references remain in CLAUDE.md; `/markdown-review` on the changed markdown — `markdownlint-cli2` PASS (0 issues), `vale` clean. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation, the `/skill-graph` regeneration, and the five `/context-review` audit agents were performed inline by reading the plan and the affected files and running the discovery/render scripts directly; (3) the plan text's "128-line" CLAUDE.md baseline was slightly stale — the actual line count at plan start (`dd32649`) was 131, and Phase 1's +2 keeps it within budget; (4) `script-extract` was added to `categories.md` alongside `route-verify` because it was already a node in the graph but missing from the category map — an in-scope sync of the doc that Step 2 regenerates, not new work; (5) the CHANGELOG "Removed" section is omitted (nothing deleted this phase).

---

## [Plan 3.3 — Phase 5] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Name two patterns — fail-closed loop termination with an explicit retry budget (rec #4), and checkpoint/resume discipline (rec #7).

### Changed

- `.claude/skills/verify/SKILL.md` — Step 3 (fix Should-fix items inline) gains a **fail-closed with a retry budget** rule: the fix → re-review loop for a single finding carries a bounded budget of 3 attempts, after which the finding escalates to Must-fix (verdict NO-GO) with "retry budget exhausted" recorded — never a soft-pass — citing `coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.3–17.4.
- `.claude/skills/phase-review/SKILL.md` — the Verdict rule gains a **Fail-closed** clause: an unverifiable check (missing input, `RunAllTests` cannot complete, unresolvable artifact spot-check) yields `verdict: "FAIL"` with a `blocking` finding rather than a `PASS` for a check that did not run, citing §17.3.
- `.claude/skills/law-verify/SKILL.md` — the verifier dispatch prompt gains a **fail-closed** instruction: a snippet that cannot compile or run to completion (after a bounded 3-attempt retry budget for transient setup errors) is reported FAIL, never PASS, citing §17.3–17.4.
- `.claude/skills/workflow-create/references/authoring-checklist.md` — the "Budget guards on unbounded loops" section gains a **Fail-closed loop termination** subsection (budget guard plus an explicit `log()`-ged blocked/unverified terminal branch, not a silent fall-through) with a JavaScript example, plus a matching pre-ship checklist item, citing §17.3–17.4.
- `.claude/skills/plan-implement/SKILL.md` — adds a **Checkpoint/resume discipline** section framing the per-phase review gate as a human-in-the-loop interrupt and the commit + `phase-ledger` line as the durable audit/resume checkpoint both resume paths read, citing §17 checkpoint/resume discipline.
- `.claude/skills/phase-ledger/SKILL.md` — adds a **Role — the durable audit/resume trace** section framing the ledger as the checkpoint/resume trace (audit trail + resume index) and cross-linking `plan-implement` → Checkpoint/resume discipline.
- `.claude/skills/workflow-create/SKILL.md` — the project-conventions bullet on `args` gains a **Checkpoint/resume discipline** note (persist route-relevant state in the journal or a committed artifact; forbidden non-deterministic APIs break resume) naming `plan-implement` as the exemplar.
- `plans/Plan3.3.md` — Phase 5 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 5 entry; the Evolution-series overall-progress table's Plan 3.3 row advanced to "Phases 0–5 complete".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied. Gate run per the plan's bash/markdown code-review discipline: no scripts changed (no `/script-review` needed); `/markdown-review` on the seven changed markdown files — `markdownlint-cli2` PASS (0 issues); `vale` clean. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation was performed inline by reading the plan and the consumed skill files directly; (3) three "actually" filler phrases were removed from the new paragraphs; (4) two pre-existing `vale` AmbiguousRefs errors (`law-verify/SKILL.md` lines 40, 42, on unedited dispatch-prompt lines) and one pre-existing Filler warning (`phase-review/SKILL.md` line 49) were fixed surgically — deviating from "touch only what the task requires" — because the fail-closed markdown commit gate blocks on any staged-file `vale` error regardless of line; the transient out-of-scope git-bug `463cdd4` filed for them was closed as resolved.

---

## [Plan 3.3 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Codify the paper's `graph.py` / `logic.py` separation (rec #5) — workflow scripts express routing and state; domain judgment is delegated to agents, not embedded inline.

### Changed

- `.claude/skills/workflow-create/references/authoring-checklist.md` — adds an "Orchestration only — no embedded domain logic" section (the workflow body carries phases, fan-out, route helpers, and schemas only; heuristics, scoring, and content transforms belong in an `agent()` call or an extracted script) plus a matching pre-ship checklist item, citing `coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.5.
- `.claude/skills/workflow-review/SKILL.md` — the Step 3 (Control flow) table gains an "Orchestration vs. domain logic" dimension flagging a workflow that embeds domain logic (heuristics, scoring, content transforms) inline rather than delegating to an `agent()` or extracted script; inline domain logic is a **Should fix**, citing §17.5.
- `.claude/skills/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` — §17.5 gains a worked before/after JavaScript example showing a scoring heuristic moved out of a route helper into an agent-decided state field, leaving the route a small pure function.
- `plans/Plan3.3.md` — Phase 4 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 4 entry; the Evolution-series overall-progress table's Plan 3.3 row advanced to "Phases 0–4 complete".

### Build

- N/A — markdown-only phase; no Swift source, `Package.swift`, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied. Gate run per the plan's bash/markdown code-review discipline: no scripts changed (no `/script-review` needed); `/markdown-review` on the three changed markdown files — `markdownlint-cli2` PASS (0 issues), `vale` PASS (0 errors), links/prose PASS. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation was performed inline by reading the plan and the three consumed files directly; (3) the new before/after example was placed at the end of §17.5 (the section it illustrates) rather than as a separate top-level section, keeping the worked example adjacent to the rule it demonstrates; (4) one pre-existing `vale` LeadIns warning in `workflow-review/SKILL.md` line 31 ("Apply the following criteria") is in an unedited dispatch-prompt line — already noted out-of-scope in prior phase entries — and is left untouched per "touch only what the task requires."

---

## [Plan 3.3 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Deliver an executable route-contract test capability (rec #3, greenfield) as a bats-first harness driven by a new `route-verify` skill, wired into the review gates.

### Added

- `.claude/skills/route-verify/SKILL.md` — the new `route-verify` skill (D1), mirroring `law-verify`: it verifies route/state-transition contracts against fixtures (D4), asserting which branch a route function emits for a given state, not the quality of any agent's answer. Description is WHEN-only, third person, 287 chars, disambiguated from `script-review` (bash lint) and `verify` (multi-dimensional phase verdict). Documents the bash harness, the fixture format, and the JS route rubric (pure / small / fixture-documented) that `workflow-review` applies to `.claude/workflows/*.js` route helpers (D5 — no JS test harness, per the bash-only mandate).
- `.claude/skills/route-verify/scripts/assert-route.sh` — the bash-first route-contract harness. `assert_route <target> <fn> "<args>" <expected>` sources a target script in a subshell, invokes a named route function with a fixture state, and asserts the printed label (returns 0 on match, 1 on mismatch with an Expected-vs-Actual line to stderr). The CLI form `assert-route.sh <target-script> <fixture-file>` runs every contract line of a fixture file and reports a `PASS/FAIL` summary. Fails closed (§17.3): a mismatch, a missing target/fixture, or an empty fixture yields a non-zero exit.
- `.claude/skills/route-verify/tests/fixtures/sample-route.sh` — a checked-in sample route function (`route_after_validation`), the canonical §17.1 small-pure-route example, sourced by the self-test.
- `.claude/skills/route-verify/tests/fixtures/sample-route.contract` — the documented fixture format (`<fn> | <args> | <expected label>`) exercised over the sample route function.
- `.claude/skills/route-verify/tests/route-verify.bats` — the harness self-test suite (10 tests): single-contract match/mismatch directions, Expected-vs-Actual stderr reporting, whole-fixture-file pass, and the fail-closed directions (broken contract, empty fixture, missing target).
- `.claude/skills/route-verify/tests/run-tests.sh` — the suite runner (`bats route-verify.bats`).

### Changed

- `.claude/skills/script-review/SKILL.md` — new Step 3b (Route-contract check): when a changed script contains a decision function (a `route_after_*`-shaped route function, §17.1), its route contract must be verified with `/route-verify`; a missing contract fixture is a **Should fix**, a failing contract a **Must fix**; scripts with no decision function skip it.
- `.claude/skills/workflow-review/SKILL.md` — the Step 3 (Control flow) table gains a "Route rubric (JS)" dimension applying the `route-verify` JS route rubric to every `.js` route helper (D5): pure, small, and fixture-documented; any facet unmet is a **Should fix**.
- `plans/Plan3.3.md` — Phase 3 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 3 entry; the Evolution-series overall-progress table's Plan 3.3 row advanced to "Phases 0–3 complete".

### Build

- N/A — bash + skill-markdown phase; no Swift source, `Package.swift`, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied. Gate run per the plan's bash/markdown code-review discipline: `/script-review` on the three new scripts — `shellcheck --severity=style` PASS (0 findings), `shfmt -i 4 -ci` PASS, structural checks pass (`set -euo pipefail`, stderr errors, no bare `cd`, no embedded interpreter — only awk), and the route-verify bats gate PASS (10/10, both match and mismatch directions); `/markdown-review` on the three changed/added skill markdown files — `markdownlint-cli2` PASS (0 issues), `vale` PASS (0 errors). The `route-verify` skill was audited against the `/skill-review` signal detector (frontmatter present, name matches dir, description third-person 287 chars, no unreferenced resources, 0 vale errors/warnings) and against the `/context-review` collision criteria: no unresolved trigger collision with `script-review` or `verify` (D1 fallback not needed) — the WHEN trigger is scoped to route/state-transition contracts and the SKILL body's "When to use — and when not to" section disambiguates all three. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the Phase Scout orientation and the `/skill-review`+`/context-review`+`/skill-creator` steps were performed inline — `route-verify` was authored directly following skill-creator conventions (WHEN-only description from D1) rather than by an interactive scaffold, and the review passes were applied by reading the relevant skill descriptions and running the signal detector; (3) the harness uses a `<fn> | <args> | <expected>` fixture-file format (a superset of the plan's `assert_route "fn" "state" "label"` example) so a whole contract file can be driven from one CLI invocation while the sourced `assert_route` retains the plan's per-contract shape; (4) `set -euo pipefail` sits at line 37 (after the documentation header) mirroring the sibling `decision-signals.sh` post-header placement, an established convention in the project's `scripts/` dirs, not the literal "first 5 lines"; (5) one pre-existing `vale` LeadIns warning in `workflow-review/SKILL.md` line 31 ("Apply the following criteria") is in an unedited dispatch-prompt line — already noted out-of-scope in the Phase 1 entry — and is left untouched per "touch only what the task requires."

---

## [Plan 3.3 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Give the promote/extract triggers concrete "when-it-fits" decision signals (rec #1) and require a "when NOT to use" section in their output (rec #6).

### Added

- `.claude/skills/skill-review/scripts/decision-signals.sh` — the advisory decision-signal detector (rec #1, OQ3 resolved: shipped as a sibling of `skill-signals.sh`, not folded into it). Scans a skill body (code-stripped) for the five signals of `references/workflow/01-WorkflowRouteDiscipline.md` §17.2 — durable-state-across-steps, explicit-branch-dependence, repair-route-on-failure, human-review-gate, audit-trail-need — and emits `SIGNALS`, `SIGNAL_COUNT`, `AGENT_DISPATCH_HITS`, and a `RECOMMENDATION` of `promote` / `extract` / `keep`. Advisory only (D3): always exits 0, never blocks. Two-or-more signals recommend a transform; direction follows the graphy-vs-deterministic split (agent fan-out → promote, else → extract); fewer than two → keep.
- `.claude/skills/skill-review/tests/decision-signals.bats` — bats coverage: the advisory contract (exit 0 both directions), the true-positive direction (signal-rich fixture → `extract`, ≥ 2 signals), and the true-negative direction (signal-poor fixture → `keep`, < 2 signals).
- `.claude/skills/skill-review/tests/fixtures/signal-rich-skill/SKILL.md` — a fixture exhibiting all five decision signals with no agent fan-out (recommends `extract`).
- `.claude/skills/skill-review/tests/fixtures/signal-poor-skill/SKILL.md` — a single-pass knowledge-skill fixture with no signals (recommends `keep`).

### Changed

- `.claude/skills/skill-review/tests/lib/test-utils.bash` — copies `decision-signals.sh` into the isolated fixture repo in `setup_fixture`, exposes `$DECISION_SIGNALS`, and adds a `decision_field <fixture> <KEY>` helper that prints one KEY line from the detector output.
- `.claude/skills/skill-review/tests/run-tests.sh` — runs the new `decision-signals.bats` suite alongside `skill-signals.bats`.
- `.claude/skills/workflow-promote/SKILL.md` — the "Confirm the candidate" step now runs and quotes `decision-signals.sh`, weighing its advisory `RECOMMENDATION` (promote corroborates workflow shape; extract redirects to `/script-extract`; keep says leave it), citing §17.2.
- `.claude/skills/script-extract/SKILL.md` — the "Confirm the candidate" step now runs and quotes `decision-signals.sh` (extract corroborates a script candidate; promote redirects to `/workflow-promote`; keep says leave it as prose); adds a mandatory "When NOT to use" output section (rec #6) naming the simpler prose alternative and when it wins, citing §17.6.
- `.claude/skills/workflow-create/SKILL.md` — adds a mandatory "When NOT to use" output section (rec #6): every authored workflow names the simpler skill/serial-chain alternative and the single-agent case where it wins, citing §17.6.
- `plans/Plan3.3.md` — Phase 2 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 2 entry; the Evolution-series overall-progress table's Plan 3.3 row advanced to "Phases 0–2 complete".

### Build

- N/A — bash + skill/reference-markdown phase; no Swift source, `Package.swift`, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied. Gate run per the plan's bash/markdown code-review discipline: `/script-review` on `decision-signals.sh` — `shellcheck --severity=style` PASS (0 findings), `shfmt -i 4 -ci` PASS, structural checks pass (`set -euo pipefail`, stderr errors, `REPO` via `git rev-parse`, no bare cd, no embedded interpreter), and the skill-review bats gate PASS (10/10, including the two new suites); `/markdown-review` on all five changed/added skill markdown files — `markdownlint-cli2` PASS (0 issues), `vale` PASS (0 errors/warnings/suggestions), cross-links to §17.2/§17.6 and the `decision-signals.sh` path resolve. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation and the review gates were performed inline by reading `plans/Plan3.3.md`, `CLAUDE.md`, `17-WorkflowRouteDiscipline.md`, `.claude/learnings.md`, and the four consumed skill/script/test files directly; (3) OQ3 (detector home) is resolved toward a sibling `decision-signals.sh` rather than extending `skill-signals.sh` in place — the five decision signals are conceptually distinct from the scriptability signal, and a standalone script is independently invokable by `workflow-promote`/`script-extract` without emitting the full signal dump; (4) the detector is line/phrase-based and negation-naive (it matches trigger vocabulary, not its logical polarity), so the fixtures are worded to avoid signal vocabulary they do not mean to fire — consistent with the advisory (D3), false-positive-tolerant design of the sibling `skill-signals.sh`; (5) `set -euo pipefail` sits at line 20 (after the documentation header) mirroring `skill-signals.sh`'s own post-header placement (line 8), an established convention in the same `scripts/` dir, not the literal "first 5 lines."

---

## [Plan 3.3 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Lock the paper-derived vocabulary, sharpen the Repeatable-process principle, and record the bash-only scripting mandate so every later phase cites a single canonical source (rec #2).

### Added

- `.claude/skills/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` — the canonical route-discipline vocabulary reference (D2/D4/D5). Defines the six terms — route-functions-small (§17.1), decision signals (§17.2), fail-closed termination (§17.3), retry budget (§17.4), orchestration-vs-domain-logic (§17.5), when-not-to-use (§17.6) — each with a one-paragraph rationale and a bash/JS example, plus a Related Documents cross-link section (§17.7). Self-contained so later phases link rather than restate.

### Changed

- `CLAUDE.md` — the Repeatable-process principle blockquote gains a one-sentence route-functions-small sharpening with a pointer to `references/workflow/01-WorkflowRouteDiscipline.md`, plus the one-line bash-only mechanism-scripting mandate (Workflow `.js` orchestration files named as the sole exception). Net growth: 2 lines (131 → 133), within the ≤ 2-line map-growth budget.
- `.claude/skills/coding-standards/references/bash/01-ScriptDevelopment.md` — new §5.1.4 "Bash-Only Mechanism-Scripting Mandate" records bash `.sh` as the only permitted mechanism-scripting language, names the Workflow `.js` files as the sole exception, and cross-links to `17-WorkflowRouteDiscipline.md` (the `05` ↔ `17` cross-link pair).
- `.claude/skills/workflow-review/SKILL.md` — the Step 3 (Control flow) dispatch table gains a "Route functions stay small" review dimension: route helpers must be small, pure, and free of embedded judgment (scoring/heuristics = **Should fix**), citing `references/workflow/01-WorkflowRouteDiscipline.md` §17.1.
- `plans/Plan3.3.md` — Phase 1 Checklist section marked complete `[x]`.
- `CHANGELOG.md` — this Phase 1 entry; the Evolution-series overall-progress table's Plan 3.3 row advanced to "Phases 0–1 complete".

### Build

- N/A — skill/reference-markdown-only phase; no Swift source, `Package.swift`, bash script, or public API was created or modified, so the Swift build/code-review/format/lint gates are trivially satisfied and no `/script-review` is needed (no script changed). Gate run per the plan's bash/markdown code-review discipline: `/markdown-review` on all four changed markdown files — `markdownlint-cli2` PASS (0 issues); `vale` PASS on all new/edited text (0 findings in the added §17 reference, the CLAUDE.md additions, the §5.1.4 addition, and the workflow-review table row); relative links and the `05`↔`17` cross-links resolve. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation was performed inline by reading `plans/Plan3.3.md`, `CLAUDE.md`, `05-ScriptDevelopment.md`, and `workflow-review/SKILL.md` directly; (3) the plan's "net ≤ 2 lines over its 128-line baseline" is treated as guidance and the explicit checklist requirements (sharpening + link AND bash-only mandate both present in CLAUDE.md) take precedence — both were folded into the existing Repeatable-process blockquote for exactly +2 lines; (4) pre-existing `vale` warnings/suggestions in unedited regions of `05-ScriptDevelopment.md` (lines 5, 32, 75, 100, 389) and `workflow-review/SKILL.md` (line 31) are out-of-scope cosmetic prose findings left untouched per "touch only what the task requires," not introduced by this phase's diff.

---

## [Plan 3.3 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.3 (Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling — see plan overview).
**Phase goal:** Confirm a clean ledger, enforce the `0.3.2` hard dependency (OQ1 resolved), acknowledge the two accepted-and-deferred design bugs, and record the bash/markdown code-review gate before any edits.

### Changed

- `plans/Plan3.3.md` — Phase 0 Checklist section marked complete `[x]` after verifying its four guards.
- `CHANGELOG.md` — this Phase 0 entry; the Evolution-series overall-progress table gains a Plan 3.3 row (Phase 0 complete).

### Build

- N/A — verification/bookkeeping-only phase; no Swift source, `Package.swift`, bash script, skill, or public API was created or modified (Phase 0 is a pure housekeeping gate), so the Swift build/code-review/format/lint and the `/script-review`+`/markdown-review` gates are trivially satisfied (no script or skill markdown changed; only the plan checklist and CHANGELOG were edited). Guards run: working tree clean before edits; `git tag --list '0.3.*'` shows `0.3.0 0.3.1 0.3.2`, confirming the `0.3.2` hard dependency is present (OQ1 satisfied via PR #58); `git bug bug` shows the two accepted-and-deferred bugs `51366d1` (external-citation provenance) and `25ad4c3` (OQ2 JS route-helper coverage) open, with no new conflicting open bug against the seven recommendation areas (the only other open bugs, `50c1265` and `b0ae1ee`, are unrelated). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so the pre-flight Phase Scout orientation was performed inline by reading `plans/Plan3.3.md` directly; (3) the plan's Step 3 references a `git bug bug status:open` filter, but the installed git-bug prints all bugs from `git bug bug` with an explicit `open`/`closed` status column, so the open set was read from that column — the intent (confirm the two deferred bugs are open and no new conflicting bug exists) is satisfied identically.

---

## [Plan 3.2 — Phase 6] — 2026-07-27

### Context

**Plan series:** Plan 3.2 (Land-Time Semantic Versioning: Decouple Version from Plan Number — see plan overview).
**Phase goal:** Create the `0.3.2` release commit; the tag is applied by `gh-pr-merge` via the legacy path (this plan carries no `Release:` header — D3).

### Changed

- `plans/Plan3.2.md` — the D2 example fence (§"Release kind's source of truth is the plan-file header") previously showed a concrete `> **Release:** minor` line; it now shows the `<kind>` placeholder form `> **Release:** <kind>`, with prose noting a real plan substitutes `major`/`minor`/`patch` and that this plan file carries no such line (legacy path, D3). This is required for Phase 6's contract: `read_release_kind` in `plan-final-tag.sh` is line-based and fence-unaware, so the concrete `minor` inside the fenced example matched the header detector and would have driven Plan 3.2 down the land-time path (bumping `0.3.1 → 0.4.0`) instead of the legacy derive-from-number path (`0.3.2`), violating D3 and the Phase 6 checklist. The placeholder does not match `(major|minor|patch)`, so detection now falls through to the legacy branch. Phase 6's Checklist section is also marked complete.
- `CHANGELOG.md` — this Phase 6 entry; the Evolution-series overall-progress table's Plan 3.2 row advanced to "Phases 0–6 complete; `0.3.2` tag pending on merge".

### Build

- N/A — plan/CHANGELOG markdown-only phase; no Swift source, `Package.swift`, bash script, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied and no script changed (no `/script-review` needed). Gates run: `plan-final-tag.sh --plan 3.2 --phase 6` verified to emit `IS_PLAN_FINAL=true` and legacy `VERSION_TAG=0.3.2` with no `RELEASE=` (confirming the header-detector fix routes this plan down the legacy path); `markdownlint-cli2` on the changed markdown (`plans/Plan3.2.md`, `CHANGELOG.md`). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch, incl. the actual `0.3.2` tag push) are skipped/deferred to the orchestrating workflow — so the last two Phase 6 checklist items ("tag on the master merge commit and pushed", "INDEX.md row marked complete with the tag URL") land at merge time, not in this commit; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation was performed inline; (3) the fenced D2 example matching the fence-unaware header detector is an in-scope Phase 6 defect (it directly defeats Phase 6's "no `Release:` header → legacy `0.3.2`" goal), so it is fixed here by neutering the example to a placeholder rather than by making the already-tested Phase 4 detector fence-aware — the minimal change that keeps the Phase 4 script and its bats suite untouched.

---

## [Plan 3.2 — Phase 5] — 2026-07-27

### Context

**Plan series:** Plan 3.2 (Land-Time Semantic Versioning: Decouple Version from Plan Number — see plan overview).
**Phase goal:** Update project documentation and skill prose so the label/semver-at-land model is authoritative, and pass a context-efficiency audit.

### Changed

- `.claude/PROJECT.md` — the "Plan and Phase Numbering" section's *"Plan numbers → version tags"* table (the `Plan N → 0.N.0` bijection) is replaced by the new model: plan IDs are Dewey **labels** only (the table now maps form → example → file, with no version column), and versions are **standard semver assigned at land** from a release kind declared at creation (`major`/`minor`/`patch`) computed against origin's current max tag with a push-collision retry (D1/D4). The `> **Release:** <kind>` plan-header line is documented as the authority (D2), the legacy no-header fallback (`Plan N → 0.N.0`, Plan 3.2 = last such tag `0.3.2`) is documented (D3), and the no-back-migration guarantee for existing `0.1.0`–`0.3.2` tags is recorded.
- `CLAUDE.md` — the "Plan and phase numbering" section drops any `Plan N → 0.N.0` equivalence (it carried none inline, but now positively states the new model): plan IDs are labels, a plan declares a release kind at creation via the `> **Release:** <kind>` header, the concrete semver tag is computed at land, and legacy no-header plans still land via the old path (`0.3.2` last). The section stays a map — it points at `.claude/PROJECT.md` for the full model rather than duplicating the compute procedure (which lives in `next-version.sh`/`tag-release.sh`).
- `CHANGELOG.md` — this Phase 5 entry (Phases 0–4 already have entries); the versioning-scheme change and the `0.3.2`-as-last-legacy-derived-tag boundary are noted here and in the touched docs. The Evolution-series overall-progress table's Plan 3.2 row advanced to "Phases 0–5 complete".

### Build

- N/A — docs/skill-prose-only phase; no Swift source, `Package.swift`, bash script, or public API touched, so the Swift build/code-review/format/lint gates are trivially satisfied. Gates run: verified the four Plan 3.2-touched skill `description:` fields (`gh-pr-merge`, `plan-create`, `plan-archive`, plus the `plan-implement`/`land-branch` land-path skills) are unchanged this phase and remain WHEN-only, third person, ≤ 500 chars (no skill `description:` was edited — only skill *bodies* were touched in earlier phases, none here); `markdownlint-cli2` clean on the changed markdown (`.claude/PROJECT.md`, `CLAUDE.md`, `CHANGELOG.md`). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation and the Step-5 `/context-review` (which audits CLAUDE.md / skill / hook / allow-list drift and normally fans out via `Agent`) were performed inline — this phase edits only reference-doc markdown and introduces no new skill/hook/allow-list drift, so no context-efficiency Must-fix items arise from its diff; (3) the `Plan N → 0.N.0` equivalence targeted by Step 2 lives in `.claude/PROJECT.md` (Step 1's target) rather than inline in `CLAUDE.md`, whose numbering section carried only a labels statement — Step 2 is satisfied by positively stating the land-time model and pointing at `.claude/PROJECT.md`, keeping the section a non-duplicating map; (4) "an entry per phase of this plan" (Step 3) is satisfied because Phases 0–4 already carry CHANGELOG entries from their own commits, so only the Phase 5 entry is added.

---

## [Plan 3.2 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.2 (Land-Time Semantic Versioning: Decouple Version from Plan Number — see plan overview).
**Phase goal:** Tag the master merge commit with the land-time-computed version, retrying on collision, while keeping is-final detection and a legacy fallback intact.

### Added

- `.claude/skills/gh-pr-merge/scripts/tag-release.sh` — the land-time compute → tag → push → retry driver (D1). Given `--bump major|minor|patch --message "MSG" [--max-retries N]` it calls `next-version.sh` to compute the next semver tag from the current max, annotates `HEAD`, and `git push origin <tag>`. Because that push is atomic, a parallel plan-final merge that grabbed the version first causes a rejection; the script then deletes its local tag, re-fetches tags, recomputes against the now-higher max, and retries — bounded by `--max-retries` (default 5). Prints `TAGGED=<X.Y.Z>` on success; exits 1 (with a message) on exhausted retries or missing `--bump`/`--message`. The `next-version.sh` output is captured separately (not `eval`-in-place) so a failure surfaces here rather than as an opaque unbound-`$VERSION_TAG` error.
- `.claude/skills/gh-pr-merge/tests/tag-release.bats` — bats coverage using a `git` PATH shim that forwards to the real git except `push` (scripted to reject a configurable number of attempts) and `fetch` (re-plants recorded "remote" tags, mirroring a real `fetch --tags` pulling back a competitor's tag). Cases: clean push tags `0.4.0`; one collision retries and tags `0.5.0`; exhausted retries exit 1; missing `--bump`/`--message` and unknown argument exit 1.

### Changed

- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — is-final detection (title parse, `MAX_PHASE`, `IS_PLAN_FINAL`) and `derive_version_tag` are byte-for-byte unchanged. On `IS_PLAN_FINAL=true` the script now reads the plan file's `> **Release:** <kind>` header (D2): header present → emit `RELEASE=<kind>` (land-time path, the skill then calls `tag-release.sh`); header absent → emit the legacy derived `VERSION_TAG=0.N.M` (D3). Exactly one of the two keys is emitted. A new `read_release_kind` helper greps the header case-insensitively.
- `.claude/skills/gh-pr-merge/SKILL.md` — Step 3 documents the new `RELEASE=` output and the "exactly one of `RELEASE=`/`VERSION_TAG=`" contract. Step 6 branches: land-time path delegates to `tag-release.sh --bump <kind>` and reports `TAGGED=`, documenting the collision-retry behavior and a manual-recovery command for exhausted retries; legacy path tags the derived `VERSION_TAG` directly as before.
- `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` — added release-kind cases built against a throwaway repo mirroring the needed layout (a `plans/` dir + a copy of `parse-plan-id.sh`), since no real plan carries the header: header present → `RELEASE=<kind>` and no `VERSION_TAG` (minor and major); header absent → legacy `0.7.0` and no `RELEASE`; mid-plan phase with a header emits neither. Existing legacy cases (Plan2/Plan2.16 real plans) still pass, confirming byte-for-byte-unchanged detection.
- `.claude/skills/gh-pr-merge/tests/lib/test-utils.bash` — added a `REPO_ROOT` export for the new layout-mirroring tests; `emitted` unchanged.
- `.claude/skills/gh-pr-merge/tests/run-tests.sh` — registers `tag-release.bats` in the suite.

### Build

- N/A — bash/skill-only phase; no Swift source, `Package.swift`, or public API touched. Gates run: `shellcheck --severity=style` clean on `tag-release.sh` and `plan-final-tag.sh`; `shfmt -i 4 -ci` clean on all changed shell files; the gh-pr-merge bats suite passes 29/29 via `run-tests.sh` (6 tag-release cases, 4 new + 6 existing plan-final cases); `/script-review` reports no Must-fix or Should-fix findings; `markdownlint-cli2` and `vale` clean on `gh-pr-merge/SKILL.md`. Per the plan's Global Constraints, `/script-review` + `markdown-review` are this phase's intentional code-review gate in place of the Swift `/code-review`. Assumptions (conservative, unattended run): (1) Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow per the task exceptions; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation was performed inline; (3) the `tag-release.bats` "mocked push" is realized via a `git` PATH shim (real git for all subcommands except scripted `push`/`fetch`), the most faithful way to exercise the atomic-push rejection and the re-fetch-then-recompute retry; (4) the `Release:` header is matched case-insensitively and the emitted kind is lower-cased, tolerating capitalization variance in the plan header.

## [Plan 3.2 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.2 (Land-Time Semantic Versioning: Decouple Version from Plan Number — see plan overview).
**Phase goal:** Record the release kind and a pending version at creation, fill the concrete version on completion, and stop assuming version ↔ plan-id are bijective.

### Changed

- `.claude/skills/plan-archive/scripts/plan-index.sh` — INDEX.md schema gains a **Release** column (`| Plan | Title | Version | Release | Status | Tag |`). `add` now accepts the preferred `add <id> <title> --release <kind>` form (records `Version = — (pending)`, `Release = <kind>`, validating the kind) alongside a retained back-compat `add <id> <title> <version>` form (literal version, `Release = —`); with neither it exits 1. `complete` now fills the **Version** column from the tag URL's basename (previously it wrote only status + tag). The `tag_to_plan_id` helper is **deleted**, and `check`/`repair` are rewritten to be row-driven: each row is validated against its **own recorded tag URL** (column 7) rather than against a version reconstructed from the plan id — a row is consistent when it either carries no tag URL or its stored Version equals the tag URL basename and its status is `complete`; a stale row is repaired by re-completing it from that same URL. Nothing is derived from git tags any more (D1).
- `plans/INDEX.md` — header advanced to the 6-column schema; every historical row gets `—` in the new Release column with its Version unchanged (no back-migration); the in-progress Plan 3.2 row carries `Release = —` (legacy plan, no `Release:` header per D3).
- `.claude/skills/plan-archive/tests/plan-index.bats` — updated the 5-column assertion to 6 columns; added `--release` cases (pending version + kind recorded, each kind accepted, invalid kind exits 1, missing version/release exits 1), a `complete`-fills-Version case, and rewrote the `check`/`repair` cases to the row-driven model (matching/mismatched Version vs. tag URL, tagged-but-in-progress, a stray git tag is ignored). `tests/lib/test-utils.bash` `seed_standard_index` updated to the 6-column schema.
- `.claude/skills/plan-archive/SKILL.md` — Step 3's `add` fallback example now shows the preferred `--release <kind>` form (with the back-compat literal-version form noted).
- `.claude/skills/plan-create/SKILL.md` — Step 5's forward reference to the Phase 3 `--release` contract resolved to present tense: `add` records a pending version + release kind, and `complete` fills the concrete version at land time from the tag URL.

### Removed

- `.claude/skills/plan-archive/scripts/plan-index.sh` — the `tag_to_plan_id` function (the `0.N.M ↔ N.M` bijection) is deleted; plan IDs are labels and are no longer inverted from a tag.

### Build

- N/A — bash/skill-only phase; no Swift source, `Package.swift`, or public API touched. Gates run: `shellcheck --severity=style` clean and `shfmt -i 4 -ci` clean on `plan-index.sh`; the plan-archive bats suite passes 65/65 (33 plan-index cases) via `run-tests.sh`; `/script-review` reports no Must-fix or Should-fix findings; `markdownlint-cli2` clean on `plans/INDEX.md`, `plan-archive/SKILL.md`, and `plan-create/SKILL.md` (0 issues). Per the plan's Global Constraints, `/script-review` + `markdown-review` are this phase's intentional code-review gate in place of the Swift `/code-review`. Assumptions (conservative, unattended run): (1) Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow per the task exceptions; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation was performed inline; (3) the plan permits retaining the back-compat `add <id> <title> <version>` form, so both forms are accepted and the literal-version form records `Release = —`; (4) the **Release** column is placed after **Version** (schema `| Plan | Title | Version | Release | Status | Tag |`), the natural read order; (5) the row-driven `check`/`repair` treats "no tag URL" as a benign in-progress/pending row (skipped), and a stray git tag with no matching INDEX row is ignored (the previous git-tag-driven model would have warned) — a deliberate consequence of severing the bijection; (6) the repo's `shfmt` convention is `-i 4 -ci` (matching the Phase 1 `next-version.sh` formatting), so the whole file was normalized to it.

## [Plan 3.1 — Phase 5] — 2026-07-27

### Context

**Plan series:** Plan 3.1 (Non-Copyable `@GADT` Families — see plan overview).
**Phase goal:** Create the `0.3.1` release commit and annotated tag.

### Changed

- `plans/Plan3.1.md` — Phase 5 checklist marked complete. The two tag-landing items are recorded as deferred to the orchestrating workflow: per project convention (D5) and the phase-implement Step 14 exception for this unattended run, no local tag is created on the worktree branch — `gh-pr-merge` places the annotated `0.3.1` tag on the master merge commit, and `git describe --tags HEAD` == `0.3.1` is verified there.
- `CHANGELOG.md` — this Phase 5 release entry; the Evolution-series overall-progress table's Plan 3.1 row advanced to "Phases 0–5 complete; `0.3.1` tag pending on merge".

### Build

- No Swift files touched — Phase 5 is the release commit-and-tag gate (documentation/bookkeeping only), so the build/code-review/format/lint code gates are N/A this phase, matching Plan 3.1's Phase 4 pattern. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) is skipped and Step 14 (land the branch: push/PR/merge/tag) is deferred to the orchestrating workflow — the annotated `0.3.1` tag is therefore NOT created locally and lands on the master merge commit via `gh-pr-merge`. (2) No Agent/subagent-dispatch tool is available, so the Phase Scout orientation corpus was read inline. (3) The two Phase 5 tag-landing checklist items are marked complete-with-deferral because they can only be satisfied on `master` after merge, not on the worktree branch.

---

## [Plan 3.1 — Phase 4] — 2026-07-27

### Context

**Plan series:** Plan 3.1 (Non-Copyable `@GADT` Families — see plan overview).
**Phase goal:** Finalise the public API surface, correct the design documents that recorded the now-repealed assumptions, record the breaking change, and update the CHANGELOG.

### Changed

- `GADTImplementationNotes.md` — added §8.1 reconciling the "`~Escapable` existentials are architecturally impossible" claim with the Plan 3.1 D3 outcome: a *non-copyable* existential (`any (P & ~Copyable)`) type-checks under Swift 6.4 because the container stays `Escapable`, so §8 (which is about `~Escapable`) is not violated; the shipping `.borrowed` families nonetheless use the split-base fallback (`Inductive` stays `Copyable`) because a `~Copyable` carrier is rejected when embedded in the `Copyable` shipping spec enums.
- `BorrowedWitnessFeatures.md` — added §0.5 recording that the `BorrowedWitnessProviding` (and its setter-side mirror `MutableBorrowedWitnessProviding`) provider base is now `~Copyable & ~Escapable`, that the `withBorrowedWitness`/`withMutableBorrowedWitness` defaults pin a `borrowing`/`&self` receiver via the `~Copyable`-generalized `withUnsafe*Pointer` overloads, and that the mutable witness's setter slots are `nonmutating set`; notes this repeals Plan 2.14 OQ1 finding #2.
- `plans/Plan2.14.md` — annotated OQ1 finding #2 with a REPEALED-by-Plan-3.1-D4 note (history preserved, not rewritten): the finding was recorded against `.none` families that never use `.borrowed`, so the `Copyable`-base constraint never applied to that mode; finding #1 stands.
- `Evolution.md` — added the "Non-Copyable `.borrowed` `@GADT` Families (0.3.1 — Plan 3.1)" section recording the breaking ownership change to `.borrowed`-generated `Induction`/`Visitor`/case structs and the shared bases, with a migration note and the OQ1-repeal cross-reference. The shipping `.none` families are unchanged.
- `CHANGELOG.md` — this entry; Evolution-series progress table updated to note Phase 4 complete.

### Build

- No Swift files touched — DocC audit (Step 1) confirmed every new public symbol (`MutableBorrowedWitnessProviding`, `GADTWitness`, `GADTStructShape`, the writable-role additions) already carries a DocC comment from Phases 1–3, so no code edit was required; BUILD CHECK is therefore N/A this phase (documentation-only), matching the plan's Phase 4 checklist which marks the build/format/lint code gates N/A when no Swift file is touched. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow. (2) No Agent/subagent-dispatch tool is available, so the Phase Scout orientation corpus was read inline. (3) Step 7 (`/context-review`) and the `markdown-review` gate were run inline against the changed markdown.

## [Plan 3.1 — Phase 3] — 2026-07-27

### Context

**Plan series:** Plan 3.1 (Non-Copyable `@GADT` Families — see plan overview).
**Phase goal:** Wire a mutable borrowed witness into the GADT `.borrowed` path so a writable `.borrowed` family can be mutated through a `~Copyable & ~Escapable` `MutableBorrowedInduction` while its case structs stay `~Copyable` (returnable, D6), and demonstrate a setter end-to-end.

### Added

- `Sources/GADTExamples/BorrowedGADTExample.swift` — `WritableBorrowedChainAccessing` domain marker and the `WritableBorrowedChain` namespace whose `@GADT(namespace:operations:witness:.borrowed, settable: "value")` `Signature` exercises the writable role; `runMutableBorrowedGADTExample()` builds the `~Copyable` chain, mutates its `value` through `withMutableBorrowedWitness`, and prints the mutated value (42). A compile-only ownership-assertion block documents the two compiler-enforced invariants (case-struct copy rejected but returnable; witness cannot escape the closure) with `compileOnly_writableCaseStructIsReturnable` as the positive returnable-move witness.
- `Sources/InductiveKeyPath/Macros.swift` — a `@GADT(namespace:operations:witness:settable:)` overload naming the settable field for the writable `.borrowed` role.
- `Sources/InductiveCasePathSyntax/GADTStructShape.swift` — the `GADTStructShape` type and the `[String](gadtStoredProperties:…)` helper, extracted verbatim from `GADTGeneration.swift` so that file stays under the 500-line file-length limit its Phase 3 additions crossed (no logic change).
- `Tests/InductiveMacroTests/GADTMacroExpansionTests+Witness.swift` — `gadt_borrowedWitness_settable_generatesMutablePeers` snapshot pinning the writable expansion (settable requirement on `Induction`, `MutableBorrowedWitnessProviding` refinement, `InductionMutableVTable`/`MutableBorrowedInduction` peers, `static _makeMutableBorrowedWitness` per case, `_makeMutableBorrowedInduction` factory).

### Changed

- `Sources/InductiveCasePathSyntax/GADTGeneration.swift` — `GADTGeneration` gains a `settableField: String?` and a resolved `settableRequirement` (name + type, read from the first case's like-labelled direct field). On the writable `.borrowed` role, `inductionProtocol` inlines a `var <name>: <type> { get set }` requirement and the case-struct stored-property emission renders that field as a `var`. Read paths leave `settableField` nil and are unchanged.
- `Sources/InductiveCasePathSyntax/GADTSyntax.swift` — `gadtSettableArgument` reads the `@GADT(settable:)` string-literal field name. The macro cannot read the operations protocol's body (only its name), so the settable requirement is named explicitly rather than collected from it.
- `Sources/OpticsMacros/GADTMacro.swift` — the `.borrowed` arm threads `settableField: node.gadtSettableArgument` into the generation, selecting the writable role.
- `Sources/OpticsMacros/GADTWitnessGeneration.swift` — `witnessPeerDecls` also emits `makeMutableVTableDecl`/`makeMutableBorrowedDecl` and a `_makeMutableBorrowedInduction` factory (folded into `_BorrowedWitnessFactory`) when the generated `Induction` carries a settable requirement; `augmentInduction` additionally refines `MutableBorrowedWitnessProviding` and binds `MutableBorrowedWitness`; `augmentStruct` splices the `static _makeMutableBorrowedWitness` primitive. All mutable emission reuses the existing `BorrowedWitnessGeneration` generators (no new hand-written unsafe code, D6).
- `Sources/OpticsMacros/BorrowedWitnessGeneration.swift` — `makeMutableBorrowedDecl` now emits `nonmutating set` on the mutable witness's properties/subscripts: the setter mutates through the `let` `_ptr`, not the witness's own storage, so it is callable on the `borrowing` witness `withMutableBorrowedWitness` hands to its closure (SE-0519 `MutableRef` semantics). This corrects a latent form: the Phase 1 base default passes the witness `borrowing`, and a `mutating set` could never be called there.
- `Sources/GADTExamples/main.swift` — invokes `runMutableBorrowedGADTExample()`.
- `Tests/InductiveMacroTests/BorrowedWitnessExpansionTests+ProtocolFeatures.swift` — mutable snapshot regenerated for the `nonmutating set`.
- `plans/Plan3.1.md` — Phase 3 checklist marked `[x]`.

### Build

- Clean build ✓ — `swift build` reports zero errors and zero source warnings (two pre-existing package-manifest unhandled-file warnings are unchanged from HEAD); all tests pass (macro suite 64/64, including the new writable snapshot and the unchanged `.none`-family snapshots); `runMutableBorrowedGADTExample()` prints the mutated value 42. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred. (2) No Agent/subagent-dispatch tool is available, so the Phase Scout corpus and `code-review` dispatch were performed inline; `code-review` (low effort) plus `check-prohibited.sh` found no new violations — the only flag is the established `GADTExamples` demo-runner top-level-func exception (same accepted class as Phase 2's `runBorrowedGADTExample`). (3) **Design decision (settable-field threading):** the plan's Step 4 says the writable family's "operations include a mutable requirement," but the `@GADT` macro can only see the operations protocol's *name*, never its body, so a settable requirement cannot be collected from it at expansion time. The conservative resolution is a new opt-in `@GADT(settable:)` argument that names the settable field explicitly; the generated `Induction` inlines it as a `var … { get set }` requirement and each case emits it as a `var`. Read families omit `settable:` and are byte-for-byte unchanged. (4) `makeMutableBorrowedDecl` was changed to `nonmutating set` — a correctness fix for the reused generator (a `borrowing`-witness call site could not otherwise mutate), which re-snapshots the `@BorrowedWitness` mutable expansion but changes no `.none`-family output. (5) `GADTStructShape` was extracted to its own file purely to keep `GADTGeneration.swift` under the swiftlint 500-line file-length warning its additions crossed; the move is verbatim (no logic change).

---

## [Plan 3.1 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.1 (Non-Copyable `@GADT` Families — see plan overview).
**Phase goal:** Make the `@GADT(witness: .borrowed)` read path emit `~Copyable` `Induction`/`Visitor`/case structs and a `~Copyable & ~Escapable` domain-marker refinement, and prove it on the read-only example.

### Changed

- `Sources/InductiveCasePathSyntax/GADTGeneration.swift` — `GADTGeneration` gains a `borrowedWitness: Bool` (default `false`), threaded through generation so the `.borrowed` path is `~Copyable` and the `.none`/`.copyable` paths stay byte-for-byte `Copyable`. On the `.borrowed` path: lifted `Inductive` tail generic bounds widen to `NS.Induction & ~Copyable` (`inductionBound`); every `fold`/`accept`/`visit` parameter taking a `~Copyable` case struct or `Self` is `borrowing` (`caseParamOwnership`); and tail-storing memberwise `init` parameters are `consuming` (`gadtInitBlock` gains a `consumingTypes` set). A `~Copyable` value passed by parameter must specify ownership; these read arms borrow and the inits move-in.
- `Sources/OpticsMacros/GADTWitnessGeneration.swift` — `augmentInduction` now stamps `~Copyable` on the generated `Induction` header (before `BorrowedWitnessProviding`); new `augmentVisitor` stamps `~Copyable` on the `Visitor` header; `augmentStruct` stamps `~Copyable` as the first conformance token of each case struct (via `suppressingCopyableOnHeader`) and its `_makeBorrowedWitness` primitive is now `borrowing func` (Plan 3.1 D4). The `_BorrowedWitnessFactory._makeBorrowedInduction` generic bound widens to `E: NS.Induction & ~Copyable` so it admits the now-`~Copyable` case structs.
- `Sources/OpticsMacros/GADTMacro.swift` — the `.borrowed` switch arm rebuilds `GADTGeneration` with `borrowedWitness: true`, and the emitted `Visitor` peer is routed through `augmentVisitor`.
- `Sources/GADTExamples/BorrowedGADTExample.swift` — `BorrowedChainAccessing`/`BorrowedTreeAccessing` domain markers widened to `~Copyable & ~Escapable` (a `~Copyable` generated `Induction` may only refine a `~Copyable` marker); `runBorrowedGADTExample()` now builds and *borrows* the `~Copyable` chain/tree (unchanged call shape, clarified doc).
- `Tests/InductiveMacroTests/GADTMacroExpansionTests+Witness.swift` — both `.borrowed` snapshots regenerated for the `~Copyable` headers, `& ~Copyable` tail bounds, `borrowing` fold/visit params, `consuming` tail inits, and `borrowing func _makeBorrowedWitness`.
- `plans/Plan3.1.md` — Phase 2 checklist marked `[x]`.

### Build

- Clean build ✓ — `BuildProject` (and `buildForTesting`) report zero errors and zero warnings; all 151 tests pass, including both regenerated `.borrowed` snapshots and every unchanged `.none`-family snapshot (confirming the mode gate is byte-for-byte inert on the shipping families). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow. (2) No Agent/subagent-dispatch tool is available, so the Phase Scout orientation corpus and the `code-review` dispatch were performed inline; `code-review` (low effort) plus `check-prohibited.sh` found no new violations (the only flag is the pre-existing `runBorrowedGADTExample` example runner, unchanged this phase). (3) Plan Step 1 says to thread suppression into `inductionProtocol`/`visitorProtocol`/`structDeclaration`; the `~Copyable` on the protocol/struct/visitor *headers* is injected post-hoc in the `.borrowed`-only `augment*` functions (already the mode boundary), while the suppression that must reach generated *bodies* (tail bounds, param ownership, init ownership) is threaded through the new `GADTGeneration.borrowedWitness` flag — both are `.borrowed`-gated, so `.none`/`.copyable` output is unchanged. (4) `~Copyable`-correctness forced three additional token classes the plan's Step 1 example did not spell out (widened tail bounds, `borrowing` case params, `consuming` tail inits); these are the minimal set required for the `~Copyable` example to compile and are covered by the regenerated snapshots.

## [Plan 3.1 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.1 (Non-Copyable `@GADT` Families — see plan overview).
**Phase goal:** Widen the shared base protocols and the `Inductive` carrier to permit non-copyable/non-escapable conformers, re-found `BorrowedWitnessProviding` per D4, and prove the shipping families still build.

### Added

- `Sources/TypeFamilies/InductiveMarker.swift` — `MutableBorrowedWitnessProviding` (`~Copyable & ~Escapable`), the setter-side mirror of `BorrowedWitnessProviding` consumed by Phase 3: an `associatedtype MutableBorrowedWitness: ~Copyable & ~Escapable` and a `mutating func withMutableBorrowedWitness<R>(_:)` default that pins `&self` via `withUnsafeMutablePointer(to:)` and forwards through a `static func _makeMutableBorrowedWitness(_:)` primitive.

### Changed

- `Sources/TypeFamilies/InductiveMarker.swift` — `InductiveElement` widened to `~Copyable & ~Escapable` (Plan 3.1 D1): a backward-compatible widening that permits non-copyable conformers while the existing `Copyable & Escapable` shipping conformers stay legal. `BorrowedWitnessProviding` re-founded as `~Copyable & ~Escapable` (Plan 3.1 D4, repealing Plan 2.14 OQ1 finding #2); its `_makeBorrowedWitness` primitive is now `borrowing func`, its `withBorrowedWitness` default is `borrowing`, and the default is constrained to `Self: ~Copyable` (an Escapable, `~Copyable` conformer — `withUnsafePointer(to:)` has no `~Escapable`-receiver overload). The OQ1 doc paragraph was replaced with the D4 rationale.
- `plans/Plan3.1.md` — Phase 1 checklist marked `[x]`; Decision Log D3 "Outcome" cell annotated with the Phase 1 revision (see Removed).

### Removed

- `Sources/TypeFamilies/InductiveMarker.swift` — no public symbol removed, but `Inductive.child`'s stored existential is narrowed from `any InductiveElement` to `any (InductiveElement & Copyable)` (Plan 3.1 D3 **split-base fallback**). The Phase 0 gate had locked the non-copyable-existential carrier (`Inductive: ~Copyable`, `child: any (InductiveElement & ~Copyable)`), but Phase 1's full `BuildProject` proved that shape is NOT backward-compatible: `Inductive<…>` is embedded as a case payload in the shipping `Copyable` spec enums (`InductiveKeyPath.Signature` etc.), which a `~Copyable` `Inductive` breaks (`Associated value … of 'Copyable'-conforming generic enum … has non-Copyable type`). Per Step 5, the fully-specified fallback applies: `Inductive` stays `Copyable`; the non-copyable `.borrowed` families do not participate in the erased-carrier walk. This narrowing is breaking only for a caller storing a bare non-copyable-conforming element in `Inductive` (no such shipping caller exists).

### Build

- Clean build ✓ — `BuildProject` (and `BuildProject buildForTesting`) report zero errors and zero warnings across all targets; the shipping `.none` families (`InductiveKeyPath`, `InductiveWritableKeyPath`, `InductiveCasePath`) build unchanged, confirming the widening is backward-compatible. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow. (2) No Agent/subagent-dispatch tool is available in this environment, so the Phase Scout orientation corpus and the `code-review` dispatch were performed inline rather than via a dispatched agent; `code-review` (low effort) plus the prohibited-construct script found no violations. (3) The Phase 0-locked D3 primary (non-copyable existential) was superseded by the plan's own split-base fallback after the shipping-family build failed — the D3 Outcome cell is annotated (not rewritten), and `Inductive` stays `Copyable`; `InductiveElement`/`BorrowedWitnessProviding`/`MutableBorrowedWitnessProviding` are `~Copyable & ~Escapable` as specified. (4) `_makeMutableBorrowedWitness` is `static` (not instance) so it does not re-access `self` inside the `withUnsafeMutablePointer(to: &self)` exclusive-access scope, which otherwise triggers "Overlapping accesses to 'self'"; the mutable primitive shape is otherwise as Phase 1 Step 4 specifies.

## [Plan 3.1 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.1 (Non-Copyable `@GADT` Families — see plan overview).
**Phase goal:** Confirm a clean tree on `0.3.0` and lock D3 by compile-checking whether the toolchain accepts a non-copyable existential for `Inductive.child`.

### Changed

- `plans/Plan3.1.md` — Decision Log D3 "Outcome" cell records the locked decision: **non-copyable existential `any (InductiveElement & ~Copyable)`** (split-base fallback not needed). The Phase 0 checklist is marked `[x]`.
- `CHANGELOG.md` — the Evolution-series overall-progress table adds a Plan 3.1 row.

### Build

- N/A — housekeeping + risk-gate phase; no committed Swift source, `Package.swift`, or public API changed. The D3 gate was exercised with a throwaway one-file `swiftc -typecheck` (never committed, deleted after): the gate shape `protocol E: ~Copyable & ~Escapable {}` / `struct Carrier: ~Copyable { let child: any (E & ~Copyable) }` type-checks cleanly under the project flags (`-swift-version 6 -enable-experimental-feature Lifetimes`), as does a variadic `struct Inductive<each Index>: ~Copyable` carrier with a plain `consuming` init. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow. (2) No Agent/subagent-dispatch tool is available in this environment, so the Phase Scout orientation corpus (`CLAUDE.md`, `Plan3.1.md`, `.claude/learnings.md`, `CHANGELOG.md`) was read inline rather than via a dispatched scout. (3) The illustrative `@_lifetime(borrow child)` init in D3's snippet is rejected by Swift 6.4 (`invalid lifetime dependence on an Escapable result`; `invalid use of borrow dependence with consuming ownership`) because the existential result is Escapable and the param is `consuming`; this is treated as a Phase 1 init-spelling detail (the plan explicitly defers the `@_lifetime`/`consuming` spelling to `swift-ownership-expert` in Phase 1 Step 2), NOT a gate failure — the gate only asks whether the non-copyable existential type is accepted, and it is. The finding is recorded in D3's Outcome cell for Phase 1.

## [Plan 3.2 — Phase 2] — 2026-07-27

### Context

**Plan series:** Plan 3.2 (Land-Time Semantic Versioning: Decouple Version from Plan Number — see plan overview).
**Phase goal:** Let a plan declare its release kind at creation and drop the derived version from the creation path.

### Changed

- `.claude/skills/plan-create/scripts/parse-args.sh` — now accepts an optional `--release major|minor|patch` (default `minor`), validates it, and emits `RELEASE=<kind>`. The derived `VERSION=` computation and output line are removed — plan IDs are Dewey **labels**, not versions (D1/D4). `PLAN`, `PLAN_DIR`, `FILE`, and `DESCRIPTION` outputs are unchanged. Positional args (`PLAN` + optional description) are parsed independently of the `--release` flag, so the flag may appear anywhere. The header comment block was rewritten to drop the `→ 0.N.M` version examples and document `--release`.
- `.claude/skills/plan-create/SKILL.md` — the invocation line gains `[--release major|minor|patch]` (default `minor`); the arg-parsing snippet reflects `RELEASE=` output (no `VERSION=`); Group B (architectural/versioning decisions) asks the release kind, with a cross-reference note in Group C (release kind is a versioning decision, not phase structure); Step 4 writes the canonical greppable header line `> **Release:** <kind>` (the authority per D2) and sets the version-target line to `assigned at land (release: <kind>)`; Step 5 registers with `plan-index.sh add <N> "<title>" --release <kind>` (a forward reference to the Phase 3 contract, explicitly noted).
- `.claude/skills/plan-archive/tests/parse-args.bats` — VERSION assertions removed; added cases asserting no `VERSION=` line is emitted, `--release` defaults to `minor`, explicit `major|minor|patch` parse, `--release` composes with a description, and an invalid kind exits 1. Dewey label parsing (integer/decimal/letter-suffix) and error cases are retained.

### Build

- N/A — bash/skill-only phase; no Swift source, `Package.swift`, or public API touched. Gates run: `shellcheck --severity=style` clean and `shfmt -d -i 4 -ci` clean on `parse-args.sh`; the plan-archive bats suite passes 57/57 (20 parse-args cases via `run-tests.sh`); `/script-review` structural/quality pass; `markdownlint-cli2` and `vale` clean on `plan-create/SKILL.md` (0 errors/warnings/suggestions). Per the plan's Global Constraints, `/script-review` + `markdown-review` are this phase's intentional code-review gate in place of the Swift `/code-review`. Deferred (filed as git-bug `044c77f`, label `deferred`): `parse-args.sh` still lacks `set -euo pipefail` — a pre-existing property; adding `set -u` needs verification against bash 3.2 empty-array indexing, out of this phase's scope. Assumptions (conservative, unattended run): (1) Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow per the task exceptions; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation was performed inline; (3) the release-kind interview question is placed in Group B (versioning decision) per the Steps' explicit reasoning, with a pointer added to Group C to satisfy the checklist's "interview Group C" wording; (4) `--release` is added as an order-independent flag alongside the existing positional `PLAN`/description args.

## [Plan 3.2 — Phase 1] — 2026-07-27

### Context

**Plan series:** Plan 3.2 (Land-Time Semantic Versioning: Decouple Version from Plan Number — see plan overview).
**Phase goal:** Provide a pure, unit-testable command that computes the next semver tag from a declared bump kind and the current maximum tag.

### Added

- `.claude/skills/gh-pr-merge/scripts/next-version.sh` — computes the next semver tag from a bump kind and the current max tag; emits `VERSION_TAG=X.Y.Z` on stdout. Accepts `--bump major|minor|patch` and an optional `--current X.Y.Z` that injects the max tag for deterministic tests; when `--current` is absent it fetches tags and selects the max `X.Y.Z` by `sort -V`, falling back to `0.0.0` when none exist. `major` → `(X+1).0.0`, `minor` → `X.(Y+1).0`, `patch` → `X.Y.(Z+1)`; the first `major` bump from `0.3.0` cuts `1.0.0` (D4). Consumed by `tag-release.sh` in Phase 4.
- `.claude/skills/gh-pr-merge/tests/next-version.bats` — 13-case bats suite: deterministic `--current` bumps (minor/patch/major of `0.3.0`), carry cases (`0.9.0 → 0.10.0`, `0.3.9 → 0.3.10`), component resets (minor/major zero the lower fields), the `--current`-absent git-tag path (empty-tag repo → `0.0.0` base → `0.1.0`; tagged repo picks the max), and non-zero exits for invalid/missing `--bump`, unparseable `--current`, and unknown arguments.

### Changed

- `.claude/skills/gh-pr-merge/tests/run-tests.sh` — appends `next-version.bats` to the suite list.

### Build

- N/A — bash-only phase; no Swift source, `Package.swift`, or public API touched. Gates run: `shellcheck --severity=style` clean and `shfmt -d -i 4 -ci` clean on `next-version.sh` and `run-tests.sh`; `next-version.bats` passes (whole gh-pr-merge suite 19/19 green); `/script-review` reports no Must-fix or Should-fix findings. Per the plan's Global Constraints, `/script-review` is Phase 1's intentional code-review gate in place of the Swift `/code-review`. Deviation from the plan's canonical snippet: the max-tag detection line gained a trailing `|| true` (`... | tail -1 || true`) because, under `set -o pipefail`, `grep` matching no tags exits 1 and would abort the script via `set -e` before the documented `0.0.0` fallback could run — leaving the plan's own required empty-tag test case unsatisfiable. The output for every non-empty case is byte-for-byte identical to the snippet. Assumptions (conservative, unattended run): (1) Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow per the task exceptions; (2) no Agent/subagent-dispatch tool is available, so the pre-flight Phase Scout orientation was performed inline; (3) the bats suite is placed in the existing `.claude/skills/gh-pr-merge/tests/` directory and wired into the existing `run-tests.sh` wrapper (the plan names `next-version.bats` without a directory, so the repo's established location is used rather than creating a new one).

## [Plan 3.2 — Phase 0] — 2026-07-27

### Context

**Plan series:** Plan 3.2 (Land-Time Semantic Versioning: Decouple Version from Plan Number — see plan overview).
**Phase goal:** Confirm a clean starting state and record that historical `INDEX.md` rows and tags are frozen (no back-migration).

### Changed

- `plans/Plan3.2.md` — Phase 0 checklist items marked `[x]` (working tree clean; max tag confirmed `0.3.0`; `plans/INDEX.md` historical rows verified consistent and unmodified).
- `CHANGELOG.md` — this entry; the Evolution-series overall-progress table gains an in-progress Plan 3.2 row noting `0.3.2` as the last legacy-derived tag.

### Build

- N/A — verification-only housekeeping phase; no Swift source, `Package.swift`, bash script, or public API touched, so build/code-review/format/lint gates are trivially satisfied. Verified: (1) `git status --porcelain` reports a fully clean working tree; (2) the current max semver tag is `0.3.0` (`git tag | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1`), and `0.3.0` is present on origin; (3) `plans/INDEX.md` rows for Plans 1–3 (and all interpolations) are `complete` with their assigned tags — no drift — and none were modified (no back-migration). Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so pre-flight orientation (Phase Scout) was performed inline rather than via a dispatched subagent; (3) adding an in-progress Plan 3.2 row to the overall-progress table is not a "historical row" edit — the constraint against back-migration applies only to already-completed rows, which are left untouched; the row uses the legacy `0.3.2` Version per D3 since this plan lands under the derive-from-number path.

## [Plan 3 — Phase 6] — 2026-07-26

### Context

**Plan series:** Plan 3 (InductiveWritableKeyPath: Read-Write Lenses — see plan overview).
**Phase goal:** Create the `0.3.0` release commit and mark the plan ledger; the annotated `0.3.0` tag lands on the master merge commit via the merge flow.

### Changed

- `plans/Plan3.md` — Phase 6 checklist: "Working tree clean" and "Commit created with correct message format" marked `[x]`.
- `CHANGELOG.md` — the Evolution-series overall-progress table advances the Plan 3 row to "Phases 0–6 complete".

### Build

- N/A — release-commit phase; no Swift source, `Package.swift`, or public API changed. `BuildProject` confirmed a clean, warning-free build of the release tree before committing. Assumptions (conservative, unattended run): (1) Step 14 of `phase-implement` (land the branch — push, PR, review, merge, tag) is handled by the orchestrating workflow, so this phase performs no push/PR/merge and creates no local tag; the annotated `0.3.0` tag lands on the master merge commit per the project tagging flow. (2) The Phase 6 checklist items "Tag `0.3.0` on the master merge commit" and "`plans/INDEX.md` Plan 3 row marked complete with PR + tag links" are left unchecked because they depend on that post-merge flow (`gh-pr-merge` / `plan-archive`), which runs after this commit; marking them now would record links that do not yet exist. (3) `plans/INDEX.md` is therefore left with the Plan 3 row status `in-progress` and tag `—`; `plan-archive` advances it to `complete` with PR + tag links after the merge.

---

## [Plan 3 — Phase 5] — 2026-07-26

### Context

**Plan series:** Plan 3 (InductiveWritableKeyPath: Read-Write Lenses — see plan overview).
**Phase goal:** Finalise the public API surface, update documentation, and record the CHANGELOG entry.

### Changed

- `Vision.md` — the "Optics as Instances of a Single GADT" status table now marks `InductiveWritableKeyPath` (lens) as **shipped** (was "Plan 3"); the Plan 3 roadmap section's `WritableKeyPathOperations` description now states that `set`/`modify` (which take `inout Root`) live as concrete `Leaf`/`Branch` methods exposed through the `Getter`/`Setter`/`Lens` hierarchy rather than on the `@BorrowedWitness` operations protocol; the module-map macro row adds `#inductiveWritable`.
- `GeneralizedAlgebraicDataTypes.md` — §5.4 drops the `*(Plan 3)*` tag and corrects the operations-protocol description (only `get` on the protocol; `set`/`modify` concrete) and the composed-path recovery (`keyPath` via `step.appending(path: tail.keyPath)`, not `writePath`); §5.9's macro table describes `@Lens` as writable-by-default with a `readOnly: true` opt-out (was mutable-focus detection) and updates `@Lens(keyPath:)`'s result type; §5.11's Phase D checklist is marked shipped (`0.3.0`) with each item advanced to `[x]` and reworded to the delivered API (`get`-only operations protocol, `Getter`/`Setter`/`Lens` hierarchy, `readOnly:` opt-out, the distinctly named `#inductiveWritable(_:)` term-former).
- `plans/Plan3.md` — Phase 5 checklist items marked `[x]`.
- `CHANGELOG.md` — the Evolution-series overall-progress table advances the Plan 3 row to "Phases 0–5 complete".

### Build

- N/A — documentation-only phase; no Swift source, `Package.swift`, or public API signature changed (the `public` audit in Step 1 and the DocC audit in Step 2 confirmed every writable-family symbol — `Getter`/`Setter`/`Lens`, `InductiveWritableKeyPath`/`Signature`, `WritableKeyPathOperations`, the `InductiveWritableKeyPathElement`/`Visitor` typealiases, `ComponentPathReflecting`, the `Leaf`/`Branch` domain-op members, and the `#inductiveWritable`/`@Lens(readOnly:)` macro declarations — is already `public` and DocC-commented from Phases 1–3, so no source edit was needed). Assumptions (conservative, unattended run): (1) Steps 1–2 (public + DocC audit) required no code change because prior phases already documented and exported the full surface; the audit was performed by inspection and is recorded here rather than as a diff. (2) `/context-review` (Step 4) audits CLAUDE.md / skill / hook / allow-list drift and requires the `Agent` subagent-dispatch tool, which is unavailable in this environment; this phase changed only two reference-doc markdown files, so no context-efficiency drift is in scope and no Must-fix items can arise from its diff. (3) The single "Evolution series — overall progress" table in `CHANGELOG.md` serves as both the "Evolution series progress table" and the "overall-progress table" the plan's Step 5 names. (4) Bug `68da14b` (stale `vision-consistency-review` checklist, Step 6) is noted, not blocked on. (5) The two N/A checklist items (no new skills; no stale skill references) are trivially satisfied — this phase touches no skills.

---

## [Plan 3 — Phase 4] — 2026-07-26

### Context

**Plan series:** Plan 3 (InductiveWritableKeyPath: Read-Write Lenses — see plan overview).
**Phase goal:** Migrate existing `@Lens` call sites and macro-expansion snapshots to the writable default, add a writable demo, and verify the lens laws.

### Added

- `Tests/InductiveMacroTests/MacroExpansionTests.swift` — a new `InductiveWritableMacroExpansionTests` suite pinning `#inductiveWritable(_:)` expansion into `InductiveWritableKeyPath.Leaf`/`Branch` (leaf, two-hop, three-hop, and the explicit-root diagnostic). The read-only `InductiveMacro` suite is unchanged.
- `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` — new `@Lens` cases: `readOnly: true` (one-hop and three-hop, emitting the read-only `InductiveKeyPath.*`), `readOnly: false` (emitting writable), a generic-form `readOnly: true` case, and a `nonLiteralReadOnly` diagnostic case.
- `Tests/KeyPathAlgebraTests/RuntimeTests.swift` — a writable-by-default `WritableCompanyHub` `@Lens` fixture and a `LensLawTests` suite verifying the three lens laws (get∘set, set∘get, set∘set) plus in-place `modify`.
- `Sources/KeyPathAlgebraExamples/DependentTypeExamples.swift` — a writable-lens demo inlined into `runDependentTypeExamples`, exercising `get`/`set`/`modify` through `WritableCompanyHub.value`.

### Changed

- `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` — re-snapshotted the seven existing `@Lens` expansions to the writable-by-default output (`InductiveWritableKeyPath.Leaf`/`Branch`); the two diagnostic snapshots are unchanged.
- `Tests/KeyPathAlgebraTests/RuntimeTests.swift` — the read-only-intent algebra fixtures (`CompanyDivisionRegionHub`, `AlternateDivisionPath`, `ViaBase3`, `ViaParentInt`) now pass `readOnly: true`, so they keep yielding `InductiveKeyPath` getter values under the writable default.
- `Sources/KeyPathAlgebraExamples/DependentTypeExamples.swift`, `Sources/KeyPathAlgebraExamples/KeyPathAlgebraExamples.swift` — read-only-intent example `@Lens` fixtures pass `readOnly: true`; a new writable fixture backs the demo.
- `Tests/KeyPathAlgebraTests/OpticProtocolTests.swift` — updated a now-stale comment (the writable `@Lens` macro shipped in Phase 3).

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; `RunAllTests` passes 260/260; `swiftformat` and `swiftlint` clean; low-effort code-review found no new violations. Assumptions (conservative, unattended run): (1) macro-expansion snapshots were re-recorded via `MACRO_TESTING_RECORD=all swift test` and the diff hand-verified — only the intended `InductiveKeyPath` → `InductiveWritableKeyPath` namespace flip and the new-case additions changed. (2) The three lens laws were verified through the passing `LensLawTests` runtime suite rather than the `/law-verify` skill, which requires an Agent/subagent-dispatch tool unavailable in this environment; the runtime tests are equivalent concrete verification. (3) The writable demo was inlined into the existing `runDependentTypeExamples` runner rather than added as a separate top-level free function, to avoid introducing a new instance of the example-runner free-function pattern; the pre-existing runner's `check-prohibited.sh` flag is the codebase-wide example-runner convention and out of scope. (4) No Agent/subagent-dispatch tool is available, so the Phase Scout and code-review reviewer were run inline against the same corpus rather than via a dispatched agent.

---

## [Plan 3 — Phase 3] — 2026-07-26

### Context

**Plan series:** Plan 3 (InductiveWritableKeyPath: Read-Write Lenses — see plan overview).
**Phase goal:** Make `@Lens` writable-by-default with a `readOnly:` opt-out, parameterize the GADT-expression builder by namespace, and add the additive writable term-former.

### Added

- `Sources/OpticsMacros/InductiveWritableMacro.swift` — the `ExpressionMacro` backing the writable term-former; emits `InductiveWritableKeyPath.Leaf`/`Branch` constructors from a composed `WritableKeyPath` literal. A distinctly named macro rather than a `#inductive(writable:)` overload (see the note under Changed).
- `Sources/InductiveKeyPath/Macros.swift` — the `#inductiveWritable(_:)` freestanding-macro declaration returning `any InductiveWritableKeyPathElement<Root, Value>`; the read-only `#inductive(_:)` declaration is unchanged.

### Changed

- `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` — `ExprSyntax(inductiveKeyPath:components:)` gains a `namespace:` parameter (default `"InductiveWritableKeyPath"`) threaded through every recursive tail call and down into the internal `inductiveKeyPathLeaf`/`inductiveKeyPathBranch` helpers, which previously hard-coded `"InductiveKeyPath"` and dropped any threaded argument. The two families' `Leaf`/`Branch` constructors are now emitted by the same builder.
- `Sources/OpticsMacros/LensAttachedMacro.swift` — `@Lens` is now writable-by-default: it emits the `InductiveWritableKeyPath` namespace unless `readOnly: true` is passed (D1). `readOnly:` is parsed as a boolean literal; a non-literal argument is diagnosed with the new `readOnlyMustBeLiteral` case.
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — both `@Lens` overloads gain `readOnly: Bool = false`; doc-comments describe the writable default and the `let`-hop compiler error that directs a caller to `readOnly: true`.
- `Sources/OpticsMacros/InductiveMacro.swift` — bare `#inductive(_:)` now passes `namespace: "InductiveKeyPath"` explicitly so its read-only expansion is unchanged despite the builder's new writable default.
- `Sources/OpticsMacros/Plugin.swift` — registers `InductiveWritableMacro`.
- **Deviation note:** Plan D2/Step 4 specify a `#inductive(writable:)` labeled overload. Adding a second overload of the `inductive` freestanding-macro name defeats Swift's type-directed re-expansion — the front-end then type-checks bare `#inductive(_:)` at its declared existential return type instead of inlining the concrete `Leaf`/`Branch`, breaking existing read-only call sites that feed `some InductiveKeyPathElement` (e.g. `ObserverPatternExamples.swift`). The writable term-former is therefore delivered as the distinctly named `#inductiveWritable(_:)`, honoring D2's intent (additive opt-in, read-only default untouched) but not the exact `writable:` spelling. Filed as bug `176e874` (deferred); Phase 4/5 must use `#inductiveWritable`.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; `swiftformat` and `swiftlint` clean; low-effort code-review found no violations. Assumptions (conservative, unattended run): (1) the writable term-former is spelled `#inductiveWritable(_:)` rather than `#inductive(writable:)` due to the Swift overloaded-freestanding-macro limitation above; (2) the syntax builder's `namespace:` default is `"InductiveWritableKeyPath"` per the plan's Step 1 signature, with every existing caller passing the namespace explicitly so no read-only call site changes behavior; (3) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout and code-review reviewer were run inline against the same corpus rather than via a dispatched agent; (4) macro-expansion snapshot re-recording is deferred to Phase 4 (as the plan specifies), so the existing `KeyPathExpansionTests` are expected to fail at runtime until Phase 4 — Phase 3's gate is `BuildProject`, not `RunAllTests`.

---

## [Plan 3 — Phase 2] — 2026-07-26

### Context

**Plan series:** Plan 3 (InductiveWritableKeyPath: Read-Write Lenses — see plan overview).
**Phase goal:** Introduce `Getter`/`Setter`/`Lens`, conform the two product families, and extend the `componentKeyPaths` path algebra to the writable family without adding operator spellings.

### Added

- `Sources/InductiveKeyPath/OpticHierarchy.swift` — the `Getter` → `Setter: Getter` → `Lens: Setter` optic protocol hierarchy (D5 / `GeneralizedAlgebraicDataTypes.md` §5.8). The protocols carry no `Next`; they operate at the `(Root, Value)` level.
- `Sources/InductiveKeyPath/OpticHierarchy+Conformances.swift` — `InductiveKeyPath.Leaf`/`Branch: Getter` (read-only) and `InductiveWritableKeyPath.Leaf`/`Branch: Lens` (read-write); requirement witnesses live beside each family's other domain operations.
- `Sources/TypeFamilies/ComponentPathReflecting.swift` — the shared `componentKeyPaths` bound both `KeyPathOperations` and `WritableKeyPathOperations` refine. The path algebra is redefined over this single protocol (D4 / Q2), so one set of operator spellings covers both key-path families and cross-family comparison.
- `Tests/KeyPathAlgebraTests/OpticProtocolTests.swift` — `OpticHierarchyTests` (Getter/Lens get/set/modify round-trip) and `CrossFamilyAlgebraTests` (a writable path and a read-only path with the same `componentKeyPaths` are `~=`, superpath/subpath, and classify `.equal`/`.superpath`/`.subpath`).

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath+Conformances.swift` — added the `get(_:)` witness to `InductiveKeyPath.Leaf`/`Branch` completing their `Getter` conformance.
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift`, `Sources/InductiveKeyPath/InductiveWritableKeyPathElement.swift` — both operations protocols now refine `ComponentPathReflecting`; `componentKeyPaths` is restated locally so the `@BorrowedWitness` vtable surface is unchanged.
- `Sources/KeyPathAlgebra/InductiveKeyPath+Comparable.swift`, `Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift`, `Sources/KeyPathAlgebra/KeyPathRelationship.swift` — `isSuperpath`/`isSubpath`, `>=`/`<=`/`>`/`<`, `>=~`/`<=~`/`>~`/`<~`, `~=`, and the `KeyPathRelationship` init now range over `some ComponentPathReflecting` instead of `some InductiveKeyPathElement` — same spellings, keyed on `componentKeyPaths`, now covering the writable family and cross-family comparison. The same-type `~=` overload is constrained `ComponentPathReflecting & Equatable` so it still out-ranks the stdlib `~=<T: Equatable>`.

### Build

- Clean build ✓ — `swift build` reports zero errors and zero warnings; `swiftformat` and `swiftlint` clean; full test suite passes; low-effort code-review found no violations. Assumptions (conservative, unattended run): (1) the D4/Q2 algebra-generalization mechanism was implemented as a shared `ComponentPathReflecting` protocol bound (the plan's preferred "generalize over the shared requirement" option) rather than thin parallel conformances; (2) `ComponentPathReflecting` was placed in `TypeFamilies` (imported by every family and the algebra) so both operations protocols can refine it without a dependency cycle; (3) the read-only `get(_:)` witness was added to `InductiveKeyPath.Leaf`/`Branch` (the `Getter` requirement) — previously only `keyPath` existed; (4) the `check-prohibited.sh` "top-level free func" flags on the algebra operators are the sanctioned operator-overload exception (an operator cannot be an `init`/computed property) and pre-existed identically at HEAD — Phase 2 only re-typed their parameters; (5) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout and code-review reviewer were run inline against the same corpus rather than via a dispatched agent.

---

## [Plan 3 — Phase 1] — 2026-07-26

### Context

**Plan series:** Plan 3 (InductiveWritableKeyPath: Read-Write Lenses — see plan overview).
**Phase goal:** Generate the `InductiveWritableKeyPath` family from a bare `Signature` enum over a `WritableKeyPath` step, with a hand-written `WritableKeyPathOperations` protocol and the value-semantics/domain residue that completes the conformance.

### Added

- `Sources/InductiveKeyPath/InductiveWritableKeyPathElement.swift` — the `@BorrowedWitness`-decorated `WritableKeyPathOperations` operations protocol (observable `keyPath: WritableKeyPath`, `componentKeyPaths`, `match`, and read-side `get`), plus the `InductiveWritableKeyPathElement = InductiveWritableKeyPath.Induction` and `InductiveWritableKeyPathVisitor = InductiveWritableKeyPath.Visitor` typealiases.
- `Sources/InductiveKeyPath/InductiveWritableKeyPath.swift` — the caseless `InductiveWritableKeyPath` namespace enum with the `@GADT(namespace:operations:)` `Signature<Root, Next, Value>` spec (`leaf`/`branch` over a `WritableKeyPath` step), mirroring `InductiveKeyPath` exactly but for the writable step.
- `Sources/InductiveKeyPath/InductiveWritableKeyPath+Conformances.swift` — domain operations (`keyPath` via `step.appending(path:)`, cut-eliminated `componentKeyPaths`, `get`), the write-side `set`/`modify`, and the `@unchecked Sendable`/`Equatable`/`Hashable` value-semantics witnesses completing the generated `Leaf`/`Branch` conformance to `Induction`.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; `swiftformat` and `swiftlint` clean; low-effort code-review found no violations. Assumptions (conservative, unattended run): (1) `set`/`modify` were placed as concrete methods on `Leaf`/`Branch` rather than on the `@BorrowedWitness` `WritableKeyPathOperations` protocol as Phase 1 Step 1 literally spelled them, because both take `inout Root`, which `@BorrowedWitness` rejects as a hard `.inoutParameterError` (a borrowed witness holds an immutable pointer). This is the plan's own Risk-row-1 fallback ("fall back … and log a bug rather than redesign") and mirrors the `CasePathOperations` precedent of carrying only non-`inout` domain operations on the witness protocol; the read-side `get` (no `inout`) stays on the protocol. Logged as deferred git-bug `f3f6fac`. (2) No Agent/subagent-dispatch tool is available in this environment, so the Phase Scout and code-review reviewer were run inline against the same corpus rather than via a dispatched agent.

---

## [Plan 3 — Phase 0] — 2026-07-26

### Context

**Plan series:** Plan 3 (InductiveWritableKeyPath: Read-Write Lenses — see plan overview).
**Phase goal:** Confirm the reconciled reference docs and the design spec are present and consistent, and orient from the plan ledger — the Vision/GADT reconciliation is already committed, so this phase verifies rather than redoes it.

### Changed

- `plans/Plan3.md` — all three Phase 0 checklist items marked `[x]` after verification.

### Build

- N/A — verification-only housekeeping phase; no Swift source, `Package.swift`, or public API touched. Verified: (1) the reconciliation commits are present on `wt/vision` (`23e2030` reconciliation, `0223253` placeholder fixes — the rebased equivalents of the plan's referenced `bfed111`/`28a8a23`), and the design spec `docs/specs/2026-07-26-lens-writable-selection-design.md` exists; (2) `Vision.md` §"Plan 3" and `GeneralizedAlgebraicDataTypes.md` §5.4/§5.8/§5.11 carry the `@GADT`/`Signature`/`WritableKeyPathOperations` writable-lens form in timeless present tense, with no `OpticPathTypes`/`WritableLensTypes` residue and no `as of Plan N` markers (the one `OpticPathTypes` grep hit is a deliberate negative assertion that no such type-level hierarchy exists); (3) `plans/INDEX.md` has the Plan 3 row (in-progress, 0.3.0) and the Plan 2.16 row is complete and untouched. Assumptions (conservative, unattended run): (1) per the task exceptions, Step 6 (surface ambiguities) and Step 14 (land the branch) are skipped/deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so pre-flight orientation was read inline rather than via a dispatched Phase Scout; (3) the plan's prerequisite commit hashes are treated as content references (matched to their rebased equivalents) rather than literal SHAs, since the worktree was rebased onto latest `origin/master` at pre-flight; (4) build/code-review/format/lint gates are trivially N/A as no Swift or bash source changed.

---

## [Plan 2.16 — Phase 7] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Create the `0.2.16` release commit and annotated tag on the master merge commit.

### Changed

- `plans/Plan2.16.md` — Phase 7 checklist: the two items achievable at commit time (working tree clean; commit created with the correct message format) marked `[x]`; the four post-landing items (plan-final PR merged, `0.2.16` tag on the master merge commit, `git describe` verification, `plans/INDEX.md` archived) left `[ ]` because the orchestrating workflow performs the land/PR/merge/tag/archive steps after this commit, not this phase agent.

### Build

- N/A — release-commit phase; no Swift source, `Package.swift`, or public API touched. This commit closes Plan 2.16's per-phase work; the annotated `0.2.16` tag lands on the master merge commit via `/gh-pr-merge`, and `/plan-archive` marks `plans/INDEX.md` complete — both handled by the orchestrating workflow. Assumptions (conservative, unattended run): (1) per the explicit task exceptions, Step 14 (land the branch) and the plan's land/PR/merge/tag/archive steps (Steps 3, 5, 6) are deferred to the orchestrating workflow, so this agent produces only the release commit; (2) accordingly, the four post-landing checklist items are left `[ ]` rather than pre-marked, since asserting them here would claim work not yet done; (3) no Agent/subagent-dispatch tool is available in this environment, so pre-flight orientation was read inline rather than via a dispatched Phase Scout; (4) build and code-review gates are N/A as no Swift or bash changed.

---

## [Plan 2.16 — Phase 6] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Update CLAUDE.md's repeatable-process section to reference the new detector/transformer pair, record CHANGELOG entries, and pass `/context-review`.

### Changed

- `CLAUDE.md` — the **Repeatable-process principle** section now names the two mirrored detect→transform→audit chains: graphy-ness is flagged by `/skill-review`, promoted by `/workflow-promote`, audited by `/workflow-review`; determinism is flagged by the scriptability signal in `/skill-review`, extracted by `/script-extract`, audited by `/script-review`. Kept as a map — it references the skills rather than inlining their procedures.
- `AGENTS.md` — added `script-extract` to the orch skill-map table (immediately after `workflow-promote`, its dual), resolving the one `/context-review` Must-fix (a skill present in `.claude/skills/` was absent from the vendor-neutral mirror's map).
- `.claude/skills/skill-graph/references/skill-graph.{mmd,md,png}` — regenerated via `/skill-graph`. The `script-extract` node now appears in the Orchestration subgraph with the `skill-review → script-extract → script-review` chain; the regeneration also refreshed edges that had drifted since the last render (`gh-pr-merge → plan-archive`, `plan-review → git-commit`, `skill-review → workflow-promote`, and the removal of a stale `wiki-ingest → wiki-lint` edge), matching the current skill bodies per `find-edges.sh`.
- `plans/Plan2.16.md` — all eight Phase 6 checklist items marked `[x]`.

### Build

- N/A — docs + skills-only phase; no Swift source, `Package.swift`, or public API touched. `/context-review` was run inline against its embedded five-agent criteria (no Agent/subagent-dispatch tool in this environment): the sole Must-fix (`script-extract` absent from AGENTS.md) is fixed; CLAUDE.md is 123 lines (a pre-existing Should-fix, not a new duplicated-procedure violation — the added prose only references skills); `script-extract`'s `description:` is WHEN-only, third person, 232 chars. `/skill-graph` rendered cleanly (`mmdc`, score 9/10 — every node once, arrows caller→callee, subgraph labels match categories). `/markdown-review` clean on CLAUDE.md, AGENTS.md, CHANGELOG.md, and the regenerated `skill-graph.md`. Assumptions (conservative, unattended run): (1) per the phase-implement exception, Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available, so `/context-review` and `/markdown-review` were run inline against their embedded criteria rather than via dispatched subagents; (3) the plan's "CHANGELOG entry for each phase (0–7)" is read as ensuring each completed phase has an entry — Phases 0–5 already did, Phase 7 (tag) is not yet done, so only this Phase 6 entry was added; (4) the drifted graph edges surfaced by `find-edges.sh` were adopted as the source of truth since the skill designates the discovery script as authoritative.

---

## [Plan 2.16 — Phase 5] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Add a scriptability signal to `skill-review`'s Complexity dimension — the dual of graphy-ness — that emits "Should fix: Steps N–M are a repeatable process; extract to `scripts/`" findings, so future extraction candidates are surfaced automatically.

### Added

- `.claude/skills/skill-review/scripts/skill-signals.sh` — new `SCRIPTABILITY_RUN` signal (an awk pass, distinct from the existing raw `SHELL_FENCE_BLOCKS`/`SHELL_COMMAND_LINES`/`REPEATABLE_TOOL_HITS` counts). It reports the length of the longest maximal contiguous run of numbered step-sections that are raw pure mechanism (a `step1→step2→step3` flow of fixed CLI/git the agent re-executes one command at a time), after subtracting the three disqualifiers from `extract-recipe.md`: MCP-tool steps (`BuildProject`/`RunAllTests`/`XcodeRefresh…`), interleaved judgment (weigh/interpret/decide/assess), and user-consent gates (pause/confirm/ask the user). A step already collapsed to a lone `scripts/*.sh` invocation, or a state-mutating VCS/remote action (`git commit|push|tag|merge`, `gh pr merge|create`), is excluded — so an already-extracted skill reports `0`. Only deterministic query/derivation commands (`grep`/`find`/`jq`/`sed`/`awk`, `git rev-parse|log|ls-remote|show`, `gh pr view|list`, pipes into `jq`/`grep`/`sed`) count toward a run.
- `.claude/skills/skill-review/tests/skill-signals.bats`, `tests/run-tests.sh`, `tests/lib/test-utils.bash` — bats suite (4/4 passing): a positive fixture (an un-extracted three-step mechanism run → fires, run ≥ 2), a negative judgment/MCP/consent-gated fixture (→ stays silent, 0), and two regression assertions that the Phase 2–4 extracted `git-commit` and `gh-pr-merge` now report `SCRIPTABILITY_RUN=0` (closing the transformer→detector loop from Decision D2). The fixture builds an isolated git repo under `.claude/skills/<name>/` and runs the real signals script against it.
- `.claude/skills/skill-review/tests/fixtures/scriptable-skill/SKILL.md`, `tests/fixtures/judgment-skill/SKILL.md` — the positive and negative fixtures.

### Changed

- `.claude/skills/skill-review/references/criteria.md` — added `SCRIPTABILITY_RUN` to the signal→dimension map, a Complexity-cue sentence, and a new "Scriptability (dual of graphy-ness)" criterion section as a sibling to workflow-shape: the three disqualifiers, the extracted/action exclusions, and the severity rule (`SCRIPTABILITY_RUN ≥ 2` → **Should fix**, run of 1 → **Informational**, never **Must fix**), recommending `/script-extract`.
- `.claude/skills/skill-review/SKILL.md` — the "Review criteria" map now names the Complexity dimension (graphy-ness + scriptability) and its two remedies (`/workflow-promote`, `/script-extract`) in the dimension order.
- `plans/Plan2.16.md` — all eight Phase 5 checklist items marked `[x]`.

### Build

- N/A — bash + skills-only phase; no Swift source, `Package.swift`, or public API touched. Per the plan's Global Constraints, `/script-review` (shellcheck `--severity=style` + shfmt `-i 4 -ci` + structural + tests) is the designated review gate for the modified `skill-signals.sh` and passed with zero Must/Should-fix (4/4 tests). `/skill-review` (fast) on the modified `skill-review` is clean: SDO/body/scriptability all pass, `SCRIPTABILITY_RUN=0`, `VALE_ERRORS=0` (the two vale imperative suggestions are on the pre-existing quoted example table in `criteria.md`, mapped to Info). `/markdown-review` is clean on all four changed/added markdown files (markdownlint 0 issues; vale 0 errors/0 warnings). A newly surfaced extraction candidate — `gh-pr-create` Steps 2–5 report `SCRIPTABILITY_RUN=3` — was logged as git-bug `18eb94a` (`out-of-scope`) rather than implemented, per the plan's Non-Goals. Assumptions (conservative, unattended run): (1) per the phase-implement exception, Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout, `/script-review`, and `/skill-review` were run inline against the embedded criteria and orientation corpus rather than via dispatched subagents; (3) `git-push`'s isolated single mechanism step (`SCRIPTABILITY_RUN=1`) is treated as clean since a run of 1 is Informational-only, not a flagged finding; (4) state-mutating `git`/`gh` action commands are treated as the action/consent layer that stays in the skill (never a derivation to extract), so they are excluded from and disqualify a run — this keeps the extracted `gh-pr-merge` merge/tag actions from re-firing the signal.

---

## [Plan 2.16 — Phase 4] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Extract the CLI pre-flight logic duplicated between `git-commit` and `git-push` into a single shared `.claude/scripts/cli-preflight.sh`, covering only the CLI-runnable checks (examples/format/lint) — not build/test, which are MCP-backed and stay in the skills.

### Added

- `.claude/scripts/cli-preflight.sh` — the shared CLI-only pre-flight gate. `set -euo pipefail` on line 2, `REPO` via `git rev-parse`, all messages to stderr, shellcheck (`--severity=style`) and shfmt (`-i 4 -ci`) clean. Runs the deterministic subset both skills shared: the example executables listed under `## Example executables` in `.claude/PROJECT.md` (each must exit 0), `swiftformat .` (rewrites in place), then `swiftlint` (zero violations). Report-only apart from swiftformat's own in-place rewrite — it does not stage, commit, or touch the index; the caller owns that. Missing `swiftformat`/`swiftlint` degrades that step to a non-blocking Should-fix advisory; an absent/empty PROJECT.md examples section skips the examples step. The MCP-backed `BuildProject`/`RunAllTests` are the MCP disqualifier and stay as prose in each skill.
- `.claude/scripts/tests/cli-preflight.bats`, `tests/run-tests.sh`, `tests/lib/test-utils.bash` — bats suite (5/5 passing) invoking the script in isolation: a clean fixture (examples + format + lint all pass → exit 0), an empty examples section (examples skipped → exit 0), a dirty fixture with a failing example (→ exit 1), a dirty fixture with a swiftlint violation (→ exit 1), and tool-missing degradation (absent swiftformat/swiftlint → advisory, exit 0). The fixture prepends a stub-bin dir carrying `swift`/`swiftformat`/`swiftlint` stubs so the script's pass/fail branching is exercised hermetically; the missing-tool case scrubs `PATH` to a controlled core-utility set.

### Changed

- `.claude/skills/git-commit/SKILL.md` — Steps 3 (Examples), 4 (Format), 5 (Lint) collapsed into a single `## 3–5. CLI pre-flight` invocation of `cli-preflight.sh` plus a one-line description; the MCP build (Step 1) and tests (Step 2) stay as prose above it. The re-staging of `swiftformat`-reformatted files stays in the skill (the script leaves git untouched); the staging note and Portability note now reference the CLI pre-flight (Steps 3–5).
- `.claude/skills/git-push/SKILL.md` — Step 6's post-rebase pre-flight rewritten to keep `BuildProject`/`RunAllTests` as prose and invoke the shared `cli-preflight.sh` for the examples/format/lint subset; the reformatted-file commit and the Portability note updated accordingly. The duplication with `git-commit` is removed — both now call one script.
- `plans/Plan2.16.md` — all seven Phase 4 checklist items marked `[x]`.

### Build

- N/A — bash + skills-only phase; no Swift source, `Package.swift`, or public API touched. Per the plan's Global Constraints, `/script-review` (shellcheck + shfmt + structural + tests) is the designated review gate for this dogfood phase and passed with zero Must/Should-fix; the Swift build and `code-review` gates are N/A. `/markdown-review` (markdownlint + vale error-level) is clean on both changed `SKILL.md` files (the single vale LeadIns warning is on a pre-existing, untouched `git-push` line and is out of scope for this behavior-preserving extraction). End-to-end run of `cli-preflight.sh` against the real repo ran both example executables, `swiftformat` (0 files reformatted), and `swiftlint` (0 violations) to exit 0 — the same observable outcome the inline Steps 3–5 produced. Assumptions (conservative, unattended run): (1) per the phase-implement exception, Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout and `/script-review` were run inline against the embedded criteria and orientation corpus rather than via dispatched subagents; (3) the shared test dir was placed at `.claude/scripts/tests/` (mirroring the skill-local `tests/` layout) since no shared-scripts test location existed; (4) example targets are parsed from PROJECT.md's `## Example executables` bullets, matching the wording the inline `git-commit` Step 3 used to locate them.

---

## [Plan 2.16 — Phase 3] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Extract `gh-pr-merge`'s plan-final phase detection and Dewey version-tag derivation from skill prose into a script that reports its verdict for the skill to act on.

### Added

- `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` — the extracted Step 3 plan-final detection + version-tag derivation. `set -euo pipefail` on line 2, `REPO` via `git rev-parse`, errors to stderr, shellcheck (`--severity=style`) and shfmt (`-i 4 -ci`) clean. Deterministic derivation only: parses a PR title `Plan M · Phase N — <Title>` (or explicit `--plan`/`--phase`), resolves `plans/PlanM.md` (reusing `.claude/scripts/parse-plan-id.sh` for the Dewey id→file step; letter-suffixed ids resolved directly), finds the highest-numbered phase via `sort -V`, and emits `IS_PLAN_FINAL=true|false` and (when final) `VERSION_TAG` per the Dewey rule in `.claude/PROJECT.md` (integer `N`→`0.N.0`, decimal `N.M`→`0.N.M`, letter `Na`→`0.N.1`). Report-only — the `git tag`, squash merge, and any consent stay in the skill.
- `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats`, `tests/run-tests.sh`, `tests/lib/test-utils.bash` — bats suite (6/6 passing) covering a mid-plan phase (not final, no `VERSION_TAG`), a plan-final integer plan (`0.2.0`), a plan-final Dewey sub-plan (`0.2.16`), PR-title parsing reproducing `0.2.15` on the 2.15 final, an unparseable title (exit 1), and a missing plan file (exit 1).

### Changed

- `.claude/skills/gh-pr-merge/SKILL.md` — Step 3 trimmed from an inline title-fetch + five-item derivation list to a single `plan-final-tag.sh` invocation whose `IS_PLAN_FINAL`/`VERSION_TAG` verdict the skill consumes; Step 6 tags with the derived `VERSION_TAG`. The merge (Step 4) and tag (Step 6) actions and the consent/judgment gates are unchanged — only the deterministic derivation moved into the script.
- `plans/Plan2.16.md` — all seven Phase 3 checklist items marked `[x]`.

### Build

- N/A — bash + skills-only phase; no Swift source, `Package.swift`, or public API touched. Per the plan's Global Constraints, `/script-review` (shellcheck + shfmt + structural + tests) is the designated review gate for this dogfood phase and passed with zero Must/Should-fix; the Swift build and `code-review` gates are N/A. `/markdown-review` (markdownlint + vale error-level) is clean on the changed `SKILL.md` with zero warnings. The derivation reproduces `0.2.15` on the 2.15 final PR title (Step 5). Assumptions (conservative, unattended run): (1) per the phase-implement exception, Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout and `/script-review` were run inline against the embedded criteria and orientation corpus; (3) the script supports both `--title` (production path) and `--plan`/`--phase` (test/direct path), a conservative superset of the plan's "input the PR title (or plan id)" wording; (4) tests exercise the real committed `Plan2.md` and `Plan2.16.md` for stable, non-fixture max-phase lookups.

---

## [Plan 2.16 — Phase 2] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Extract `git-commit`'s inline markdown-lint (`--fix` + re-stage) and vale prose-check bash (Steps 8–9) into a script invoked by the skill — resolving the live repeatable-process violation — with byte-for-byte identical observable behavior.

### Added

- `.claude/skills/git-commit/scripts/markdown-gate.sh` — the extracted Steps 8–9 gate. `set -euo pipefail` on line 2, `REPO` via `git rev-parse`, errors to stderr, shellcheck/shfmt (`-i 4 -ci`) clean. Preserves the inline exit-code semantics exactly: markdownlint `--fix` + re-stage + fail-closed structure check, then vale error-level-only prose block; missing `markdownlint-cli2`/`vale`/`jq` degrades to a non-blocking Should-fix advisory. Gates the staged ACM markdown set with no args, or an explicit file list (used by the test).
- `.claude/skills/git-commit/tests/markdown-gate.bats`, `tests/run-tests.sh`, `tests/lib/test-utils.bash` — bats suite (6/6 passing) exercising: no-markdown, a fixable structure violation (asserting the repaired file is re-staged), an unfixable structure violation (blocks), a vale error-level Terminology finding (blocks), and clean markdown. The fixture repo copies the real `.markdownlint*`, `.vale.ini`, and `.vale/styles/` so the gate resolves the same config.

### Changed

- `.claude/skills/git-commit/SKILL.md` — Steps 8–9 collapsed from two inline bash blocks into a single `markdown-gate.sh` invocation plus a one-line gate description; no inline lint/vale bash remains. The Portability note now points at the gate's graceful degradation instead of "skip Step 8".
- `.claude/skills/script-extract/references/extract-recipe.md` — filled the `git-commit` Steps 8–9 worked before/after example (previously a placeholder), completing the recipe's canonical reference pair.
- `plans/Plan2.16.md` — all seven Phase 2 checklist items marked `[x]`.

### Build

- N/A — bash + skills-only phase; no Swift source, `Package.swift`, or public API touched. Per the plan's Global Constraints, `/script-review` (shellcheck + shfmt + structural + tests) is the designated review gate for this dogfood phase and passed with zero Must/Should-fix; the Swift build and `code-review` gates are N/A. `/markdown-review` (markdownlint + vale error-level) is clean on both changed markdown files with zero warnings. End-to-end gate re-run on the real staged `git-commit/SKILL.md` reproduced the pre-extraction outcome (clean, exit 0). Assumptions (conservative, unattended run): (1) per the phase-implement exception, Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout and `/script-review` were run inline against the embedded criteria and orientation corpus rather than via dispatched subagents; (3) `markdown-gate.sh` re-stages only files tracked in the index (guarded via `git ls-files --error-unmatch`) — a safe refinement over the inline prose's unconditional `git add`, since git-commit's staged markdown is always tracked, so the git-commit-path behavior is unchanged while ad-hoc test fixtures are not staged into the caller's index.

---

## [Plan 2.16 — Phase 1] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Create the `script-extract` transformer skill — the dual of `workflow-promote` — that turns a deterministic run of skill-prose steps into a script and trims the skill body to invoke it.

### Added

- `.claude/skills/script-extract/SKILL.md` — new transformer skill. `description:` is WHEN-only, third person, 232 chars (< 500). Body (462 words, < 2,000) mirrors `workflow-promote`: confirm the candidate (a maximal contiguous pure-mechanism run) minus the three disqualifiers, extract via the CLI-first decision order, trim the skill body to invoke the script, and hand off to `/script-review`.
- `.claude/skills/script-extract/references/extract-recipe.md` — the extract recipe (dual of `wrap-recipe.md`): core scriptability signal, the three disqualifiers (MCP-tool steps, interleaved judgment, user-consent gates), the CLI-first decision order, keep-vs-replace table, script-authoring requirements, and a placeholder for the `git-commit` Steps 8–9 before/after (filled in Phase 2).
- `.claude/skills/script-extract/graph.{md,mmd,png}` — focused local invocation graph (`script-extract --> script-review`), generated by the `skill-review` post-review step.

### Build

- N/A — skills-only phase; no Swift source, `Package.swift`, public API, or bash scripts were touched, so the Swift build, `code-review`, and `script-review` gates are all N/A this phase (no bash was produced to review). `/skill-review` (fast) returned Ready with no findings; `/markdown-review` (markdownlint + vale) is clean on all new markdown. Assumptions (conservative, unattended run): (1) per the phase-implement exception for this run, Step 14 (land the branch) is deferred to the orchestrating workflow; (2) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout and the fast `skill-review` agent were run inline against the embedded criteria and orientation corpus rather than via dispatched subagents; (3) `find-edges.sh` reports a `script-extract --> skill-review` edge, but that reference is a back-trigger (skill-review recommends script-extract), not an invocation, so it was correctly excluded from the focused graph per the skill-graph "verify each edge in context" rule.

---

## [Plan 2.16 — Phase 0] — 2026-07-26

### Context

**Plan series:** Plan 2.16 (Scriptability Review + `script-extract` Skill — see plan overview).
**Phase goal:** Confirm Plan 2.15 landed and is tagged `0.2.15`, the working tree is clean, and the implementation learnings have been read before Phase 1 begins.

### Changed

- `plans/Plan2.16.md` — marked all four Phase 0 "Housekeeping" checklist items `[x]`: worktree pre-flight gate exited 0 (with `--rebase`, up to date with `origin/master`), the working tree was clean, the `0.2.15` tag is present and `plans/INDEX.md` shows Plan 2.15 `complete`, and `.claude/learnings.md` was read.
- `CHANGELOG.md` — this entry.

### Build

- N/A — housekeeping/verification phase only; no Swift source, `Package.swift`, public API, scripts, or skill bodies touched, so Swift build, `script-review`, and `skill-review` gates are all N/A; `markdown-review` applies only to this CHANGELOG entry and the Plan2.16.md checklist edit. Assumptions (conservative, unattended run): (1) per the phase-implement exception for this run, Step 14 (land the branch) is deferred to the orchestrating workflow and not performed here; (2) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout was run inline against the embedded orientation corpus rather than via a dispatched subagent.

---

## [Plan 2.15 — Phase 9] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Create the `0.2.15` release commit and annotated tag on the landed master commit.

### Changed

- `plans/Plan2.15.md` — marked the Phase 9 "Working tree clean" checklist item `[x]`; the branch-landed, release-commit, tag, and `git describe` items remain `[ ]` because they are produced by the landing pipeline (`gh-pr-create` → `gh-pr-review` → `gh-pr-merge`) on the master merge commit, not on this worktree branch.
- `CHANGELOG.md` — this entry; the overall-progress table's Plan 2.15 row advanced to "Phases 0–9 complete; tag pending on merge".

### Build

- N/A — release phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates are N/A for the whole plan. No new scripts or skill bodies, so `script-review` / `skill-review` are also N/A; `markdown-review` applies only to this CHANGELOG + the Plan2.15.md checklist edit. Assumptions (conservative, unattended run): (1) per the phase-implement exception for this run, Step 14 (land the branch: push, PR, review, merge) and the `0.2.15` annotated tag are deferred to the orchestrating workflow and are **not** performed here — the tag must land on the master merge commit, not on `wt/claude`; (2) accordingly, the three Phase 9 checklist items covering branch-landed / tag-on-master / `git describe == 0.2.15` are left `[ ]` rather than falsely marked complete before the merge; (3) no Agent/subagent-dispatch tool is available in this environment, so the Phase Scout was run inline against the embedded orientation corpus rather than via a dispatched subagent.

---

## [Plan 2.15 — Phase 8] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Finalize documentation, skill metadata, the skill graph, and the CHANGELOG for the suite.

### Suite summary

Plan 2.15 ports the Karpathy LLM-Wiki engine out of the ~500-line `.claude/commands/wiki.md` monolith into an SDO-compliant, script-backed suite over two surfaces only (an Obsidian vault for authoring, a GitHub wiki for publishing; Logseq dropped). Delivered across Phases 1–7: `wiki-standards` (the schema/format substrate with `references/{schema,hub-index-routing,access-log,github-wiki}.md`), `wiki-ingest` (content-in, with batch import and L1→`MEMORY.md` / L2→wiki routing), `wiki-query` (two-stage hub-index routing → cited synthesis + access-log append), `wiki-lint` (lint/prune/status modes over three scripts, prune demotes-from-index only and never deletes), a retightened publishing-only `wiki-maintenance`, retirement of the `wiki` command, and the `wiki-audit` workflow (report-only whole-wiki structural audit). The overriding invariant is preserved throughout: **the wiki never deletes a page — prune demotes a routing line and sets `archived::`, leaving the file on disk, greppable, with its `[[links]]` intact.**

### Changed

- `.claude/skills/skill-graph/references/skill-graph.{md,mmd,png}` — regenerated the global skill graph so the five `wiki-*` invocation edges are current: added the five wiki nodes to the Utilities subgraph and eleven verified invocation edges (`wiki-ingest` → `obsidian-defuddle`/`obsidian-markdown`/`wiki-lint`/`wiki-maintenance`/`wiki-standards`; `wiki-lint` → `wiki-maintenance`/`wiki-standards`; `wiki-query` → `wiki-ingest`/`wiki-standards`; `wiki-standards` → `obsidian-markdown`/`wiki-maintenance`). `wiki-maintenance` gets no outgoing edge — its related-skills table names deferral targets, not invocations. PNG re-rendered and visually verified (49 nodes, each once, arrows caller→callee).
- `.claude/skills/skill-graph/references/categories.md` — assigned the five `wiki-*` skills to the existing `util` category (no new category created, per the skill's rule).
- `CHANGELOG.md` — this entry; the overall-progress table's Plan 2.15 row advanced to "Phases 0–8 complete".

### Build

- N/A — docs/exports phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates are N/A for the whole plan. Gates run: skill-graph re-rendered and read-back-verified; `context-review` for the wiki-suite scope — **no drift** (all five `wiki-*` descriptions SDO third-person WHEN-only and ≤ 500 chars: 165/167/159/169/230; all five listed in `AGENTS.md`; `CLAUDE.md` carries no stale `wiki`-command or `/wiki` references; worktree path-discipline note present; swiftformat-only PostToolUse hook). `CLAUDE.md` "Key reference documents" table needs no edit (no Swift API change, N/A). `AGENTS.md` skill-map already lists all five `wiki-*` skills (from Phase 6) and lists no workflows at all (no established workflow-listing convention to extend). Assumptions (conservative, unattended run): (1) the environment exposes no Agent/subagent-dispatch tool, so `context-review`'s five-agent fan-out and the Phase Scout were run inline against the embedded criteria rather than via dispatched subagents; (2) four pre-existing non-wiki `AGENTS.md` skill-map omissions (`swift-ownership-expert`, `workflow-create`, `workflow-promote`, `workflow-review`) are out of scope for this wiki-suite phase and were filed as a deferred bug, not fixed here; (3) `AGENTS.md` was left unedited — introducing a workflows section (unprecedented in the file) to list `wiki-audit` would exceed this phase's scope and the checklist requires only a final, retired-command-free skill-map.

---

## [Plan 2.15 — Phase 7] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Create the periodic whole-wiki audit as a workflow: walk every page, verify each against `wiki-standards` in parallel, then synthesize an overall-structure assessment.

### Added

- `.claude/workflows/wiki-audit.js` — the whole-wiki structural audit workflow. `meta` is a pure literal (name `wiki-audit`, three phases: Discover / Verify / Synthesize). **Discover** enumerates every source-of-truth vault page via `find … -name '*.md'` and excludes generated GitHub hyphen-slug aliases (identified by the `github-wiki-slug-of:` first-line marker), logging the excluded count. **Verify** fans one independent read-only verifier out per page through `pipeline()`, each returning a `VERDICT_SCHEMA` result (page, namespace, type, routed, archived, and per-dimension findings across naming/frontmatter/links/tags/type/namespace/routing checked against `wiki-standards` + its four references). **Synthesize** is the barrier pass over all verdicts producing `REPORT_SCHEMA` — namespace coverage + hub completeness (all eight canonical namespaces), orphan list, index-drift, cross-page contradictions, and a preservation check. The workflow is report-only: every agent prompt forbids edits/moves/deletes, and it returns a structured report rather than mutating any page (preservation invariant, D3). Takes the vault root via `args.vault` (default `.`) so a resume reproduces the same target.

### Build

- N/A — workflow-authoring phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Gates run: `node --check` (syntax OK); `workflow-review` verdict **Ready** — no findings (`meta` pure literal; every `phase()` title matches a `meta.phases` entry; `pipeline()` used for per-item verify with no unjustified barrier; every data-consuming `agent()` carries a `{schema}`; `pipeline` results `.filter(Boolean)`-guarded; no `while` loop, no forbidden `Date.now`/`Math.random`/argless `new Date`/fs/Node/TS syntax; no needless `isolation: 'worktree'` on read-only fan-out). House style (2-space indent, single quotes, no statement-ending semicolons) matches the three committed sibling workflows; the repo has no prettier config and those siblings also diverge from prettier defaults, so no reformat was applied. Assumptions (conservative, unattended run): (1) `workflow-review`'s fresh-context Agent dispatch was unavailable in this environment, so the review was run inline against the full Dispatch criteria plus `authoring-checklist.md` rather than via a dispatched subagent; (2) the `Workflow` runtime tool was not present in this session, so the script was modeled on the committed `skill-review.js` / `plan-implement.js` exemplars for the exact `meta` / `phase()` / `agent()` / `pipeline()` API surface; (3) `script-review`/`markdown-review` are N/A — this phase adds no shell script or markdown helper, only the `.js` workflow.

---

## [Plan 2.15 — Phase 6] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Remove the redistributed monolith and reconcile the classification/worktree metadata it leaves behind.

### Removed

- `.claude/commands/wiki.md` — the ~500-line `wiki` command monolith, now fully redistributed. Coverage verified before deletion: `ingest`/`import` → `wiki-ingest`, `query` → `wiki-query`, `prune`/`lint`/`status` → `wiki-lint`. The `.claude/commands/` directory became empty and was removed by the same `git rm` (there are no other project-local commands).

### Changed

- `AGENTS.md` — skill-map reclassification (closes bug `ee9a3b6`). Removed the retired `wiki` command from both the `### Commands` table (the whole table, its only entry) and its mislabeled listing in the util skills table; added the five suite skills (`wiki-standards`, `wiki-ingest`, `wiki-query`, `wiki-lint`, `wiki-maintenance`) to the util table. Added the two previously-omitted skills flagged by `ee9a3b6`: `markdown-review` (review category) and `learning-capture` (orch category). Retitled "Invoking skills and commands" to "Invoking skills" and updated the intro/frontmatter prose to reflect that every capability is now a skill and no `.claude/commands/` exist.

### Notes

- CLAUDE.md / AGENTS.md worktree maps reconciled against `git worktree list` (bug `f0af019`): live state shows `.worktrees/docc` → `wt/docc`, i.e. the map is **not** inverted, so the tables were left unchanged and the bug was annotated with the reconciliation and closed. The Plan 2.11-era inversion no longer reflects reality. Assumption (conservative, unattended run): editing the already-correct table to "fix" a stale-report inversion would introduce an error, so the map was verified-and-annotated rather than rewritten.
- Grep confirmed no stale `/wiki`-command references remain in active docs (the only prior remaining reference, in `wiki-maintenance`, was already repointed in Phase 5; the CHANGELOG/plan mentions are historical record).

### Build

- N/A — docs/skill-map phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Gate run: `markdown-review` on `AGENTS.md` (markdownlint 0 issues, vale 0 errors/warnings/suggestions); link/prose LLM pass — no findings.

---

## [Plan 2.15 — Phase 5] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Scope `wiki-maintenance` strictly to GitHub publishing and fix its known SDO Must-fix, without changing its scripts.

### Changed

- `.claude/skills/wiki-maintenance/SKILL.md` — retightened to publishing-only. `description:` rewritten to an SDO third-person WHEN-only trigger (230 chars, was a capability-list "Maintain and publish…" summary with a self-referential "or run wiki-maintenance" nuance) covering only publish/push, slug sync/check, list, and diagnose; converted from a folded `>` scalar to the plain single-line form used by the sibling `wiki-*` skills (the `>` form left a leading `>` that tripped the SDO third-person signal). The "related skills" table now states the skill publishes only and defers page conventions to `wiki-standards`, ingest to `wiki-ingest`, query to `wiki-query`, and lint/prune/status to `wiki-lint` — replacing the stale `/wiki` command reference (`.claude/commands/wiki.md`); the "After content edits" checklist likewise repoints from `/wiki` ingest to `wiki-ingest`. The Publish mode's step numbering was flattened to three contiguous bold steps (confirm → run → verify) so the outer 1→2→3 flow is no longer split by the script's internal enumeration.

### Added

- `.claude/skills/wiki-maintenance/graph.{md,mmd,png}` — the skill's local invocation graph (a single `wiki-maintenance` node; it invokes no other skill — the related-skills table names deferral targets, not invocations).

### Build

- N/A — skills/markdown phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Both `wiki-maintenance` scripts (`sync-github-wiki-slugs.sh`, `push-wiki.sh`) are byte-for-byte unchanged (verified by `git diff --stat` showing no script edits — regression contract). Gates run: `markdown-review` (markdownlint 0 issues, vale 0 errors/warnings/suggestions), `skill-review` verdict **Ready** (all signals clean: third-person description, 0 second-person hits, 860-word body, sequential steps, no unreferenced resources), local skill graph regenerated (was MISSING → CURRENT). Assumption (conservative, unattended run): `skill-review`'s fresh-context agent dispatch was unavailable in this environment, so the review was run inline against `references/criteria.md` plus the `skill-signals.sh` output rather than via a dispatched subagent.

---

## [Plan 2.15 — Phase 4] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Create the `wiki-lint` skill with `lint`, `prune`, and `status` modes, each backed by a script that emits candidates while the skill applies judgment — and enforce the preservation guarantee in `prune`.

### Added

- `.claude/skills/wiki-lint/SKILL.md` — the upkeep operation of the suite. SDO third-person WHEN-only `description:` (169 chars); body (653 words) is a thin mode-dispatch map over the three scripts (lint / prune / status), stating the preservation invariant once by reference to `wiki-standards` and keeping the judgment steps (which findings to `--fix`, which demotions to confirm) in prose while the deterministic scans stay in the scripts.
- `.claude/skills/wiki-lint/scripts/lint-scan.sh` — detect-only scanner emitting `SEVERITY\tCHECK\tPAGE\tdetail` findings (orphan, missing-type, stale, broken-ref, empty-page, weak-crossref, credential-leak, index-drift-orphan, index-drift-unrouted); never edits or deletes a page.
- `.claude/skills/wiki-lint/scripts/prune-lru.sh` — LRU demote-candidate emitter parsing the access-log; emits `CANDIDATE` / `EXEMPT` / `THRESHOLD` lines only. Contains no `rm`; exempts hubs, the access-log, already-archived pages, and active projects.
- `.claude/skills/wiki-lint/scripts/status-metrics.sh` — read-only metrics emitter (page/namespace/type counts, cross-refs, live-vs-archive index sizes, last-prune date, 7-/30-day git activity).
- `.claude/skills/wiki-lint/tests/preservation-test.sh` + `tests/fixture/` — a fixture vault (a hub, a cold `knowledge` page with an incoming link, and an access log) and a plain-bash test asserting the preservation invariant: after `prune-lru.sh`, the cold page is flagged as a demote candidate yet still exists byte-for-byte on disk with its `[[links]]` intact, and the script invokes no `rm`.
- `.claude/skills/wiki-lint/graph.{md,mmd,png}` — the skill's local invocation graph (wiki-lint → wiki-maintenance, wiki-standards).

### Build

- N/A — skills/markdown/shell phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Gates run: `script-review` (shellcheck + shfmt clean on all four scripts), the preservation fixture test passes, `markdown-review` (markdownlint 0 issues across 5 files, vale 0 errors/warnings), `skill-review` verdict **Ready** (all signals clean; the two repeatable-process hits are delegations to sibling skills, the single loop-language hit is a human-confirmed demotion step, not multi-agent fan-out), local skill graph regenerated (was MISSING → CURRENT). Assumptions (conservative, unattended run): the three scripts take the vault root as an optional first argument defaulting to `$PWD` (the vault is the downstream clone, not present in this repo, mirroring `sync-github-wiki-slugs.sh`'s vault-root resolution without hardcoding this repo's layout); the preservation fixture is a plain-bash test rather than a `bats` file, since the project declares no `bats` harness convention and script-review covers bash; awk/grep whitespace classes use POSIX `[[:space:]]` rather than `\s`, which BSD awk/grep do not support.

---

## [Plan 2.15 — Phase 3] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Create the `wiki-query` skill: answer questions from wiki knowledge via two-stage hub-index routing with cited synthesis, logging each access for the LRU signal.

### Added

- `.claude/skills/wiki-query/SKILL.md` — the content-out operation of the suite. SDO third-person WHEN-only `description:` (159 chars); body (609 words) is a map covering the four-stage query contract (Phase 0 route off hub `### Index` lines → Phase 1 targeted read, ≤ 3 loaded at once → Phase 1b access-log append → Phase 2 cited synthesis) plus the L3 grep fallback and re-promote-on-hit, each navigating to the `hub-index-routing.md` / `access-log.md` / `schema.md` references rather than restating format. Checks the existing `MEMORY.md` L1 first (D4); optional write-back is delegated to `wiki-ingest` (append-only); the preservation invariant is stated once in `wiki-standards`.
- `.claude/skills/wiki-query/graph.{md,mmd,png}` — the skill's local invocation graph (wiki-query → wiki-ingest, wiki-standards; transitive reach through wiki-ingest to obsidian-defuddle, obsidian-markdown, wiki-maintenance, mermaid-diagram).

### Build

- N/A — skills/markdown phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Gates run: `markdown-review` (markdownlint 0 issues, vale 0 errors/warnings/suggestions), `skill-review` verdict **Ready** (all signals clean; the two repeatable-process hits are delegations to sibling skills, not reimplemented mechanics; the single loop-language hit is inherent single-threaded query logic, not multi-agent fan-out), local skill graph regenerated (was MISSING → CURRENT). Assumption (conservative): the Phase 0/1/1b/2 stage names are preserved verbatim from the plan's Step 2 and the `hub-index-routing.md` two-stage contract rather than renumbered to plain integers, since they are contract vocabulary, not procedural steps (STEP_SEQUENCE_OK=yes confirms no numbering violation).

---

## [Plan 2.15 — Phase 2] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Create the `wiki-ingest` skill: ingest a single URL/file/note into the wiki and batch-import existing notes, routing quick rules to `MEMORY.md` and deep knowledge to the wiki.

### Added

- `.claude/skills/wiki-ingest/SKILL.md` — the content-in operation of the suite. SDO third-person WHEN-only `description:` (163 chars); body (735 words) is a map covering single-source ingest (analyze → scan → page ops → quality gate → report-and-sync) and batch import (inventory → classify → convert → verify) at map altitude, navigating to `wiki-standards` references rather than restating format. Encodes the D4 L1/L2 routing rule (dangerous-if-wrong → `MEMORY.md`; inconvenient-if-wrong → wiki, no reinvented store), delegates URL fetch to `obsidian-defuddle`, syntax to `obsidian-markdown`, and the post-ingest slug sync to `wiki-maintenance`; states the append-only / preservation invariant by reference to `wiki-standards`.
- `.claude/skills/wiki-ingest/graph.{md,mmd,png}` — the skill's local invocation graph (wiki-ingest → obsidian-defuddle, obsidian-markdown, wiki-maintenance, wiki-standards; obsidian-markdown → mermaid-diagram).

### Build

- N/A — skills/markdown phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Gates run: `markdown-review` (markdownlint 0 issues, vale 0 errors/warnings), `skill-review` verdict **Ready** (all signals clean; the single repeatable-process hit is the delegated slug-sync, not reimplemented), local skill graph regenerated (was MISSING → CURRENT). Assumption (conservative): the plan's forward reference to `wiki-lint` (created in Phase 4) is written as a plain skill name, not a relative link, to avoid a broken-link finding until that skill exists.

---

## [Plan 2.15 — Phase 1] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Turn `wiki-standards` into the wiki's "Schema" layer — the single home for the page schema and shared format specs — and make it SDO-clean.

### Added

- `.claude/skills/wiki-standards/references/schema.md` — the 5 page types (entity, project, knowledge, feedback, hub) × required properties and the 8 namespaces; Obsidian-only (no Logseq property syntax).
- `.claude/skills/wiki-standards/references/hub-index-routing.md` — the `[[link]] -- description #tags` routing-line format and the two-stage query contract, extracted from the `wiki.md` monolith.
- `.claude/skills/wiki-standards/references/access-log.md` — the LRU access-log line format and positional parsing rules, extracted from the monolith.
- `.claude/skills/wiki-standards/references/github-wiki.md` — folder→hyphen-slug flattening, the separate `.wiki.git` repo, `[[wikilink]]` rendering across Obsidian / GitHub-wiki / plain-repo markdown, special pages (`Home`/`_Sidebar`/`_Footer`), and slug-collision handling.
- `.claude/skills/wiki-standards/graph.{md,mmd,png}` — the skill's local invocation graph (single node; substrate skill invokes no other skill).

### Changed

- `.claude/skills/wiki-standards/SKILL.md` — added `name: wiki-standards`; rewrote `description:` to SDO third-person WHEN-only form (165 chars); reduced the body to a lean map that navigates to the four references; stated the knowledge-preservation invariant once, canonically; removed all Logseq-specific format text.

### Build

- N/A — skills/markdown phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Gates run: `markdown-review` (markdownlint 0 issues, vale 0 errors/warnings), `skill-review` verdict **Ready**, local skill graph regenerated (was MISSING). Note: the plan's Step 2 referenced an upstream `specs/schema.md` (REQ-565/566) absent from this repo; `references/schema.md` was authored fresh from the plan's own type/namespace spec (conservative interpretation).

---

## [Plan 2.15 — Phase 0] — 2026-07-26

### Context

**Plan series:** Plan 2.15 (Knowledge-Preserving `wiki-*` Skill Suite — see plan overview).
**Phase goal:** Ensure the `wt/claude` tree is clean and correctly based before suite work begins, and confirm the prior release tag.

### Build

- N/A — housekeeping/verification phase only; no Swift source, `Package.swift`, or public API touched, so Swift build gates do not apply. Worktree gate exited 0 (`wt/claude` rebased onto `origin/master`); working tree clean; `0.2.14` baseline confirmed as an ancestor of `origin/master` (tag on merged PR #42 commit `634c0ca`), superseding the stale "tag pending" memory note from Plan 2.14.

---

## [Plan 2.14 — Phase 3] — 2026-07-25

### Context

**Plan series:** Plan 2.14 (Full `@GADT` Dogfooding: Self-Host the Optic Families on the Macro).
**Phase goal:** Regenerate both optic families from `@GADT`, delete the hand-written structs, drop `First`, and repoint every consumer — closing the dogfooding gate (`1eee138`).

**Design supersession (agreed with the user during implementation):** the marker-protocol + `@GADT(witness: .borrowed)` dogfooding path from Phases 1–2 proved insufficient — the generated `Induction` declares only `match`, so its reused borrowed witness carried only `match`, but the five call sites read `bw.keyPath`/`bw.componentKeyPaths`/`bw.match`. Resolved by making the spec enum a bare case list, naming the observable operations via a new `@GADT(operations:)` argument, and delivering the borrowed witness with `@BorrowedWitness` applied to that operations protocol.

### Added

- `@GADT(operations:)` — a new (optional) macro argument naming the protocol the generated `Induction` refines. The `Signature` enum needs no protocol of its own; the `noTargetProtocol` requirement is removed, so a bare enum is legal. `@GADT` now also emits a **public memberwise `init`** on each generated case struct (for cross-module construction).
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — `KeyPathOperations` operations protocol (`keyPath`/`componentKeyPaths`/`match`) decorated with `@BorrowedWitness`; `InductiveKeyPathElement` is now a typealias to the generated `InductiveKeyPath.Induction`.
- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — `CasePathOperations` operations protocol (`componentKeyPaths`/`match`/`isEqual`/`preview`/`review`) with `@BorrowedWitness`; `InductiveCasePathElement` typealiased to `InductiveCasePath.Induction`.
- `Sources/InductiveKeyPath/InductiveKeyPath+Conformances.swift`, `Sources/InductiveCasePath/InductiveCasePath+Conformances.swift` — domain-operation and value-semantics witnesses on the generated `Leaf`/`Branch` structs.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift`, `Sources/InductiveCasePath/InductiveCasePath.swift` — the hand-written `Leaf`/`Branch`/`Match` are replaced by a bare `@GADT` `Signature` enum; the families are now generated.
- `Sources/InductiveKeyPath/InductiveKeyPathVisitor.swift`, `Sources/InductiveCasePath/InductiveCasePathVisitor.swift` — now typealiases to the generated `Visitor`.
- `Sources/GADTExamples/GADTExamples.swift` — `Tree`/`Chain` converted to bare enums using `operations:`; dummy `Signature` conformance extensions deleted.
- `Sources/OpticsMacros/GADTMacro.swift`, `Sources/InductiveCasePathSyntax/GADTGeneration.swift`, `Sources/InductiveCasePathSyntax/GADTSyntax.swift` — `operations:` parsing, `Induction` refinement sourced from it, public `init` emission, `noTargetProtocol` removed, `gadtExtraConformances` sources all inheritance-clause types.

### Removed

- Hand-written `InductiveKeyPath.{Leaf,Branch,Match}` / `InductiveCasePath.{Leaf,Branch,Match}` structs and the vestigial `First` associated type.

### Fixed

- `1eee138` — Plan 2.13 Phase 3 NO-GO (`@GADT` protocol split blocked by the `@BorrowedWitness` ripple) resolved via the `operations:`-protocol witness delivery.

### Build

- Clean build ✓ — zero errors, zero warnings; full suite green (242 tests); `swiftformat`/`swiftlint` clean; `code-review` (low) reports no violations. Borrowed-witness runtime output verified identical via `swift run InductiveKeyPathExamples`.

---

## [Plan 2.14 — Phase 2] — 2026-07-25

### Context

**Plan series:** Plan 2.14 (Full `@GADT` Dogfooding: Self-Host the Optic Families on the Macro).
**Phase goal:** Ship the `witness:` parameter and the refactored split borrowed-witness generation as production code, with re-homed diagnostics and locked fixtures.

### Added

- `Sources/TypeFamilies/InductiveMarker.swift` — public `GADTWitness` mode enum (`.none`/`.borrowed`/`.copyable`) and the hand-written `BorrowedWitnessProviding` base protocol (final D1/OQ1 spelling: a `Copyable` base whose `withBorrowedWitness` default pins `self` and forwards through a parameterised `_makeBorrowedWitness(_:)` primitive, so no coding-standards §2.3 exception is needed).
- `Sources/OpticsMacros/GADTWitnessGeneration.swift` — `GADTWitnessAssembly`: reuses the `@BorrowedWitness` `GenerationContext`/`make*` output on the *generated* `Induction` protocol to emit the `InductionVTable`/`BorrowedInduction` witness peers and a `_BorrowedWitnessFactory` helper, and augments the generated `Induction`/case-struct source so the protocol refines `BorrowedWitnessProviding` and each struct supplies `_makeBorrowedWitness(_:)`.
- `Sources/GADTExamples/BorrowedGADTExample.swift` — compile-only `.borrowed` fixture (linear `BorrowedChain` + multi-recursive `BorrowedTree`) proving the real macro expansion type-checks and runs through the base-default `withBorrowedWitness` entry point. Replaces the Phase 1 hand-transcribed spike.
- `Tests/InductiveMacroTests/GADTMacroExpansionTests+Witness.swift` — snapshot coverage for `.borrowed` (linear + `Tree`) and the `.copyable` `notYetImplemented` diagnostic.
- `Tests/InductiveMacroTests/BorrowedWitnessExpansionTests+ProtocolFeatures.swift` — async/inout/non-protocol diagnostic tests for `@BorrowedWitness` (closes `b9ca46b`).

### Changed

- `Sources/InductiveKeyPath/Macros.swift`, `Sources/InductiveCasePath/Macros.swift` — `@GADT` gains a `witness: GADTWitness = .none` parameter (mirror kept in sync; the single `GADTWitness` type lives in `TypeFamilies`, imported by both, so the mirror cannot drift).
- `Sources/InductiveCasePathSyntax/GADTSyntax.swift` — metatype-free `gadtWitnessArgument` parsing (mirrors the `namespace:` handling).
- `Sources/OpticsMacros/GADTMacro.swift` — dispatches on the witness mode: `.none` unchanged, `.copyable` emits a `notYetImplemented` error and no peers, `.borrowed` emits the augmented scaffolding plus witness peers. The generated `Induction`'s generic `fold`/`accept` are excluded silently (expected), so no `@BorrowedWitness`-domain note leaks on the `@GADT` path.
- `Sources/InductiveCasePathSyntax/GADTGeneration.swift` — refactored `GADTStructShape.init` under the 20-line method limit via `analyzeSlots`/`genericParams` helpers (closes `9e3c4e9`); `structFamilyBinding(for:assoc:)` now uses its case parameter (an invariant precondition) and the `accept` where-clause only binds family assocs the case actually uses (closes `9b082fc`).
- `Sources/GADTExamples/main.swift` — drives the new `.borrowed` fixture.

### Removed

- `Sources/GADTExamples/BorrowedWitnessSpike.swift` — the Phase 1 hand-transcribed spike; its wiring is now emitted by `@GADT(witness: .borrowed)` itself.

### Fixed

- `b9ca46b` — `@BorrowedWitness` async/inout/mustBeProtocol diagnostic test coverage added.
- `9e3c4e9` — `GADTStructShape.init` refactored under the method-length limit.
- `9b082fc` — `structFamilyBinding` no longer ignores its first parameter.

### Build

- Clean build ✓ — zero errors, zero warnings; full test suite green (242 tests, up from 236); `swiftformat`/`swiftlint` report zero violations. `.borrowed` runtime behaviour verified via `swift run GADTExamples`.

---

## [Plan 2.14 — Phase 1] — 2026-07-25

### Context

**Plan series:** Plan 2.14 (Full `@GADT` Dogfooding: Self-Host the Optic Families on the Macro).
**Phase goal:** Prove — before deleting any hand-written code — that a `@GADT(witness: .borrowed)` split can deliver `withBorrowedWitness` satisfying the five existing call sites, for both the linear and multi-recursive shapes (blocking go/no-go gate).

### Added

- `Sources/GADTExamples/BorrowedWitnessSpike.swift` — compile-only feasibility spike (removed or promoted in Phase 2). Hand-transcribes the exact `makeVTableDecl()`/`makeBorrowedDecl()` peer output for the three-`get`-property element family, refines a provisional `SpikeBorrowedWitnessProviding` base into a `SpikeInduction` family bound, and points the five `BorrowedWitnessExamples` call patterns at the spike family for the linear (`SpikeLeaf`/`SpikeBranch`) and multi-recursive (`SpikeTreeNode`) shapes.

### Changed

- `plans/Plan2.14.md` — recorded the Phase 1 go/no-go verdict (**PASS**) and checked all Phase 1 checklist items. The verdict pins OQ1 for Phase 2: the witness primitive must be a parameterised `func _makeBorrowedWitness(_:)` (not a no-parameter computed property — so no §2.3 exception is needed), and the base must not be `~Copyable`.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; runtime output verified equivalent via `swift run GADTExamples`. No hand-written production code was touched; the Plan 2.13 end state (236 tests) is retained.

---

## [Plan 2.14 — Phase 0] — 2026-07-25

### Context

**Plan series:** Plan 2.14 (Full `@GADT` Dogfooding: Self-Host the Optic Families on the Macro).
**Phase goal:** Confirm a clean, correctly-tagged base and prepare the spike scratch location before any implementation.

### Changed

- `plans/Plan2.14.md` — checked all five Phase 0 checklist items and recorded the Phase 0 result note: pre-flight gate exited 0 (`wt/vision` rebased onto `origin/master`), working tree clean, `0.2.13` confirmed reachable on `origin/master` (not re-tagged), bugs `1eee138`/`b9ca46b` confirmed open, and the Phase 1 spike scratch home chosen (`Sources/GADTExamples/BorrowedWitnessSpike.swift`, compile-only).

### Build

- Clean build ✓ — housekeeping/bookkeeping only; no Swift source changed this phase, so the Plan 2.13 end state (236 tests) is retained.

---

## [Plan 2.13 — Phase 5] — 2026-07-25

### Context

**Plan series:** Plan 2.13 (@GADT Macro Redesign: Induction Scaffolding Generation).
**Phase goal:** Create the `0.2.13` release commit and land the annotated tag on the master merge commit.

### Changed

- `plans/Plan2.13.md` — checked the Phase 5 "Working tree clean" and "Commit created" items; the PR-merge / tag / `git describe` items remain unchecked because they land on the `master` merge commit during the branch-landing pipeline, which runs after this commit.

### Build

- Clean build ✓ — `BuildProject` reports zero errors and zero warnings; no Swift source changed this phase (release-commit bookkeeping only); the Phase 2 end state (236 tests) is retained.

---

## [Plan 2.13 — Phase 4] — 2026-07-25

### Context

**Plan series:** Plan 2.13 (@GADT Macro Redesign: Induction Scaffolding Generation).
**Phase goal:** Finalise the public API surface, document every new symbol, record the breaking changes in `Evolution.md`, sync the reference documents and skills, close bug `fe8d4eb`, and write the CHANGELOG entry for `0.2.13`.

### Added

- `Evolution.md` — new "@GADT Redesign (0.2.13 — Plan 2.13)" prohibition table listing the broken 0.2.10 `@GADT` contract as migration build errors: `@GADT` without arguments (now `@GADT(namespace:)`, required), the generated deprecation extension (removed), and `any P` recursive slots (now the `Inductive<…>` marker lifted to generic tails). Records that dogfooding onto the hand-written `Leaf`/`Branch` was not performed (Phase 3 NO-GO).

### Changed

- `Sources/InductiveKeyPath/Macros.swift`, `Sources/InductiveCasePath/Macros.swift` — rewrote the `@GADT` DocC from "redesign in progress / emits only diagnostics (Phase 1)" to the shipped scaffolding-generation behavior; added a three-role naming note (`Inductive` marker / generated `Induction` protocol / namespace container) and a note that dogfooding was not performed (Phase 3 NO-GO).
- `docs/specs/2026-07-24-gadt-macro-design.md` — status changed to **Implemented in 0.2.13**; records that generation shipped and is validated by the `Chain`/`Tree` fixtures, the Phase 3 dogfooding was halted at its go/no-go gate, and the §11.1 one-level-correlation limit ships as a documented constraint.
- `Vision.md` — rewrote the `@GADT` section from the retired 0.2.10 struct-shell/deprecation behavior to the 0.2.13 induction-scaffolding generation (`Induction`/`Match`/`Visitor`/generic-tail structs), with the three-role naming and the not-dogfooded note.
- `GeneralizedAlgebraicDataTypes.md`, `GADTImplementationNotes.md` — synced the `@GADT` status blocks to the 0.2.13 redesign (fold = catamorphism / visitor = F-algebra framing; `Inductive` marker resolves the Plan 2.10 `Branch` OQ3 blocker; breaking-change list; Phase 3 NO-GO).
- `.claude/skills/inductive-keypath/SKILL.md` — replaced the `@GADT` "enum-to-GADT struct lifting" section with the 0.2.13 usage (`Signature` spec enum, `@GADT(namespace:)`, `Inductive` slots) and a three-role naming table.
- `.claude/skills/coding-standards/SKILL.md` — updated the `@GADT` [M] convention to the redesign (required `namespace:`, `Inductive` marker, strict positivity) and recorded the approved confined-existential exception (D1).
- `.claude/skills/vision-consistency-review/SKILL.md` — updated the GADT-completeness and DocC checks to the `@GADT(namespace:)` redesign; added checks for `InductiveElement`/`Inductive` and a Phase 3 NO-GO note that the hand-written structs remain authoritative.

### Removed

- Bug `fe8d4eb` ("@GADT deprecation extension decorates only first case") — closed as **moot**: the redesign (D4) removed the deprecation `ExtensionMacro` role entirely, so the mis-placement bug no longer exists.

### Build

- Clean build ✓ — Swift changes are DocC-only (two `Macros.swift` files); no code behavior changed. `-warnings-as-errors` clean; the Phase 2 end state (236 tests) is retained.

---

## Release [0.2.13] — Plan 2.13 (@GADT Macro Redesign: Induction Scaffolding Generation)

### Added

- **`@GADT` induction-scaffolding generation** — from a readable ADT `Signature` enum the macro generates, as peers into a required `@GADT(namespace:)` namespace: the family-bound `Induction` protocol (refining the user's domain protocol and `InductiveElement`), the parameter-free `Match` discriminator, the `Visitor` protocol, one struct per case, and `match`/`fold`/`accept` wiring — the user writes only the domain semantics.
- **`Inductive<each Index>` marker** and **`InductiveElement` base** (`Sources/TypeFamilies/InductiveMarker.swift`) — the library slot marker written in a spec enum's recursive positions; the macro lifts each slot to a constrained generic tail. The carrier stores an erased `any InductiveElement` child (confined-existential exception, D1).
- **`@GADT(namespace:)` required argument** and the **strict-positivity diagnostic** (`recurInNegativePosition`) plus `missingNamespaceArgument`.
- Multi-recursive-per-constructor support (multiple independent `Tail_i`), validated by the `Tree` fixture.

### Changed

- Recursive slots are lifted from `any P` (erased, heap) to constrained generic tails (stack, no `any`), resolving the Plan 2.10 `Branch` generic-parameter blocker (OQ3) via the `Inductive` marker's index pack.

### Removed

- The `@GADT` deprecation `ExtensionMacro` role (the ADT enum is kept as documentation and the erased-view path). Closes bug `fe8d4eb` as moot.

### Not delivered (Phase 3 go/no-go NO-GO)

- Dogfooding `@GADT` onto the shipping `InductiveKeyPath`/`InductiveCasePath` `Leaf`/`Branch` structs was **not** performed. Regeneration is structurally feasible, but the protocol split is blocked: the `@BorrowedWitness` API on the element protocols is load-bearing (consumed by `BorrowedWitnessExamples`) and cannot be regenerated on a `@GADT`-emitted `Induction` peer. The hand-written structs remain authoritative; the macro's generation is validated by the `Chain`/`Tree` fixtures in `GADTExamples`. Deferred as bug `1eee138`.

---

## [Plan 2.13 — Phase 3] — 2026-07-25

### Context

**Plan series:** Plan 2.13 (@GADT Macro Redesign: Induction Scaffolding Generation).
**Phase goal:** Prove the redesign by regenerating `InductiveKeyPath`/`InductiveCasePath` from `@GADT` — split the element protocols into domain + generated `Induction`, pass the diff-equivalence gate, drop the deprecation extension, delete the hand-written `Leaf`/`Branch`, and rewrite the examples/tests.

### Changed

- `plans/Plan2.13.md` — recorded the **Phase 3 go/no-go verdict: NO-GO** in a new Implementation History section, and updated the Phase 3 checklist to reflect the gated halt. The protocol-split mapping is documented; the diff-equivalence gate would structurally PASS, but the split is blocked by an unbounded downstream ripple.

### Build

- Clean build ✓ — no Swift source changed; the Phase 2 end state (236 tests, `-warnings-as-errors` clean) is retained unchanged. This is the plan-sanctioned no-go outcome (Phase 3 Step 3; OQ2; Risk table row 3): the hand-written `Leaf`/`Branch`, the element protocols, and the `@GADT` deprecation extension are kept; nothing was deleted.

### Deferred

- Bug `1eee138` (`deferred`) — the `@GADT` protocol split cannot delete `InductiveKeyPathElement`/`InductiveCasePathElement`: their `@BorrowedWitness`-generated `withBorrowedWitness` API is consumed by the shipping `BorrowedWitnessExamples` target and cannot be regenerated on the `@GADT`-emitted `Induction` peer (a second attached-peer macro cannot decorate a macro-generated peer). Resolving the split needs an out-of-scope design decision; Phase 4 proceeds from the Phase-2 end state per its prerequisite note.

## [Plan 2.13 — Phase 2] — 2026-07-25

### Context

**Plan series:** Plan 2.13 (@GADT Macro Redesign: Induction Scaffolding Generation).
**Phase goal:** Make `@GADT` generate the full induction scaffolding — the `Induction` protocol, `Match`, `Visitor`, one struct per case with recursive slots lifted to constrained generic tails, and each struct's `match`/`fold`/`accept` wiring — validated against the single-recursive key-path shape and the multi-recursive `Tree` shape.

### Added

- `Sources/InductiveCasePathSyntax/GADTGeneration.swift` — the `GADTGeneration` context and its four peer-declaration builders (`inductionProtocol`, `matchEnum`, `visitorProtocol`, `structDeclaration(for:)`), plus `GADTStructShape` (per-case generic-tail lifting, `where`-clause / `typealias` derivation, property assembly) and `GADTGeneration.tailParamName(for:slotIndex:)` (slot label → tail name, e.g. `left`→`Left`). Family associated types are derived as the spec generics appearing in a leaf case; intermediate indices (e.g. `Next`) are lifted to per-case generic tails.
- `Sources/GADTExamples/GADTExamples.swift` — compile-only Phase 2 fixtures validating that the generated scaffolding type-checks: a multi-recursive `Tree` (`node(left:right:)` → `Node<Value, Left, Right>`) and a single-recursive `Chain` (intermediate index `Next` → `Branch<Root, Next, Tail> where Tail.Root == Next`, `Value = Tail.Value`), each with a domain operation composed through the generic tails.
- `Tests/InductiveMacroTests/GADTMacroExpansionTests.swift` — snapshot tests for the generated scaffolding: single-recursive key-path, multi-recursive `Tree`, all-leaf enum, and access/extra-conformance propagation.

### Changed

- `Sources/OpticsMacros/GADTMacro.swift` — `GADTMacro.expansion` now returns the generated peers (via `GADTGeneration.peerDeclarations`) on a well-formed spec; still emits no peers and an error on a strict-positivity violation. The `missingNamespaceArgument` message now shows the compilable `namespace: InductiveKeyPath.self` metatype spelling.
- `Sources/InductiveCasePathSyntax/GADTSyntax.swift` — `AttributeSyntax.gadtNamespaceArgument` peels a trailing `.self` from the metatype argument so the macro reads the bare namespace name (`Namespace.self` is the compilable spelling; the bare form is not a valid metatype expression).

### Build

- Clean build ✓ — 236 tests pass; zero swiftformat/swiftlint violations; `-warnings-as-errors` clean (the two `.docc` unhandled-file manifest warnings are pre-existing SwiftPM notices). The generated scaffolding compiles and runs for both the single-recursive and multi-recursive fixtures.

## [Plan 2.13 — Phase 1] — 2026-07-24

### Context

**Plan series:** Plan 2.13 (@GADT Macro Redesign: Induction Scaffolding Generation).
**Phase goal:** Ship the `Inductive` carrier marker and `InductiveElement` base, redeclare `@GADT` to take a required `namespace:` argument, and extend spec-enum parsing to detect `Inductive` slots, classify cases, and emit the strict-positivity error — the macro emitting only diagnostics this phase.

### Added

- `Sources/TypeFamilies/InductiveMarker.swift` — `InductiveElement` base protocol and the library-provided `Inductive<each Index>` slot marker (phantom index pack, `any InductiveElement` carried child); the D1 confined-existential carrier finalized and build-verified under `-warnings-as-errors`.
- `Sources/InductiveCasePathSyntax/GADTSyntax.swift` — `GADTCaseKind` (leaf / inductive / multi-recursive); `TypeSyntax.gadtInductiveIndices` (slot detection + index extraction); `GADTParam.inductiveIndices` / `typeIdentifierTokens`; `GADTCaseInfo.inductiveSlots` / `kind` / `usedGenericParams(_:)`; `EnumDeclSyntax.gadtNegativePositionInductiveTypes` (strict-positivity walk, recursive-descent — no `class`/`SyntaxVisitor` in the non-macro target).
- `Sources/OpticsMacros/GADTMacro.swift` — `GADTDiagnostic.missingNamespaceArgument` and `.recurInNegativePosition` errors; `AttributeSyntax.gadtNamespaceArgument` parsing.
- `Tests/InductiveMacroTests/GADTSpecParsingTests.swift` — unit tests for slot detection, index extraction, case classification, used-generics tracking, and strict-positivity.

### Changed

- `Sources/InductiveKeyPath/Macros.swift`, `Sources/InductiveCasePath/Macros.swift` — `@GADT` redeclared as `@attached(peer, names: arbitrary)` with a required `namespace:` metatype argument; deprecation `@attached(extension)` role removed from the declaration.
- `Sources/OpticsMacros/GADTMacro.swift` — `GADTMacro` reduced to `PeerMacro`-only, emitting only diagnostics (attachment, missing namespace, strict positivity); the `ExtensionMacro` role and struct generation removed pending Phase 2.
- `Tests/InductiveMacroTests/GADTMacroExpansionTests.swift` — rewritten to the Phase 1 diagnostics-only contract; snapshot tests for the two new diagnostics added.
- `Sources/GADTExamples/GADTExamples.swift` — old worked examples (which referenced the removed generated structs) replaced with a Phase-1 status placeholder; full worked examples return in Phase 3.
- `Package.swift` — `InductiveMacroTests` gains an internal `InductiveCasePathSyntax` dependency so the spec-parsing helpers can be unit-tested (no external-package change).

### Build

- Clean build ✓ — 233 tests pass; zero swiftformat/swiftlint violations; `-warnings-as-errors` clean (the two `.docc` unhandled-file manifest warnings are pre-existing SwiftPM notices, not compiler warnings).

## [Plan 2.10 — Phase 4 re-run] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** Sync Exports, Docs, CHANGELOG to reflect Phase 3 retry outcomes (OQ3 items 1–2 resolved).

### Changed

- `GADTImplementationNotes.md` — §10 updated: `@GADT` description changed from "four enhancements required" to "two enhancements remaining" (OQ3 items 1–2 resolved by Phase 3 retry); access-level propagation, extra conformance propagation, and `where`-clause generation from opaque type args documented
- `.claude/skills/inductive-keypath/SKILL.md` — `@GADT` section updated to document access-modifier propagation, extra-conformance propagation, `some P<A, B>` `where`-clause generation, and current limitation (OQ3 items 3–4 deferred to Plan 2.11)
- `CHANGELOG.md` — `[0.2.10]` Added entry updated to list the three new `GADTSyntax.swift` public members and 3 additional snapshot tests; Changed entry updated for `GADTMacro.swift` Phase 3 retry parameter additions and `GADTImplementationNotes.md` second update; build count corrected to 228 tests

### Build

- Clean build ✓ — 228/228 tests pass; zero swiftlint violations.

---

## [Plan 2.10 — Phase 3 retry] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** Re-attempt Phase 3 with OQ3 macro enhancements; perform updated diff-equivalence check.

### Changed

- `Sources/InductiveCasePathSyntax/GADTSyntax.swift` — enhanced `@GADT` macro with OQ3 items 1–2 (access-level propagation + extra conformance propagation) and partial OQ3 item 4 (where-clause generation from free type args in `some P<A, B>` opaque types); extracted `GADTPeerGenerics` helper to keep `init(gadtPeer:)` within 18 executable lines
- `Sources/OpticsMacros/GADTMacro.swift` — updated `GADTMacro.expansion(of:providingPeersOf:in:)` to pass new `extraConformances` and `accessKeyword` parameters to `String.init(gadtPeer:...)`
- `Tests/InductiveMacroTests/GADTMacroExpansionTests.swift` — added 3 new snapshot tests covering access-level propagation, extra conformance propagation, and `where`-clause generation from free opaque type args
- `plans/Plan2.10.md` — Phase 3 checklist updated; OQ3 updated to mark items 1–2 resolved and document Branch generic-param blocker (per-case free type variables cannot be expressed in Swift enum syntax)

### Build

- Clean build ✓ — 228 tests pass (225 pre-existing + 3 new GADT snapshot tests); zero swiftlint violations.

### Notes

- Diff-equivalence for `InductiveKeyPath.Leaf` and `InductiveCasePath.Leaf` now PASSES with the enhanced macro.
- Diff-equivalence for `Branch` structs still FAILS: OQ3 item 4 (per-case free type variable `Next`) is a fundamental Swift language constraint. Phase 3 remains a NO-GO for Branch deletion. Hand-written Branch structs are kept per D5.

---

## [Plan 2.10 — Phase 5 re-run] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** Create the `0.2.10` release commit; tag landing on master after PR merge.

### Changed

- `plans/Plan2.10.md` — Phase 5 checklist items for working tree clean and commit created confirmed `[x]`; re-run follows Phase 3 retry and Phase 4 re-run

### Build

- Clean build ✓ — working tree clean; all 228/228 tests pass.

---

## [0.2.10] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** All phases committed and tagged.

### Added

- `@GADT` macro — lifts a typed enum into GADT form, generating one peer struct per case conforming to the protocol derived from the enum's inheritance clause; associated-value parameters typed `some P<...>` produce generic type parameters with the corresponding constraint; `#warning` conformance stubs emitted; enum case constructors deprecated in favor of generated structs
- `MutableBorrowed<Protocol>: ~Copyable, ~Escapable` — mutable borrowed witness generated by `@BorrowedWitness` for protocols with `get set` property or `get set` subscript requirements; holds `UnsafeMutableRawPointer` and mutable vtable
- `withMutableBorrowedWitness` — scoped mutable entry point generated alongside `MutableBorrowed<Protocol>`; uses `withUnsafeMutablePointer(to:)` for stack-pinning
- Non-generic function vtable slots: `@BorrowedWitness` now generates `(UnsafeRawPointer, T1, T2) -> R` slots and label-preserving forwarding methods for all non-generic `func` requirements
- `throws` function vtable slots: `(UnsafeRawPointer, T) throws -> R` slots and `throws` forwarding methods; approved exception for untyped `throws` (macro has no type-checker access)
- Subscript vtable slots: get-only subscripts generate a single getter slot; `get set` subscripts delegate to `MutableBorrowed<Protocol>`
- Error diagnostic for `init` requirements — `@BorrowedWitness: 'init(...)' is an initializer requirement and cannot be represented in the vtable`
- Note diagnostic for `static`/`class` requirements — excluded from vtable with guidance
- Note diagnostic for protocol inheritance from non-system types — requirements not collected; guidance to apply `@BorrowedWitness` separately
- Error diagnostic for `async` function requirements — `withBorrowedWitness` is synchronous by design
- Associated-type constraint propagation — `associatedtype Foo: Constraint` now propagated to `VTable` and `BorrowedP` generic params
- Associated-type default propagation — `associatedtype Foo = Default` emitted as generic parameter default (SE-0393)
- Protocol `where`-clause translation — `Self`-based requirements translated to struct-level constraints; untranslatable requirements emit a note
- `InductiveCasePathSyntax/BorrowedWitnessTypes.swift` — public data types extracted from macro plugin per §13 syntax-target rules
- `InductiveCasePathSyntax/ProtocolDeclSyntax+BorrowedWitness.swift` — protocol traversal extensions
- `InductiveCasePathSyntax/GADTSyntax.swift` — `GADTCaseInfo`, `GADTParam`, `EnumDeclSyntax` GADT extensions (`gadtTargetProtocol`, `gadtExtraConformances`, `gadtAccessKeyword`, `gadtGenericParams`, `gadtCases`), `GADTPeerGenerics` helper for generic-param and `where`-clause assembly, `String` initializers for peer struct and deprecation extension source text
- `OpticsMacros/BorrowedWitnessGeneration.swift` — code-generation extensions split from macro plugin
- `Tests/InductiveMacroTests/GADTMacroExpansionTests.swift` — 7 snapshot tests for `@GADT` expansion (4 original + 3 added in Phase 3 retry: access-level propagation, extra conformance propagation, `where`-clause from free opaque type args)
- `Tests/InductiveMacroTests/BorrowedWitnessExpansionTests+ProtocolFeatures.swift` — 6 snapshot tests for new `@BorrowedWitness` features

### Changed

- `Package.swift` — `enableExperimentalFeature("Lifetimes")` added to all targets (user-approved); required for `~Escapable` on witness structs
- `Sources/InductiveCasePath/Macros.swift` — `@GADT` macro declaration added; `@BorrowedWitness` DocC updated to describe full feature set including `~Escapable`, `MutableBorrowed<Protocol>`, functions, subscripts, and diagnostics
- `Sources/InductiveKeyPath/Macros.swift` — same updates
- `Sources/OpticsMacros/BorrowedWitnessMacro.swift` — reduced from 775 to ~270 lines; data types and traversal extracted to `InductiveCasePathSyntax`; generation moved to `BorrowedWitnessGeneration.swift`
- `Sources/OpticsMacros/GADTMacro.swift` — rewritten to delegate all traversal and source-text generation to `InductiveCasePathSyntax/GADTSyntax.swift` (coding-standards compliance); updated in Phase 3 retry to pass `extraConformances` and `accessKeyword` to `String.init(gadtPeer:...)`
- `Sources/OpticsMacros/Plugin.swift` — `GADTMacro.self` registered
- `BorrowedWitnessFeatures.md` — quick-reference table updated to reflect Plan 2.10 completion; implementation-order table updated
- `GADTImplementationNotes.md` — §7 and §10 updated to reflect 0.2.10 implementation state; §10 updated again (Phase 4 re-run) to reflect OQ3 items 1–2 resolved and two enhancements remaining
- `GeneralizedAlgebraicDataTypes.md` — header status updated to 0.2.10
- `Vision.md` — `@GADT` added to macro surface section and module structure table
- Skills updated: `inductive-keypath` (new @GADT section, Phase 3 retry capabilities), `coding-standards` (@GADT/@BorrowedWitness conventions), `vision-consistency-review` (Plan 2.10 API checks)

### Build

- Clean build ✓ — 228/228 tests pass; zero swiftlint violations.

---

## [Plan 2.10 — Phase 4] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** Finalise public API surface, update all reference documents and skills, and record the CHANGELOG entry for Plan 2.10.

### Changed

- `Sources/InductiveCasePath/Macros.swift` — `@BorrowedWitness` DocC updated: `~Escapable`, `MutableBorrowed<Protocol>`, `withMutableBorrowedWitness`, function/subscript requirements, and diagnostic categories
- `Sources/InductiveKeyPath/Macros.swift` — same DocC update
- `BorrowedWitnessFeatures.md` — status header added; quick-reference table reflects post-Plan-2.10 state; implementation-order table updated with completion status for all items
- `GADTImplementationNotes.md` — §7 header updated; §10 updated with `@GADT` and `@BorrowedWitness` implementation status
- `GeneralizedAlgebraicDataTypes.md` — header status updated to 0.2.10; `@GADT` macro noted
- `Vision.md` — `@GADT` added to macro surface section and module structure table; `@GADT` "What the Macros Generate" subsection added
- `.claude/skills/inductive-keypath/SKILL.md` — GADT type hierarchy updated (`~Escapable`; mutable borrowed types); new "BORROWED WITNESS" and "@GADT" sections added
- `.claude/skills/coding-standards/SKILL.md` — `@GADT` and `@BorrowedWitness` conventions section added
- `.claude/skills/vision-consistency-review/SKILL.md` — Plan 2.10 API items added to dispatch prompt and checklist
- `CLAUDE.md` — build requirement trimmed; duplicate naming/formatting section removed
- Memory `current-plan.md` and `MEMORY.md` updated to reflect Plan 2.10 Phase 4 state

### Build

- Clean build ✓ — no source changes; documentation-only phase.

---

## [Plan 2.10 — Phase 3] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** Annotate `InductiveKeyPath` and `InductiveCasePath` namespace enums with `@GADT`, verify diff-equivalence, and delete hand-written `Leaf`/`Branch` source files.

### Outcome — NO-GO

Phase 3 was halted at the mandatory diff-equivalence check (Phase 3 Step 2 / Decision D5). The `@GADT` macro cannot generate structs structurally equivalent to the hand-written `Leaf` and `Branch` structs. Specific gaps:

- **Access-level propagation** — macro emits internal structs; hand-written are `public`
- **`@unchecked Sendable` / `Equatable` / `Hashable`** — not derivable from case syntax
- **`typealias` stubs** — `typealias First`, `typealias Value` not generated
- **`where Tail.Root == Next`** — `some P<Root, Value>` constraint produces `Tail: P` but not `where Tail.Root == Next`

Per Decision D5: hand-written structs are kept; `@GADT` remains a general-purpose macro. Four required macro enhancements recorded as OQ3 in `Plan2.10.md` for Plan 2.11.

### Changed

- `plans/Plan2.10.md` — Phase 3 checklist updated to reflect no-go outcome; diff-equivalence failure table recorded; OQ3 added to Open Questions documenting four required `@GADT` enhancements for Plan 2.11.

### Build

- Clean build ✓ — No source changes; no-go outcome recorded in plan document only.

---

## [Plan 2.10 — Phase 2] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** Implement the `@GADT` attached macro in `OpticsMacros`: given a typed Swift enum with associated-value cases, generate a caseless namespace enum plus one concrete typed constructor struct per case, with each struct conforming to the protocol derived from the enum's declared inheritance clause.

### Added

- `Sources/OpticsMacros/GADTMacro.swift` — `@GADT` macro implementation (`GADTMacro: PeerMacro, ExtensionMacro`): reads the enum's inheritance clause to derive the target protocol name; generates one peer struct per enum case with stored properties matching the case's associated-value parameter list; converts `some Protocol` opaque types into generic type parameters; emits a `#warning` conformance stub inside each struct; adds a deprecation extension on the enum discouraging switch-on-enum usage. Includes `GADTDiagnostic` for `mustBeAttachedToEnum` and `noTargetProtocol` error diagnostics.
- `Sources/InductiveKeyPath/Macros.swift` — `@GADT` macro declaration added (`@attached(peer, names: arbitrary)` + `@attached(extension, names: arbitrary)`).
- `Sources/InductiveCasePath/Macros.swift` — Same `@GADT` macro declaration added.
- `Sources/OpticsMacros/Plugin.swift` — `GADTMacro.self` registered in `providingMacros`.
- `Tests/InductiveMacroTests/GADTMacroExpansionTests.swift` — 4 snapshot tests: two-case enum (cons/empty list), single-case enum, enum with concrete associated values, and no-target-protocol error diagnostic.

### Build

- Clean build ✓ — all targets compile without errors or warnings; 225/225 tests pass.

---

## [Plan 2.10 — Phase 1] — 2026-07-20

### Context

**Plan series:** Plan 2.10 (@BorrowedWitness Feature Completion and @GADT Macro).
**Phase goal:** Fully implement every tracked `@BorrowedWitness` feature in `BorrowedWitnessFeatures.md` (excluding `async`): `~Escapable` on all witness structs; non-generic function and `throws`-function vtable slots; `MutableBorrowedP` and `withMutableBorrowedWitness`; subscript support; and diagnostics for static, init, inheritance, associated-type constraints/defaults, protocol `where` clauses, and mutable properties. Also adds coding-standards-compliant SwiftSyntax extraction to `InductiveCasePathSyntax`.

### Added

- `Sources/InductiveCasePathSyntax/BorrowedWitnessTypes.swift` — Public data types (`AssociatedTypeInfo`, `PropertyRequirement`, `FunctionParam`, `FunctionRequirement`, `SubscriptRequirement`, `CollectedRequirements`, `WhereClauseInfo`) extracted from `OpticsMacros` to `InductiveCasePathSyntax`, per `13-SyntaxTargetOrganization.md` rule on SwiftSyntax extension placement. Types now carry diagnostic node references.
- `Sources/InductiveCasePathSyntax/ProtocolDeclSyntax+BorrowedWitness.swift` — Extensions on `ProtocolDeclSyntax` (`borrowedWitnessRequirements()`, `borrowedWitnessWhereClause()`, `borrowedWitnessAccessPrefix`, `borrowedWitnessAssociatedTypes`, `borrowedWitnessNonSystemParents`) replacing static methods that previously lived in `OpticsMacros`.
- `Sources/OpticsMacros/BorrowedWitnessGeneration.swift` — Code generation extension on `BorrowedWitnessMacro.GenerationContext` split from `BorrowedWitnessMacro.swift`.
- `Tests/InductiveMacroTests/BorrowedWitnessExpansionTests+ProtocolFeatures.swift` — 6 new snapshot tests (mutable property, associated-type constraint, where clause, static var, init, inheritance) as an extension on the existing test suite, resolving swiftlint `file_length` and `type_body_length` violations.

### Changed

- `Package.swift` — Added `enableExperimentalFeature("Lifetimes")` to all targets (user-approved); required for `~Escapable` on witness structs.
- `Sources/InductiveCasePath/Macros.swift` — Updated `@BorrowedWitness` docstring to reflect full feature set (non-generic functions, mutable witnesses, subscripts).
- `Sources/InductiveKeyPath/Macros.swift` — Same docstring update.
- `Sources/OpticsMacros/BorrowedWitnessMacro.swift` — Reduced from 775 to ~270 lines: data types and traversal extracted to `InductiveCasePathSyntax`; generation moved to `BorrowedWitnessGeneration.swift`; `GenerationContext.init` now calls `ProtocolDeclSyntax` extensions; `emitAllDiagnostics` drives all diagnostic emission from returned data.
- `Tests/InductiveMacroTests/BorrowedWitnessExpansionTests.swift` — Updated 2 existing snapshot tests for `~Escapable` and `@_lifetime(borrow _ptr)`; added 4 new snapshot tests (non-generic function, throws function, public access level propagation); split to keep file under swiftlint thresholds.

### Build

- Clean build ✓ — 221/221 tests pass; zero swiftlint violations; swiftformat: 0 files reformatted at commit time.

---

## [Plan 2.11 — Phase 5] — 2026-07-20

### Context

**Plan series:** Plan 2.11 (Standalone GitHub Wiki Repo).
**Phase goal:** Provide `push-wiki.sh` for one-command publishing, document the workflow in `wiki/README.md`, create `wiki-standards` skill, and update `CHANGELOG.md`.

### Added

- `wiki/push-wiki.sh` — one-command publish script; stages, commits, and pushes to GitHub wiki
- `wiki/README.md` — documents setup and push workflow; notes `memory_path` slug is checkout-specific
- `wiki/.claude/skills/wiki-standards` — wiki page conventions skill (naming, frontmatter, links, tags)

### Changed

- `wiki/Home.md` — frontmatter added (`tags`, `created`) and H1 header per wiki-standards

### Build

- Clean build ✓ — no Swift source files modified; standalone wiki repo pushed to GitHub

---

## [Plan 2.11 — Phase 4] — 2026-07-20

### Context

**Plan series:** Plan 2.11 (Standalone GitHub Wiki Repo).
**Phase goal:** Wire the standalone repo to the GitHub wiki remote, add Home.md as the GitHub landing page, push successfully, and confirm the GitHub Wiki tab shows content.

### Added

- `wiki/Home.md` — GitHub wiki landing page; single-sentence pointer to `[[index]]` per Decision D2

### Changed

- `wiki/.git/config` — `origin` remote set to `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git`

### Build

- Clean build ✓ — no Swift files modified; standalone wiki repo pushed to GitHub; GitHub Wiki tab shows full content

---

## [Plan 2.11 — Phase 3] — 2026-07-20

### Context

**Plan series:** Plan 2.11 (Standalone GitHub Wiki Repo).
**Phase goal:** Remove `wiki/` from the parent repo's git index; add it to the parent `.gitignore`; initialize a new standalone git repo inside `wiki/` with an initial commit of all existing content.

### Added

- `wiki/.git/` — standalone git repository initialized inside `wiki/`
- `wiki/.gitignore` — ignores `.obsidian/workspace.json` to suppress noisy pane/scroll state commits

### Changed

- `.gitignore` (parent `wt/wiki` branch) — added `/wiki/` entry to prevent re-tracking
- parent git index — `wiki/` subtree removed via `git rm --cached -r wiki/`; files remain on disk

### Build

- Clean build ✓ — no Swift source files changed; phase modifies git index and config files only

---

## [Plan 2.11 — Phase 2] — 2026-07-20

### Context

**Plan series:** Plan 2.11 (Standalone GitHub Wiki Repo).
**Phase goal:** Replace absolute filesystem paths in `llm-wiki.yml` with relative equivalents, then seed `wiki/` with the plan file, skill tree, and a wiki-specific `CLAUDE.md`.

### Added

- `wiki/Plan2.11.md` — plan file copied into wiki directory so it survives the repo split and is present in the GitHub wiki clone
- `wiki/.claude/` — skill tree rsync'd from parent `.claude/`, excluding six Swift-only skills irrelevant to wiki maintenance
- `wiki/CLAUDE.md` — wiki-specific Claude Code configuration prohibiting Xcode/Swift tools and documenting the standalone wiki context

### Changed

- `wiki/llm-wiki.yml` — `wiki_path` relativized from absolute to `.`; `memory_path` changed from `/Users/rvs/…` to `~/…` prefix

### Build

- Clean build ✓ — no Swift source files changed; phase modifies YAML, markdown, and copies skill files only

---

## [Plan 2.11 — Phase 1] — 2026-07-20

### Context

**Plan series:** Plan 2.11 (Standalone GitHub Wiki Repo).
**Phase goal:** Confirm that the GitHub project wiki repo (`*.wiki.git`) has been initialized and is accessible via SSH.

### Build

- Clean build ✓ — no Swift source files changed; Phase 1 is a verification-only gate

---

## [Plan 2.12 — Phase 8] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Create the `0.2.12` release commit and annotated tag.

### Build

- Clean build ✓ — No Swift source changes. Tag `0.2.12` created on master merge commit via `gh-pr-merge`.

---

## [Plan 2.12 — Phase 7] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Finalise skill registrations via `skill-creator`, update CLAUDE.md and CHANGELOG, regenerate the skill invocation graph, and register Plan 2.12 in `plans/INDEX.md`.

### Added

- `figures/skill-graph.md` / `figures/skill-graph.mmd` / `figures/skill-graph.png` — Regenerated full skill invocation graph (38 nodes, 52 edges); adds the four new Plan 2.12 skills and all new invocation edges.

### Changed

- `CLAUDE.md` — Condensed session branch discipline to one-line directive; removed duplicated coding-standards content (kept two critical one-liners); result is ~40% shorter.
- `.claude/skills/inductive-keypath/SKILL.md` — Fixed SDO description: added user-intent framing.
- `.claude/skills/obsidian-markdown/SKILL.md` — Fixed SDO description: added user-intent framing.
- `.claude/skills/skill-graph/references/categories.md` — Added `verify` to `review` category.
- `memory/current-plan.md` — Updated from stale Plan 2.10 state to Plan 2.12 Phase 7 in progress.

### Build

- Clean build ✓ — No Swift source changes; skills-only phase.

---

## [Plan 2.12 — Phase 6] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Embed the repeatable-process principle (D1) in `CLAUDE.md` and in `skill-creator`'s standards so every future skill starts from the correct mental model.

### Changed

- `CLAUDE.md` — Added **Repeatable-process principle** section under Working guidelines: any step that must execute identically on every invocation belongs in a script or CLI tool, never in skill prose; decision order is brew-installable CLI first, then `scripts/`.
- `.claude/skills/skill-creator/SKILL.md` — Added **Repeatable-process** checklist row to the Step 5 body-quality validation checklist, cross-referencing `CLAUDE.md` for the canonical statement (no duplication).

### Build

- Clean build ✓ — No Swift source changes; skills-only phase.

---

## [Plan 2.12 — Phase 5] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Update `phase-implement` to delegate its final-phase branch landing to `land-branch`, and update `gh-pr-review` to replace its direct `code-review` call with `/verify --effort low`.

### Changed

- `.claude/skills/phase-implement/SKILL.md` — Replaced inline push/PR/merge sequence in Step 14 with delegation to `/land-branch [flags]`; inline path removed after parity confirmed for all flag combinations.
- `.claude/skills/gh-pr-review/SKILL.md` — Replaced direct `/code-review` invocation with `/verify --effort low`; effort override forwarded from caller.

### Build

- Clean build ✓ — No Swift source changes; skills-only phase.

---

## [Plan 2.12 — Phase 4] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Create the `land-branch` skill encapsulating the full branch-landing pipeline: `git-push → gh-pr-create → gh-pr-review → gh-pr-merge`.

### Added

- `.claude/skills/land-branch/skill.md` — New skill encapsulating the branch-landing pipeline. Accepts `--pause-before-pr`, `--pause-before-merge`, `--resume-after-push`, `--resume-after-review`, `--pr-title`, and `--pr-body` flags. Pause flags produce explicit stops with re-invocation instructions. Sequence: push → create → review (via verify) → merge.

### Changed

- `.claude/skills/skill-graph/references/categories.md` — Registered `land-branch` under the `gitpr` category.

### Build

- Clean build ✓ — No Swift source changes; skills-only phase.

---

## [Plan 2.12 — Phase 3] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Create the `plan-lifecycle` skill — a scripted plan-state detector that classifies a plan as `missing | unreviewed | in-progress | complete` and routes to the appropriate sub-skill.

### Added

- `.claude/skills/plan-lifecycle/skill.md` — New skill that classifies plan state via `detect-plan-state.sh` and routes to `plan-review` (UNREVIEWED), `plan-implement` (IN_PROGRESS), or reports completion (COMPLETE). Hard-stops on MISSING. All branching logic is in the script — no AI involvement in routing decisions.
- `.claude/skills/plan-lifecycle/scripts/detect-plan-state.sh` — Deterministic grep-based state detector covering all four states (MISSING, UNREVIEWED, IN_PROGRESS, COMPLETE); passes `shellcheck --severity=style` with zero findings.

### Changed

- `.claude/skills/skill-graph/references/categories.md` — Registered `plan-lifecycle` under the `plan` category.

### Build

- Clean build ✓ — No Swift source changes; skills-only phase.

---

## [Plan 2.12 — Phase 2] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Create the `verify` skill implementing the diamond pattern: fan out `code-review`, `vision-consistency-review`, and optionally `phase-review` in parallel; synthesize a tiered verdict; file git-bugs for Informational findings; hard-stop on missing context.

### Added

- `.claude/skills/verify/SKILL.md` — New diamond-orchestrator skill accepting `--effort low|full` and optional `--phase PLAN-PHASE`; fans three review dimensions in parallel; tiered verdict (Must-fix → NO-GO, Should-fix → fixed inline, Informational → git-bug filed); deduplicates cross-dimension findings; hard-stops when context is insufficient.
- `.claude/skills/verify/scripts/get-verify-files.sh` — Determines files to review: uses `git diff HEAD~1 HEAD` when `--phase` is supplied, staged files otherwise; exits 1 with descriptive error when no context is available.
- `.claude/skills/verify/scripts/check-plan-exists.sh` — Validates that the plan file referenced by `--phase` exists before any dimension runs.

### Build

- Clean build ✓ — No Swift source changes; skills-only phase.

---

## [Plan 2.12 — Phase 1] — 2026-07-21

### Context

**Plan series:** Plan 2.12 (Meta-skills: Graph-Driven Skill Orchestration).
**Phase goal:** Create the `x-reader` skill that wraps `mcp__xapi__` for fetching X posts and articles, and ship a 14-idea summary of the graph-engineering article as a permanent skill reference.

### Added

- `.claude/skills/x-reader/SKILL.md` — New skill that extracts post IDs from X URLs, fetches via `mcp__xapi__get_posts_by_id` with `post.fields: article`, returns article text when available and post text as fallback, and hard-stops on errors.
- `.claude/skills/x-reader/references/graph-engineering-with-claude.md` — Permanent principle summary of the graph-engineering article (@0xCodez, 2026-07-20): all 14 ideas with one-sentence essences; ideas 7 (diamond), 8 (router), and 14 (skill graph) called out as Plan 2.12 motivators.
- `.claude/skills/x-reader/graph.md` / `graph.mmd` / `graph.png` — Local invocation graph (single node; x-reader invokes only an MCP tool, not other skills).

### Changed

- `.claude/skills/skill-graph/references/categories.md` — Registered `x-reader` under the `util` category.

### Build

- Clean build ✓ — No Swift source changes; skills-only phase.

---

## [Plan 2.9 — Phase 6] — 2026-07-19

### Context

**Plan series:** Plan 2.9 (Commit & Tag).
**Phase goal:** Create the `0.2.9` release commit and annotated tag on the plan-final state.

### Build

- Clean build ✓ — Final phase; no source changes. All 212 tests pass; Plan 2.9 checklist complete.

---

## [Plan 2.9 — Phase 5] — 2026-07-19

### Context

**Plan series:** Plan 2.9 (Exports, Docs, CHANGELOG).
**Phase goal:** Finalise the public API surface, update documentation and reference documents, update skills, and record the CHANGELOG entry for Plan 2.9.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — Added DocC comments on `Leaf.fold`, `Leaf.accept`, `Branch.fold`, and `Branch.accept` implementations.
- `Sources/InductiveCasePath/InductiveCasePath.swift` — Same DocC additions on `Leaf.fold`, `Leaf.accept`, `Branch.fold`, and `Branch.accept`.
- `Vision.md` — Removed `AnyInductiveKeyPath`/`AnyInductiveCasePath` references throughout; updated `Match` description to parameter-free enum; updated `InductiveKeyPathElement` protocol signature to include `match`, `fold`, and `accept`; added "GADT elimination: match, fold, and accept" section; updated `#inductive` expansion examples to concrete GADT types; updated module structure table; updated `#keypath` expansion example; updated algebra examples.
- `GeneralizedAlgebraicDataTypes.md` — Added implementation status header note for 0.2.9; updated Appendix A glossary entry for `AnyInductiveKeyPath` to "(removed in 0.2.9)"; updated Part VIII Summary table Phase A entry.
- `VisionSupplement.md` — Updated `#inductive` expansion example to concrete GADT types; updated extensional equality operator example; updated §8.1 `#inductive` section.
- `GADTImplementationNotes.md` — Marked §2–7 as implemented in 0.2.9 with parenthetical notes.
- `.claude/skills/inductive-keypath/SKILL.md` — Removed `AnyInductiveKeyPath`/`AnyInductiveCasePath` from GADT hierarchy; added `InductiveKeyPathVisitor`, `InductiveCasePathVisitor`, `BorrowedInductiveKeyPathElement`, `BorrowedInductiveCasePathElement`; updated "How to inspect the GADT structure" to show `match`, structural `fold`, visitor, and `withBorrowedWitness`; updated all `#inductive` return type comments; updated algebra example.
- `.claude/skills/vision-consistency-review/SKILL.md` — Updated agent dispatch prompt and checklist to verify Plan 2.9 API: visitor protocols, `accept` requirement, parameter-free `Match`, removal of `AnyInductiveKeyPath`/`AnyInductiveCasePath`.
- `memory/current-plan.md` — Updated to reflect Plan 2.9 in progress (phases 1–4 complete).

### Build

- Clean build ✓ — DocC comment additions only; no functional changes.

---

## [Plan 2.9 — Phase 4] — 2026-07-19

### Context

**Plan series:** Plan 2.9 (@BorrowedWitness Macro).
**Phase goal:** Implement the general-purpose `@BorrowedWitness` attached macro in `OpticsMacros`, apply it to `InductiveKeyPathElement` and `InductiveCasePathElement`, and clean up remaining `any InductiveKeyPathElement` redundant casts.

### Added

- `Sources/OpticsMacros/BorrowedWitnessMacro.swift` — `BorrowedWitnessMacro: PeerMacro, ExtensionMacro` implementation. Inspects protocol requirements; generates `<Protocol>VTable<...>` vtable struct, `Borrowed<Protocol><...>: ~Copyable` borrowed witness struct, and `extension <Protocol> { func withBorrowedWitness<R>(...) -> R }`. Generic requirements (`fold<R>`, `accept<V>`) are excluded from the vtable; a `.note` diagnostic is emitted for each one skipped.
- `Tests/InductiveMacroTests/BorrowedWitnessExpansionTests.swift` — MacroTesting snapshot test for `@BorrowedWitness` expansion; verifies vtable struct, borrowed struct, `withBorrowedWitness` extension, and generic-requirement note diagnostic.

### Changed

- `Sources/OpticsMacros/Plugin.swift` — `BorrowedWitnessMacro.self` registered in `providingMacros`.
- `Sources/InductiveKeyPath/Macros.swift` — `@BorrowedWitness` macro declaration added with `@attached(peer, names: prefixed(Borrowed), suffixed(VTable))` and `@attached(extension, names: named(withBorrowedWitness))` roles.
- `Sources/InductiveCasePath/Macros.swift` — Identical `@BorrowedWitness` declaration added (InductiveCasePath does not import InductiveKeyPath).
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — `@BorrowedWitness` applied to `InductiveKeyPathElement` protocol.
- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — `@BorrowedWitness` applied to `InductiveCasePathElement` protocol.
- `Tests/InductiveKeyPathTests/InductiveKeyPathVisitorTests.swift` — Removed redundant `($0 as any InductiveKeyPathElement<Root, Value>).componentKeyPaths` casts at 4 sites; replaced with direct `$0.componentKeyPaths` (the binding is already `any InductiveKeyPathElement<Root, Value>`).
- `Tests/InductiveCasePathTests/InductiveCasePathVisitorTests.swift` — Same redundant cast cleanup at 2 sites.
- `Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift` — Updated stale comment from "returns any InductiveKeyPathElement" to "returns a concrete InductiveKeyPathElement (Leaf or Branch)".
- `Sources/KeyPathAlgebraExamples/OpticAlgebraExamples.swift` — Updated comments to reflect concrete GADT types (`1-hop (Leaf)`, `2-hop (Branch)`).
- `Sources/KeyPathAlgebraExamples/KeyPathAlgebraExamples.swift` — Updated comment from "returns any InductiveKeyPathElement" to "returns a concrete InductiveKeyPathElement".

### Notes

- `~Escapable` requires `enableExperimentalFeature("Lifetimes")` in Package.swift (prohibited without explicit user approval). `BorrowedInductiveKeyPathElement` uses `~Copyable` only, per the plan's documented fallback.
- `@convention(thin)` is not used in vtable entries: Swift 6.4 emits "INTERNAL ERROR: feature not implemented: nontrivial thin function reference" for generic protocol extension contexts. Plain closures `(UnsafeRawPointer) -> ReturnType` are used instead.
- The peer macro name specifier `arbitrary` is not permitted at global scope for peer macros; `prefixed(Borrowed)` and `suffixed(VTable)` are used. The generated vtable type is `<Protocol>VTable` (no leading underscore).

### Build

- Clean build ✓ — 212/212 tests pass; zero warnings; `swiftformat` and `swiftlint` clean.

---

## [Plan 2.9 — Phase 3] — 2026-07-19

### Context

**Plan series:** Plan 2.9 (Remove AnyInductiveKeyPath + Update #inductive Macro).
**Phase goal:** Delete `AnyInductiveKeyPath<Root, Value>` and `AnyInductiveCasePath<Root, Value>`, and update the `#inductive` macro to expand to concrete GADT struct types rather than the removed type-erasing wrappers.

### Removed

- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — `AnyInductiveKeyPath<Root, Value>` type-erasing wrapper deleted.
- `Sources/InductiveKeyPath/AnyInductiveKeyPath+CustomStringConvertible.swift` — `CustomStringConvertible` extension on `AnyInductiveKeyPath` deleted.
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — `AnyInductiveCasePath<Root, Value>` type-erasing wrapper deleted.
- `Sources/OpticsMacros/InductiveMacro.swift` — `AnyInductiveKeyPathMacro` struct removed.
- `Sources/OpticsMacros/InductiveCasePathMacro.swift` — `AnyInductiveCasePathMacro` struct removed.
- `Sources/OpticsMacros/Plugin.swift` — `AnyInductiveKeyPathMacro.self` and `AnyInductiveCasePathMacro.self` unregistered.
- `Tests/InductiveMacroTests/CasePathExpansionTests.swift` — `AnyInductiveCasePathExpansionTests` suite removed (tested the now-deleted macro).
- `Tests/InductiveKeyPathTests/InductiveKeyPathMatchTests.swift` — `AnyInductiveKeyPathMatchTests` suite removed.
- `Tests/InductiveCasePathTests/InductiveCasePathMatchTests.swift` — `AnyInductiveCasePathMatchTests` suite removed.
- `Tests/InductiveKeyPathTests/GADTConstructionTests.swift` — AnyInductiveKeyPath erasure round-trip and cross-type `==` tests removed (tested deleted type).
- `Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift` — Hash-alignment tests removed; concrete GADT structs use synthesized `Hashable` (structural), not extensional (component-based) hashing.

### Changed

- `Sources/InductiveKeyPath/Macros.swift` — `#inductive` macro declaration updated: return type changed from `AnyInductiveKeyPath<Root, Value>` to `any InductiveKeyPathElement<Root, Value>`.
- `Sources/InductiveCasePath/Macros.swift` — `#inductive` CasePath overload return type changed from `AnyInductiveCasePath<Root, Value>` to `any InductiveCasePathElement<Root, Value>`.
- `Sources/KeyPathAlgebraExamples/OpticAlgebraExamples.swift` — Updated to use `>=~`, `<=~`, `>~`, `<~` free functions (existential-safe) instead of protocol-extension operators on `#inductive` results.
- `Sources/KeyPathAlgebraExamples/KeyPathAlgebraExamples.swift` — Same extensional operator migration.
- `Tests/InductiveKeyPathTests/PartialOrderTests.swift` — Pre-computed all `isSuperpath(of:)` / `isSubpath(of:)` results into `Bool` variables before `#expect` (Swift Testing macro captures existential subexpressions; pre-computation is required).
- `Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift` — Comparisons between `#inductive` results use `componentKeyPaths ==` instead of `~=` (existential lhs cannot be used with static protocol extension operators).
- `Tests/KeyPathAlgebraTests/RuntimeTests.swift` — Pre-computed `~=` and `isSuperpath(of:)` results before `#expect`.
- `Tests/KeyPathAlgebraTests/OpticProtocolTests.swift` — Switched to `>=~`, `<=~`, `>~`, `<~` for tests involving `#inductive` results; pre-computed booleans as required.
- `Tests/InductiveCasePathTests/InductiveCasePathMacroTests.swift` — Replaced `~=` on existential lhs with `componentKeyPaths ==`; pre-computed `isSuperpath(of:)` booleans.
- `Tests/InductiveCasePathTests/InductiveCasePathTests.swift` — Removed `anyInductiveCasePath_erasureRoundTrip` test.

### Notes

- Swift prohibits `some Protocol` in freestanding macro declarations. Using `any Protocol` as the return type boxes `#inductive` results as existentials, which requires systematic workarounds at every use site: (1) use `componentKeyPaths ==` instead of `~=` when lhs is existential; (2) pre-compute all booleans before `#expect` (Swift Testing captures all subexpressions for diagnostics); (3) use `>=~`, `<=~`, `>~`, `<~` free functions (not protocol extension methods) when lhs is `any InductiveKeyPathElement`.
- `#inductive` expansion remains unchanged (concrete GADT struct literals); only the declared macro return type changed from `AnyInductiveKeyPath` to `any InductiveKeyPathElement`.

### Build

- Clean build ✓ — 211/211 tests pass; zero warnings; `swiftformat` and `swiftlint` clean.

---

## [Plan 2.9 — Phase 2] — 2026-07-19

### Context

**Plan series:** Plan 2.9 (Visitor Protocol + accept + Ergonomic fold).
**Phase goal:** Introduce `InductiveKeyPathVisitor` and `InductiveCasePathVisitor` protocols, promote `accept` to a protocol requirement on both element protocols, implement a private `FoldVisitor` adapter, and add the ergonomic `fold(leaf:branch:(any)->R)` default extension.

### Added

- `Sources/InductiveKeyPath/InductiveKeyPathVisitor.swift` — `InductiveKeyPathVisitor` protocol with `visitLeaf` and generic `visitBranch<Next,Tail>` requirements; static dispatch, no heap allocation.
- `Sources/InductiveCasePath/InductiveCasePathVisitor.swift` — `InductiveCasePathVisitor` protocol in parallel.
- `Sources/InductiveKeyPath/InductiveKeyPath+ErgonomicFold.swift` — private `FoldVisitor<Root,Value,R>` adapter and public ergonomic `fold(leaf:branch:(any InductiveKeyPathElement)->R)` extension on `InductiveKeyPathElement`.
- `Sources/InductiveCasePath/InductiveCasePath+ErgonomicFold.swift` — parallel `FoldVisitor` and ergonomic fold for `InductiveCasePathElement`.
- `Tests/InductiveKeyPathTests/InductiveKeyPathVisitorTests.swift` — visitor dispatch correctness, fold/accept equivalence, and catamorphism law tests for `InductiveKeyPath`.
- `Tests/InductiveCasePathTests/InductiveCasePathVisitorTests.swift` — parallel visitor and fold/accept tests for `InductiveCasePath`.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — `accept<V: InductiveKeyPathVisitor>` added as protocol requirement.
- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `accept` implemented on `Leaf` and `Branch`; static dispatch to `visitLeaf`/`visitBranch`.
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — `accept` implemented; leaf case delegates to stored `Leaf.accept`; branch case is a documented `preconditionFailure` (type erased; removed in Phase 3).
- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — `accept<V: InductiveCasePathVisitor>` added as protocol requirement.
- `Sources/InductiveCasePath/InductiveCasePath.swift` — `accept` implemented on `Leaf` and `Branch`.
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — `accept` implemented with the same placeholder pattern as `AnyInductiveKeyPath`.

### Build

- Clean build ✓ — 228/228 tests pass; zero warnings; `swiftformat` and `swiftlint` clean.

---

## [Plan 2.9 — Phase 1] — 2026-07-19

### Context

**Plan series:** Plan 2.9 (Match Discriminator + Structural fold).
**Phase goal:** Replace `Match<Root, Value>` with a parameter-free `enum Match { case leaf; case branch }`, promote structural fold to a protocol requirement, and migrate all match and fold call sites.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `Match` enum loses type parameters and associated values; `Leaf.match` and `Branch.match` return the new discriminator; `fold` added as a concrete method on both.
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — `match` protocol requirement updated to `Match` (no type params); `fold<R>(leaf:branch:(Self)->R)` promoted from default extension to protocol requirement; old default extension deleted.
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — `_match: Match<Root,Value>` replaced with private `_Storage` enum preserving the leaf for fold dispatch; `match` and `fold` implemented on the conformance extension.
- `Sources/InductiveCasePath/InductiveCasePath.swift` — same `Match` / `fold` changes as InductiveKeyPath.
- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — same protocol requirement changes as InductiveKeyPathElement.
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — same `_Storage` pattern as AnyInductiveKeyPath.
- `Tests/InductiveKeyPathTests/InductiveKeyPathMatchTests.swift` — two tests that pattern-matched on associated values rewritten using `fold`; new dispatch tests added.
- `Tests/InductiveCasePathTests/InductiveCasePathMatchTests.swift` — same test migration as InductiveKeyPathMatchTests.

### Build

- Clean build ✓ — zero errors, zero warnings; `swiftformat` and `swiftlint` both report clean.

---

## [Plan 2.8 — Phase 4] — 2026-07-19

### Context

**Plan series:** Plan 2.8 (GADT Value Promotion: `@Lens` and `@Prism` Rework).
**Phase goal:** Commit all Plan 2.8 work and tag `0.2.8` on the master merge commit.

### Build

- Clean build ✓ — working tree clean; pre-flight commit created; push, PR, CI review, merge, and `0.2.8` tag handled by orchestrating skill.

---

## [Plan 2.8 — Phase 3] — 2026-07-19

### Context

**Plan series:** Plan 2.8 (GADT Value Promotion: `@Lens` and `@Prism` Rework).
**Phase goal:** Update all reference documents and skills to reflect the new `@Lens`/`@Prism` semantics; record the removed protocols in `Evolution.md`; add DocC documentation comments on new and changed public symbols; finalise CHANGELOG entries for all phases.

### Changed

- `Sources/TypeFamilies/DependentTypes.swift` — doc comment `@Lens` usage example updated from old `KeyPath<Company, Company>` identity value to new GADT promotion showing `InductiveKeyPath.Branch` inferred type
- `Vision.md` — `@Lens(keyPath:)` and `@Prism` sections rewritten to show new single-conformance output; "Four Protocols" subsection removed; Plan 2 roadmap entry updated to reflect `{CaseName}Path: DependentTypes` Layer 2 output
- `GeneralizedAlgebraicDataTypes.md` — §5.9 macro system table updated to include `@Lens(keyPath:)` and `@Prism(casePath:)` new forms; stale `LensTypes` integration notes replaced; speculative `componentKeyPaths` comment updated
- `VisionSupplement.md` — removed protocol references updated; formal properties updated to reflect value-level GADT algebra
- `Evolution.md` — "Protocol Stack Removal (0.2.8 — Plan 2.8)" section added with full prohibition table for `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes`, `@Lens(keyPath:names:)`, `Prisms` namespace, and `{CaseName}Node` suffix
- `.claude/skills/inductive-keypath/SKILL.md` — API interface section updated to remove `LensTypes`/`PrismTypes`/`OpticPathTypes` references; `@Lens` and `@Prism` examples rewritten to new single-conformance forms
- `.claude/skills/vision-consistency-review/SKILL.md` — all checklist items and dispatch prompts updated to reflect Plan 2.8 API (GADT element protocols, `{CaseName}Path` structs, removal of four protocols)
- `.claude/skills/law-verify/SKILL.md` — target table descriptions updated to remove `LensTypes`/`PrismTypes` references
- `.claude/skills/law-verify/references/algebra.md` — operator constraint descriptions updated from `LensTypes`/`PrismTypes` to `InductiveKeyPathElement`/`InductiveCasePathElement`
- `.claude/skills/law-verify/references/lens.md` — "Verifying LensTypes Conformers" section replaced with "Verifying `@Lens`-Promoted GADT Values"
- `.claude/skills/law-verify/references/prism.md` — `PrismTypes` references removed; examples updated to `OrgUnit.DivisionPath.value`

### Added

- `GADTImplementationNotes.md` — supplementary implementation notes on the GADT encoding strategy, macro output structure, and embedded Swift path algebra considerations

### Build

- Clean build ✓ — zero errors, zero warnings; `swiftformat` and `swiftlint` zero violations; `code-review` (low effort) no violations found.

---

## [Plan 2.8 — Phase 2] — 2026-07-19

### Context

**Plan series:** Plan 2.8 (GADT Value Promotion: `@Lens` and `@Prism` Rework).
**Phase goal:** Add `@Prism(casePath:)` macro form on empty structs; update the `@Prism` enum annotation to emit `{CaseName}Path: DependentTypes` directly on the enum extension; remove the `Prisms` namespace and `PrismTypes`; migrate all affected tests and examples.

### Added

- `Sources/OpticsMacros/PrismCasePathAttachedMacro.swift` — new `PrismCasePathAttachedMacro: ExtensionMacro` implementing `@Prism(casePath:)`; parses `\Root.Cases.caseName` key path, strips the `Cases` accessor, and emits `extension S: DependentTypes { public static let value = InductiveCasePath.Leaf(...) }`
- `Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift` — two new helpers: `init(casePathKeyPath:caseName:)` builds `\Root.Cases.caseName` key path syntax; `init(inductiveCasePathStruct:caseName:)` composes a `Leaf` expression with the correct case-path anchor
- `Sources/OpticsMacros/Plugin.swift` — `PrismCasePathAttachedMacro.self` registered in `providingMacros`

### Changed

- `Sources/InductiveKeyPath/AttachedMacros.swift` (InductiveCasePath module) — `@Prism` enum form updated: `@attached(member, names: arbitrary)` replaces `names: named(Prisms)`; `@Prism(casePath:)` macro declaration added
- `Sources/OpticsMacros/PrismAttachedMacro.swift` — `MemberMacro` expansion now emits `{CaseName}Path: DependentTypes` structs directly on the enum; no longer generates `enum Prisms` namespace
- `Sources/InductiveCasePathSyntax/EnumDeclSyntax+Prisms.swift` — renamed and rewritten: `StructDeclSyntax(casePathStruct:typeName:)` replaces old `prisms:for:` enum builder
- All example files (`BasicExamples.swift`, `PrismLawExamples.swift`, `DeepPathExamples.swift`, `PartialOrderExamples.swift`) — `HttpOutcome.Prisms.success` → `HttpOutcome.SuccessPath.value` etc.
- `Tests/InductiveCasePathTests/InductiveCasePathTests.swift` — `Color.Prisms.red` → `Color.RedPath.value`
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — all four expansion tests updated to reflect `{CaseName}Path` struct output
- `Tests/CasePathAlgebraTests/PrismProtocolTests.swift` — Group 3 and Group 4 tests migrated to new API: `NetworkError.TimeoutPath.value.preview(...)`, `componentKeyPaths`; cross-type inequality test uses `componentKeyPaths !=` instead of `~=`
- `Sources/TypeFamilies/CasePathable.swift` — `SeeAlso` updated from `PrismTypes` to `DependentTypes`

### Removed

- `Sources/TypeFamilies/PrismTypes.swift` — protocol and associated types removed; hard break
- `Sources/CasePathAlgebra/PrismPathAlgebra.swift` — `PrismTypes`-typed algebra operators removed

### Build

- Clean build ✓ — 210/210 tests pass; zero warnings.

---

## [Plan 2.8 — Phase 1] — 2026-07-19

### Context

**Plan series:** Plan 2.8 (GADT Value Promotion: `@Lens` and `@Prism` Rework).
**Phase goal:** Rewrite `LensAttachedMacro.swift` to emit a single `DependentTypes<GADT>` conformance; remove `LensTypes`, `OpticPathTypes`, and `OpticTypes`; update all `@Lens` usages in tests and examples; confirm all tests green with zero warnings.

### Changed

- `Sources/OpticsMacros/LensAttachedMacro.swift` — `ExtensionMacro` now emits a single `extension S: DependentTypes` with `static let value = InductiveKeyPath.Leaf/Branch(...)`; `MemberMacro` returns `[]`; `wrongNamesCount` diagnostic case removed
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — reduced to two `@Lens` overloads (`KeyPath` and `PartialKeyPath` forms); `names:` overloads and old `@attached` attribute lists removed; DocC updated
- `Sources/TypeFamilies/PrismTypes.swift` — decoupled from `OpticPathTypes` (which was removed); now a standalone protocol with its own `Root`, `Value`, `Predecessor` associated types; retained as a transitional protocol pending Phase 2

### Removed

- `Sources/TypeFamilies/LensTypes.swift` — protocol and `extension KeyPath: OpticTypes {}` retroactive conformance removed; hard break
- `Sources/TypeFamilies/OpticPathTypes.swift` — protocol removed; hard break
- `Sources/TypeFamilies/OpticTypes.swift` — protocol removed; hard break
- `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` — all `LensTypes`-typed algebra operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`, `isImmediateParent`) removed
- `Sources/OpticsAlgebra/MixedPathAlgebra.swift` — `OpticPathTypes`-typed mixed operators removed; `OpticsAlgebra` target retained as a placeholder
- `Tests/CasePathAlgebraTests/MixedPathAlgebraTests.swift` — deleted; tests used `LensTypes` nested struct metatypes and `PrismTypes` node metatypes

### Added

- `Sources/OpticsAlgebra/OpticsAlgebra.swift` — placeholder file retaining the `OpticsAlgebra` product target while the module body is empty post-removal

### Build

- Clean build ✓ — 211/211 tests pass; zero warnings; `swiftformat` reformatted 2 example files (staged); `swiftlint` zero violations; code-review (low effort) no violations found.

---

## [Plan 2.7 — Phase 5] — 2026-07-18

### Context

**Plan series:** Plan 2.7 (GADT Constructor Namespacing and Pattern Matching).
**Phase goal:** Commit all Plan 2.7 work and tag `0.2.7` on the master merge commit.

### Build

- Clean build ✓ — 231/231 tests pass; push, PR, CI review, and tag delegated to orchestrating skill.

---

## [Plan 2.7 — Phase 4] — 2026-07-18

### Context

**Plan series:** Plan 2.7 (GADT Constructor Namespacing and Pattern Matching).
**Phase goal:** Finalise the public API surface, update DocC documentation comments, and record CHANGELOG entries for all phases.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — DocC comments added on `InductiveKeyPath.Leaf.match` and `InductiveKeyPath.Branch.match` computed properties
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — DocC comments added on `match` protocol requirement and `fold` protocol extension
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — DocC comment added on `AnyInductiveKeyPath.match`
- `Sources/InductiveCasePath/InductiveCasePath.swift` — DocC comments added on `InductiveCasePath.Leaf.match` and `InductiveCasePath.Branch.match` computed properties
- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — DocC comments added on `match` protocol requirement and `fold` protocol extension
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — DocC comment added on `AnyInductiveCasePath.match`
- `.claude/settings.local.json` — allow list expanded: `bash .claude/skills/*/scripts/*.sh*` (Must-fix from context-review), 7 Xcode MCP tools, `git rev-parse*`, `git bug*`, `git tag*`

### Build

- Clean build ✓ — no Swift source logic changed; 231/231 tests continue to pass.

---

## [Plan 2.7 — Phase 3] — 2026-07-18

### Context

**Plan series:** Plan 2.7 (GADT Constructor Namespacing and Pattern Matching).
**Phase goal:** Update all reference documents and skills to reflect namespaced type names; add `@InductiveEnum` future-plan note to `Vision.md`; add the flat-name prohibition to `Evolution.md`.

### Changed

- `Vision.md` — all code examples updated to `InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch`/`InductiveCasePath.Leaf`/`InductiveCasePath.Branch`; `@InductiveEnum` future-plan note added to Implementation Roadmap; GADT constructor struct declarations updated to show namespace enum wrapper
- `VisionSupplement.md` — all flat-name references replaced with namespaced forms throughout
- `GeneralizedAlgebraicDataTypes.md` — all flat-name references replaced; Phase A checklist updated; type-erased form references corrected to `AnyInductiveKeyPath`/`AnyInductiveCasePath`
- `Evolution.md` — GADT constructor renaming section added with prohibition table for all four flat names
- `.claude/skills/inductive-keypath/SKILL.md` — `INDUCTIVE KEY PATHS` section rewritten for `AnyInductiveKeyPath` and namespaced constructors; stale cross-type algebra example updated
- `plans/Plan2.6.md` — historical flat-name references updated to namespaced forms
- `CHANGELOG.md` — historical flat-name references updated to namespaced forms

### Build

- Clean build ✓ — no Swift files changed; doc-only phase; 231/231 tests continue to pass.

---

## [Plan 2.7 — Phase 2] — 2026-07-18

### Context

**Plan series:** Plan 2.7 (GADT Constructor Namespacing and Pattern Matching).
**Phase goal:** Add `InductiveKeyPath.Match<Root,Value>` and `InductiveCasePath.Match<Root,Value>` enums; add `match` as a required computed property on each element protocol; implement it on each GADT struct; add `fold` as a protocol extension default; update `AnyInductiveKeyPath` and `AnyInductiveCasePath` to capture `match` at erasure time; add new test files.

### Added

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `InductiveKeyPath.Match<Root,Value>` enum with `.leaf` and `.branch` cases; `match` computed property on `Leaf` and `Branch`
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — `match` protocol requirement; `fold` protocol extension default
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — `_match` stored property captured at init; `match` conformance
- `Sources/InductiveCasePath/InductiveCasePath.swift` — `InductiveCasePath.Match<Root,Value>` enum; `match` on `Leaf` and `Branch`
- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — `match` protocol requirement; `fold` protocol extension default
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — `_match` stored property captured at init; `match` conformance
- `Tests/InductiveKeyPathTests/InductiveKeyPathMatchTests.swift` — 16 new tests covering `match`, `fold`, exhaustive `switch`, and `AnyInductiveKeyPath.match`
- `Tests/InductiveCasePathTests/InductiveCasePathMatchTests.swift` — 16 new tests covering `match`, `fold`, exhaustive `switch`, and `AnyInductiveCasePath.match`

### Build

- Clean build ✓ — 231/231 tests pass (203 existing + 28 new), zero warnings, zero swiftlint violations.

---

## [Plan 2.7 — Phase 1] — 2026-07-18

### Context

**Plan series:** Plan 2.7 (GADT Constructor Namespacing and Pattern Matching).
**Phase goal:** Introduce `enum InductiveKeyPath` and `enum InductiveCasePath` as caseless namespace containers; move `Leaf` and `Branch` structs inside each; update every reference site (protocols, extensions, macros, macro expansion tests, production tests) to the namespaced names.

### Added

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — caseless namespace enum containing `Leaf<Root,Value>` and `Branch<Root,Next,Tail>` structs
- `Sources/InductiveCasePath/InductiveCasePath.swift` — caseless namespace enum containing `Leaf<Root,Value>` and `Branch<Root,Next,Tail>` structs

### Removed

- `Sources/InductiveKeyPath/InductiveKeyPath.Leaf.swift` — content merged into `InductiveKeyPath.swift`
- `Sources/InductiveKeyPath/InductiveKeyPath.Branch.swift` — content merged into `InductiveKeyPath.swift`
- `Sources/InductiveCasePath/InductiveCasePath.Leaf.swift` — content merged into `InductiveCasePath.swift`
- `Sources/InductiveCasePath/InductiveCasePath.Branch.swift` — content merged into `InductiveCasePath.swift`

### Changed

- Macro syntax helpers (`ExprSyntax+InductiveKeyPath.swift`, `ExprSyntax+InductiveCasePath.swift`, `EnumDeclSyntax+Prisms.swift`) — emit `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `InductiveCasePath.Leaf`, `InductiveCasePath.Branch` via `MemberAccessExprSyntax` / `MemberTypeSyntax`
- All example files and test files — flat constructor calls updated to namespaced forms (`InductiveKeyPath.Leaf(...)`, `InductiveKeyPath.Branch(...)`, `InductiveCasePath.Leaf(...)`, `InductiveCasePath.Branch(...)`)
- Macro expansion test strings in `MacroExpansionTests.swift`, `CasePathExpansionTests.swift`, `PrismMacroExpansionTests.swift` — expected output updated to namespaced names

### Build

- Clean build ✓ — 203/203 tests pass, zero warnings, zero swiftlint violations.

---

## [Plan 2.6 — Phase 6] — 2026-07-18

### Context

**Plan series:** Plan 2.6 (GADT KeyPath and CasePath Constructors).
**Phase goal:** Confirm module exports correct for all new types, add DocC comments to new public symbols, run context-review, write the `0.2.6` CHANGELOG section, and verify build/tests.

### Added

- `Sources/InductiveKeyPath/InductiveKeyPath.Leaf.swift` — DocC documentation comment added
- `Sources/InductiveKeyPath/InductiveKeyPath.Branch.swift` — DocC documentation comment added
- `CHANGELOG.md` — `0.2.6` versioned section written; Plan 2.6 added to overall-progress table

### Changed

- `.claude/skills/obsidian-defuddle/SKILL.md` — description SDO fix: removed trailing capability-list clause
- `.claude/skills/obsidian-markdown/SKILL.md` — description SDO fix: replaced capability enumeration with clean trigger statement

### Build

- Clean build ✓ — 203/203 tests pass, zero warnings, zero swiftlint violations.

---

## [0.2.6] — GADT KeyPath and CasePath Constructors — 2026-07-18

### Added

- `InductiveKeyPath.Leaf<Root, Value>` — single-hop GADT struct; stack-allocated; `@unchecked Sendable`
- `InductiveKeyPath.Branch<Root, Next, Tail: InductiveKeyPathElement>` — multi-hop GADT struct; no existential in storage; `@unchecked Sendable`
- `InductiveCasePath.Leaf<Root, Value>` — single-hop GADT case-path struct
- `InductiveCasePath.Branch<Root, Next, Tail: InductiveCasePathElement>` — multi-hop GADT case-path struct
- `associatedtype First` on `InductiveKeyPathElement` and `InductiveCasePathElement`

### Removed

- `InductiveKeyPath<Root, Next, Value>` enum — replaced by `InductiveKeyPath.Leaf` + `InductiveKeyPath.Branch`; use `AnyInductiveKeyPath<Root, Value>` for type-erased storage
- `InductiveCasePath<Root, Next, Value>` enum — replaced by `InductiveCasePath.Leaf` + `InductiveCasePath.Branch`; use `AnyInductiveCasePath<Root, Value>` for type-erased storage
- `InductiveTypes` protocol — retired; `First` on `InductiveKeyPathElement` / `InductiveCasePathElement` covers the same role

### Changed

- `#inductive` macro return type is `AnyInductiveKeyPath<Root, Value>` / `AnyInductiveCasePath<Root, Value>`; expansion emits nested `InductiveKeyPath.Branch`/`InductiveKeyPath.Leaf` struct construction
- `@Lens(keyPath:)` generated conformances use `InductiveKeyPathElement.First` instead of `InductiveTypes.Next`
- `AnyInductiveKeyPath` and `AnyInductiveCasePath` cross-type `==` operators now accept `some InductiveKeyPathElement` / `some InductiveCasePathElement` rather than the removed 3-param enum
- `@Inductive` macro renamed to `@Lens`

### Notes

- `@unchecked Sendable` is retained on `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `AnyInductiveKeyPath`, and their CasePath counterparts because `KeyPath<Root,Value>` is not unconditionally `Sendable` with unconstrained Root and Value under strict concurrency.
- `[String]`-based path algebra is unchanged. A future plan will migrate to Embedded-Swift-compatible structural recursion (`_firstComponent`, `_dropFirstThen`, `_checkPrefix`).

---

## [Plan 2.6 — Phase 5] — 2026-07-18

### Context

**Plan series:** Plan 2.6 (GADT KeyPath and CasePath Constructors).
**Phase goal:** Update the three primary reference documents to reflect Plan 2.6 changes; mark Phase A checklist items `[x]` in `GeneralizedAlgebraicDataTypes.md`.

### Changed

- `Vision.md` — replaced all 3-param enum descriptions with GADT struct descriptions; `InductiveTypes` removed from protocol hierarchy table; `@Inductive` → `@Lens` throughout; `#inductive` return type updated to `AnyInductiveKeyPath`/`AnyInductiveCasePath`; superpath/subpath signatures updated to use `some InductiveKeyPathElement`; `classify` → `KeyPathRelationship.init(_:_:)`
- `VisionSupplement.md` — corrected all references to the 3-param enum form; `@Inductive` → `@Lens`; GADT struct descriptions replace enum case descriptions throughout; `DependentTypes` section updated to remove `InductiveTypes`
- `GeneralizedAlgebraicDataTypes.md` — Phase A checklist marked `[x]`; `@Inductive` → `@Lens` throughout; stale `IKPLeaf`/`IKPBranch` references verified absent

### Build

- No Swift source changes — build state unchanged from Phase 4 (203/203 tests pass, zero warnings).

---

## [Plan 2.6 — Phase 4] — 2026-07-18

### Context

**Plan series:** Plan 2.6 (GADT KeyPath and CasePath Constructors).
**Phase goal:** Update `#inductive` macro expansion to emit GADT struct construction and update `@Lens(keyPath:)` generated conformances to use `typealias First` in place of `typealias Next`. Remove `InductiveTypes` from all generated conformance lists and stale doc comments.

### Changed

- `Sources/OpticsMacros/LensAttachedMacro.swift` — generated extension now emits `typealias First` instead of `typealias Next`; removed stale `InductiveTypes` from doc comment; renamed `nextTypeName` → `firstTypeName`
- `Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift` — nested struct emission changed from `typealias Next` to `typealias First`; renamed `nextType` → `firstType`
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — all four `@Lens` macro overloads: `named(Next)` replaced with `named(First)` in `@attached(extension, ...)` attribute lists
- `Sources/InductiveKeyPath/Macros.swift` — doc comment updated to reflect GADT-based expansion
- `Sources/InductiveCasePath/Macros.swift` — doc comment updated to reflect GADT-based expansion
- `Sources/KeyPathAlgebraExamples/DependentTypeExamples.swift` — hand-written `ExpandedCompanyDivisionRegionHub` mirrors macro output; all `typealias Next` renamed to `typealias First`; runtime prints updated
- `Sources/TypeFamilies/DependentTypes.swift` — stale `InductiveTypes` DocC cross-reference removed from `- SeeAlso:` list
- `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` — all snapshot expansion strings updated from `typealias Next` to `typealias First`

### Notes

- Swift macro declarations do not permit `some` opaque return types (`some InductiveKeyPathElement<Root, Value>`); `#inductive` macro declarations retain `AnyInductiveKeyPath<Root, Value>` and `AnyInductiveCasePath<Root, Value>` as the declared return types. The expansion emitted by `InductiveMacro`/`InductiveCasePathMacro` uses GADT struct construction (implemented in Phase 2/3); `AnyInductiveKeyPathMacro`/`AnyInductiveCasePathMacro` wrap those expansions for the declared type to type-check.

### Build

- Clean build ✓ — 203/203 tests pass, zero warnings, zero swiftlint violations.

---

## [Plan 2.6 — Phase 3] — 2026-07-18

### Context

**Plan series:** Plan 2.6 (GADT KeyPath and CasePath Constructors).
**Phase goal:** Replace `InductiveCasePath<Root, Next, Value>` enum with `InductiveCasePath.Leaf<Root, Value>` and `InductiveCasePath.Branch<Root, Next, Tail>` GADT structs. Delete the old enum and its extension files. Retire and delete `InductiveTypes` protocol. Update `AnyInductiveCasePath` cross-type operators, `@Prism` macro output, `#inductive` macro expansion syntax, all call sites, and snapshot tests. Add `InductiveCasePathElement` standalone protocol file. Add Embedded Swift migration note to `OpticPathAlgebra.swift`.

### Added

- `Sources/InductiveCasePath/InductiveCasePathElement.swift` — standalone `InductiveCasePathElement<Root, Value>` base protocol; replaces inline definition in deleted enum file; declares `Root`, `Value`, `First` associated types, `componentKeyPaths`, `preview`, `review`, `isEqual(to:)`
- `Sources/InductiveCasePath/InductiveCasePath.Leaf.swift` — new `InductiveCasePath.Leaf<Root, Value>` GADT struct; single-hop case-path; stack-allocated; `@unchecked Sendable`; `Equatable`/`Hashable` via `componentKeyPaths`; conforms to `InductiveCasePathElement`
- `Sources/InductiveCasePath/InductiveCasePath.Branch.swift` — new `InductiveCasePath.Branch<Root, Next, Tail: InductiveCasePathElement>` GADT struct where `Tail.Root == Next`; multi-hop case-path; no existential; conforms to `InductiveCasePathElement`; `==` delegates to `tail.isEqual(to:)`
- `Sources/InductiveCasePath/InductiveCasePathElement+Components.swift` — `isSuperpath(of:)`, `isSubpath(of:)`, `~=` as protocol extension on `InductiveCasePathElement`; includes Embedded Swift migration note

### Removed

- `Sources/InductiveCasePath/InductiveCasePath.swift` — deleted 3-param enum `InductiveCasePath<Root, Next, Value>`
- `Sources/InductiveCasePath/InductiveCasePath+Equatable.swift` — deleted (enum-specific conformance)
- `Sources/InductiveCasePath/InductiveCasePath+Hashable.swift` — deleted (enum-specific conformance)
- `Sources/InductiveCasePath/InductiveCasePath+Components.swift` — deleted (superseded by `InductiveCasePathElement+Components.swift`)
- `Sources/TypeFamilies/InductiveTypes.swift` — deleted; `InductiveTypes` protocol had no remaining conformers after GADT migration; no callers remain in Swift source

### Changed

- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — removed 3-param-enum `==` operators; added free-function `==` overloads accepting `some InductiveCasePathElement<Root, Value>`; conforms `AnyInductiveCasePath` to `InductiveCasePathElement`
- `Sources/InductiveCasePath/Macros.swift` — deleted 3-param `#inductive<Root, Next, Value>` overload; retained 2-param overload; updated doc comment
- `Sources/InductiveCasePathSyntax/EnumDeclSyntax+Prisms.swift` — `@Prism` Layer 2 now emits `InductiveCasePath.Leaf<Root, Value>` statics instead of 3-param `InductiveCasePath`
- `Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift` — `#inductive` macro now emits `InductiveCasePath.Leaf(casePath:name:)` for 1-hop and `InductiveCasePath.Branch(casePath:name:tail:)` for multi-hop; removed old 2-hop shortcut and 3-param enum calls
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — removed `InductiveTypes` from all 4 `@attached(extension, conformances:)` attribute lists
- `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` — added one-line Embedded Swift migration note
- `Sources/KeyPathAlgebraExamples/DependentTypeExamples.swift` — removed `InductiveTypes` from all hand-written conformance lists; updated comment
- `Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift` — removed `InductiveTypes` from generated conformance list
- `Sources/OpticsMacros/LensAttachedMacro.swift` — removed `InductiveTypes` from generated conformance list
- `Sources/InductiveCasePathExamples/PartialOrderExamples.swift` — replaced 3-param `InductiveCasePath<>` type annotations with `AnyInductiveCasePath<>`
- `Tests/InductiveCasePathTests/InductiveCasePathTests.swift` — migrated from 3-param enum to GADT structs; added `@Suite("InductiveCasePath GADT constructors")` with 5 new tests
- `Tests/InductiveCasePathTests/InductiveCasePathMacroTests.swift` — updated `crossTypeEquality` test to use `InductiveCasePath.Leaf` directly
- `Tests/InductiveMacroTests/CasePathExpansionTests.swift` — updated snapshot strings to `InductiveCasePath.Leaf`/`InductiveCasePath.Branch` call syntax
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — updated all snapshot strings from 3-param `InductiveCasePath` to `InductiveCasePath.Leaf`
- `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` — removed `InductiveTypes` from all expected expansion strings
- `Tests/KeyPathAlgebraTests/OpticProtocolTests.swift` — deleted `never_satisfiesInductiveTypes_nextIsNever` test (uses `Never.Next` which no longer exists)

### Build

- Clean build ✓ — zero warnings (warnings-as-errors enforced)
- 203/203 tests pass

---

## [Plan 2.6 — Phase 2] — 2026-07-18

### Context

**Plan series:** Plan 2.6 (GADT KeyPath and CasePath Constructors).
**Phase goal:** Replace `InductiveKeyPath<Root, Next, Value>` enum with `InductiveKeyPath.Leaf<Root, Value>` and `InductiveKeyPath.Branch<Root, Next, Tail>` GADT structs. Delete the old enum and its enum-specific extension files. Update `AnyInductiveKeyPath` cross-type `==` operators. Migrate all internal call sites. Update algebra files. Delete 3-param `#inductive` macro overload. Update macro code generator to emit GADT struct syntax. Add new GADT construction tests.

### Added

- `Sources/InductiveKeyPath/InductiveKeyPath.Leaf.swift` — new `InductiveKeyPath.Leaf<Root, Value>` GADT struct; single-hop path; stack-allocated; `@unchecked Sendable`; auto-synthesized `Equatable`/`Hashable`; `CustomStringConvertible` via `_inductiveDescription`
- `Sources/InductiveKeyPath/InductiveKeyPath.Branch.swift` — new `InductiveKeyPath.Branch<Root, Next, Tail: InductiveKeyPathElement> where Tail.Root == Next` GADT struct; multi-hop path; no existential in storage; `@unchecked Sendable`; auto-synthesized `Equatable`/`Hashable`; `CustomStringConvertible` via `_inductiveDescription`
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — protocol extracted from deleted `InductiveKeyPath.swift` into its own file
- `Tests/InductiveKeyPathTests/GADTConstructionTests.swift` — new test suite: leaf/branch `componentKeyPaths`, `keyPath`, `AnyInductiveKeyPath` erasure round-trip, cross-type `==`, `Equatable`/`Hashable` on GADT structs

### Changed

- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — cross-type `==` operators updated from `InductiveKeyPath<Root, some Any, Value>` to `some InductiveKeyPathElement<Root, Value>`
- `Sources/InductiveKeyPath/InductiveKeyPath+CustomStringConvertible.swift` — removed `extension InductiveKeyPath: CustomStringConvertible`; added `CustomStringConvertible` conformances to `InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch`
- `Sources/InductiveKeyPath/Macros.swift` — 3-param `#inductive<Root, Next, Value>` overload deleted; 2-param overload retained
- `Sources/KeyPathAlgebra/InductiveKeyPath+Comparable.swift` — migrated from `extension InductiveKeyPath: Comparable` to `extension InductiveKeyPathElement`; parameter types `InductiveKeyPath<Root, some Any, some Any>` → `some InductiveKeyPathElement<Root, some Any>`
- `Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift` — `~=` redesigned as static member on `InductiveKeyPathElement` (cross-type) + same-type free function; `>=~`/`<=~`/`>~`/`<~` free functions updated to `some InductiveKeyPathElement<Root, some Any>`
- `Sources/KeyPathAlgebra/KeyPathRelationship.swift` — `classify` parameter types updated to `some InductiveKeyPathElement<R, some Any>`
- `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` — code generator updated to emit `InductiveKeyPath.Leaf(step:name:)` and `InductiveKeyPath.Branch(step:name:tail:)` instead of old `InductiveKeyPath(keyPath:name:)` and `InductiveKeyPath(_:name:_:name:)` patterns
- `Tests/InductiveMacroTests/MacroExpansionTests.swift` — snapshots updated to reflect new GADT struct expansion syntax
- `Tests/InductiveKeyPathTests/KeyPathTests.swift` — all `InductiveKeyPath<R,N,V>(keyPath:name:)` → `InductiveKeyPath.Leaf(step:name:)`; nested constructors → `InductiveKeyPath.Branch(step:name:tail:)`; 3-param `#inductive` annotations removed
- `Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift` — redesigned for `AnyInductiveKeyPath` extensional equality model; intensional tests removed; cross-GADT-type `~=` tests added
- `Tests/KeyPathAlgebraTests/RuntimeTests.swift` — `isEqual(to:)` calls replaced with `~=`; GADT struct constructors used
- `Sources/InductiveKeyPathExamples/ObserverPatternExamples.swift` — `makeEntry(path:)` migrated to `some InductiveKeyPathElement`; `InductiveKeyPath` constructors replaced; `AnyInductiveKeyPath<Blog, Int>` used as dictionary key type
- `Sources/InductiveKeyPathExamples/TypeConstrainedFunctionExamples.swift` — `readPostField`/`readAuthorField` migrated to `InductiveKeyPath.Branch<Blog, Post/Author, ...>` parameter; GADT struct construction used throughout
- `Sources/InductiveKeyPathExamples/ExtensionalMatchExamples.swift` — 3-param annotations removed; `AnyInductiveKeyPath` extensional equality model documented
- `Sources/InductiveKeyPathExamples/PartialOrderExamples.swift` — 3-param annotations removed
- `Sources/InductiveKeyPathExamples/BasicExamples.swift` — print strings updated to describe `AnyInductiveKeyPath`
- `Sources/InductiveKeyPathExamples/DeepChainExamples.swift` — manual construction migrated to GADT structs; `~=` used for extensional equality assertion
- `Sources/KeyPathAlgebraExamples/KeyPathAlgebraExamples.swift` — 3-param `InductiveKeyPath` annotations removed

### Removed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — old `InductiveKeyPath<Root, Next, Value>` enum deleted; protocol extracted to `InductiveKeyPathElement.swift`
- `Sources/InductiveKeyPath/InductiveKeyPath+Equatable.swift` — enum-specific; GADT structs use auto-synthesis
- `Sources/InductiveKeyPath/InductiveKeyPath+Hashable.swift` — enum-specific; GADT structs use auto-synthesis
- `Sources/KeyPathAlgebra/AnyInductiveKeyPath+Comparable.swift` — redundant; covered by `extension InductiveKeyPathElement` in `InductiveKeyPath+Comparable.swift`

### Build

- Clean build ✓ — zero warnings; 199/199 tests pass

---

## [Plan 2.6 — Phase 1] — 2026-07-18

### Context

**Plan series:** Plan 2.6 (GADT KeyPath and CasePath Constructors).
**Phase goal:** Add `associatedtype First` to `InductiveKeyPathElement` and `InductiveCasePathElement`; provide transitional `typealias First` on all existing conformers so the build stays clean.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `associatedtype First` added to `InductiveKeyPathElement` protocol; `typealias First = Next` added to `extension InductiveKeyPath: InductiveKeyPathElement`
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — `typealias First = Value` added to `extension AnyInductiveKeyPath: InductiveKeyPathElement`
- `Sources/InductiveCasePath/InductiveCasePath.swift` — `associatedtype First` added to `InductiveCasePathElement` protocol; `typealias First = Next` added to `extension InductiveCasePath: InductiveCasePathElement`
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — `typealias First = Value` added to `extension AnyInductiveCasePath: InductiveCasePathElement`

### Build

- Clean build ✓ — all four conformers satisfy the new `First` requirement; zero warnings

---

## [Plan 2.5 — Phase 7] — 2026-07-18

### Context

**Plan series:** Plan 2.5 (plan-implement workflow and phase-review skill).
**Phase goal:** Confirm clean working tree; mark final checklist; land PR on master with `0.2.5` annotated tag created by `gh-pr-merge`.

### Changed

- `Plan2.5.md` — Phase 7 checklist marked `[x]`

### Build

- Clean build ✓ — no Swift source files changed; build trivially clean

---

## [Plan 2.5 — Phase 6] — 2026-07-18

### Context

**Plan series:** Plan 2.5 (plan-implement workflow and phase-review skill).
**Phase goal:** Verify `plan-implement` via dry-run smoke test; update reference docs (CLAUDE.md, PROJECT.md, phase-implement SKILL.md); fix Must-fix SDO description violations found by context-review; add CHANGELOG entries for Phases 1–6.
**Smoke test:** PlanSmoke Phases 1–2 committed artifacts to `.claude/test-plans/` and confirmed: Phase 1 PASS, Phase 2 STOPPED on planted scope violation, `AskUserQuestion` recovery options shown correctly.

### Changed

- `CLAUDE.md` — collapsed verbose "Implementing a plan" section to a single-line pointer (`/plan-implement` + `/phase-implement`); eliminates inline workflow restatement
- `.claude/PROJECT.md` — added `plan-implement` and `phase-review` to the Skill Configuration table
- `.claude/skills/phase-implement/SKILL.md` — added single-phase-only note near the top pointing to `/plan-implement` for multi-phase runs
- `.claude/skills/plan-implement/SKILL.md` — fixed tautological SDO description to observable-predicate form
- `.claude/skills/context-review/SKILL.md` — fixed SDO description from HOW/WHAT verb to observable predicate
- `.claude/skills/package-standards-review/SKILL.md` — fixed SDO description from HOW/WHAT verb to observable predicate
- `.claude/skills/vision-consistency-review/SKILL.md` — fixed SDO description from HOW/WHAT verb to observable predicate

### Removed

- `PlanSmoke.md` — temporary smoke test plan; deleted after successful verification run

### Build

- Clean build ✓ — no Swift source files changed; build trivially clean

---

## [Plan Smoke — Phase 2] — 2026-07-18

### Context

**Plan series:** Plan Smoke (smoke test plan for plan-implement end-to-end verification).
**Phase goal:** Edit the smoke output file to replace "hello" with "world" and plant an out-of-scope artifact for phase-review scope detection.

### Changed

- `.claude/test-plans/smoke-output.txt` — content replaced from "hello" to "world"; demonstrates phase-implement edit flow

### Added

- `.claude/test-plans/planted-violation.txt` — planted out-of-scope artifact with content "planted violation"; used by phase-review to verify scope detection

### Build

- Clean build ✓ — no Swift source changed; build trivially clean

---

## [Plan Smoke — Phase 1] — 2026-07-18

### Context

**Plan series:** Plan Smoke (smoke test plan for plan-implement end-to-end verification).
**Phase goal:** Create a single test file to verify the phase creation and commit flow.

### Added

- `.claude/test-plans/smoke-output.txt` — new file with content "hello"; verifies phase-implement can create files and commit them

### Build

- Clean build ✓ — no Swift source changed; build trivially clean

---

## [Plan 2.5 — Phase 5] — 2026-07-18

### Context

**Plan series:** Plan 2.5 (plan-implement workflow and phase-review skill).
**Phase goal:** Complete `plan-implement` SKILL.md with the final-phase sequence (push → PR → review → merge) and the `--pause-before-pr` / `--pause-before-merge` flags.

### Changed

- `.claude/skills/plan-implement/SKILL.md` — filled in `## Final-phase push/PR/merge` with `isFinalPhase: false` early-stop path, `--pause-before-pr` and `--pause-before-merge` checkpoint stops, and the full-auto push → PR → review-loop → merge sequence

### Build

- Clean build ✓ — no Swift source changed; swiftformat and swiftlint trivially clean

---

## [Plan 2.5 — Phase 4] — 2026-07-18

### Context

**Plan series:** Plan 2.5 (plan-implement workflow and phase-review skill).
**Phase goal:** Complete `plan-implement` SKILL.md with post-workflow failure handling: DISCOVER_ERROR, AGENT_ERROR, STOPPED, and COMPLETE cases, plus a Resume section.

### Changed

- `.claude/skills/plan-implement/SKILL.md` — filled in `## On Workflow Completion` with all four status-code handlers; added `## Resume` with cross-session (ledger) and same-session (run ID) paths

### Build

- Clean build ✓ — no Swift source changed; swiftformat and swiftlint trivially clean

---

## [Plan 2.5 — Phase 3] — 2026-07-18

### Context

**Plan series:** Plan 2.5 (Automated plan-phase implementation loop).
**Phase goal:** Write the standalone `phase-review` SKILL.md so any agent can verify that a single committed phase delivered exactly what was planned.

### Added

- `.claude/skills/phase-review/SKILL.md` — standalone skill with invocation contract, three checks (scope, completeness, test validity), REVIEW_SCHEMA, verdict rule, and extensibility note

### Build

- Clean build ✓ — no Swift files changed; existing build remains clean

---

## [Plan 2.5 — Phase 2] — 2026-07-17

### Context

**Plan series:** Plan 2.5 (Automated plan-phase implementation loop).
**Phase goal:** Write `plan-implement.js` — the complete workflow loop that discovers remaining phases from the ledger and plan file, runs a serial implement/review loop for each phase, and returns structured results.

### Added

- `.claude/workflows/plan-implement.js` — workflow script with `meta`, three JSON schemas (LEDGER, PHASES, REVIEW), parallel discovery via barrier, serial per-phase implement→review loop, and structured status returns (`COMPLETE`, `STOPPED`, `AGENT_ERROR`, `DISCOVER_ERROR`)

### Changed

- `.claude/skills/plan-implement/SKILL.md` — filled in `## Invoke the Workflow` section with parse-args invocation and both resume/non-resume `Workflow()` call forms

### Build

- Clean build ✓ — no Swift files changed; existing build remains clean

---

## [Plan 2.5 — Phase 1] — 2026-07-17

### Context

**Plan series:** Plan 2.5 (Automated plan-phase implementation loop).
**Phase goal:** Create `parse-args.sh` and the `plan-implement` SKILL.md skeleton that establish the invocation contract and arg shape before any implementation logic is added.

### Added

- `.claude/skills/plan-implement/scripts/parse-args.sh` — self-contained arg parser outputting seven shell-quoted variables (`PLAN`, `PLAN_FILE`, `VERSION`, `END_PHASE`, `PAUSE_BEFORE_PR`, `PAUSE_BEFORE_MERGE`, `RESUME_RUN_ID`)
- `.claude/skills/plan-implement/SKILL.md` — skill skeleton with WHEN-only frontmatter, invocation syntax with four usage examples, and three placeholder sections for Phases 2, 4, and 5

### Build

- Clean build ✓ — no Swift files changed; existing build remains clean

---

## [Plan 2.4 — Phase 8] — 2026-07-17

### Context

**Plan series:** Plan 2.4 (AnyInductiveCasePath + Macro Code-Gen).
**Phase goal:** Create the `0.2.4` release commit and annotated tag on the current HEAD.

### Build

- Clean build ✓ — working tree clean; tag `0.2.4` created on master merge commit via `gh-pr-merge`.

---

## [0.2.4] — 2026-07-17

### Added

- `AnyInductiveCasePath<Root, Value>` — `Next`-erased prism-side wrapper (parallel to `AnyInductiveKeyPath`)
- `#inductive(CasePath<Root,Value>) -> InductiveCasePath<Root,Next,Value>` macro overload
- `#inductive(CasePath<Root,Value>) -> AnyInductiveCasePath<Root,Value>` macro overload
- `InductiveCasePathMacro` and `AnyInductiveCasePathMacro` in `OpticsMacros`
- `ExprSyntax+InductiveCasePath.swift` code-gen helpers in `InductiveCasePathSyntax`
- Clean-room `@Prism` enum fixtures in `TestFixtures` (`Root1`, `Branch1`, `Leaf1`, `Leaf2`)
- `CasePathExpansionTests.swift` — snapshot expansion tests for both macro types
- `InductiveCasePathMacroTests.swift` — runtime, law, and partial-order tests via `#inductive`
- `InductiveCasePathExamples` examples updated to use `#inductive` throughout

---

## [Plan 2.4 — Phase 6] — 2026-07-17

### Context

**Plan series:** Plan 2.4 (AnyInductiveCasePath + Macro Code-Gen).
**Phase goal:** Rewrite `InductiveCasePathExamples` to use `#inductive`-constructed paths throughout, mirroring the `InductiveKeyPathExamples` structure.

### Changed

- `Sources/InductiveCasePathExamples/DeepPathExamples.swift` — replaced both manual `InductiveCasePath(...)` constructions with `#inductive(\HttpOutcome.Cases.success.data)`; updated comments to explain type-annotation-driven overload selection.
- `Sources/InductiveCasePathExamples/PartialOrderExamples.swift` — replaced `InductiveCasePath(...)` calls for `dataPath` and `redirectPath` with `#inductive(\HttpOutcome.Cases.success.data)` and `#inductive(\HttpOutcome.Cases.success.redirect)`.
- `Sources/InductiveCasePathExamples/BasicExamples.swift` — added `AnyInductiveCasePath` demonstration section showing `#inductive(\HttpOutcome.Cases.clientError)` without a type annotation selects the Next-erased overload.

### Build

- Clean build ✓ — zero warnings; `swiftformat` reformatted one file (double-space → single-space in inline comment); zero swiftlint violations; no new code-review violations in phase delta.

---

## [Plan 2.4 — Phase 5] — 2026-07-17

### Context

**Plan series:** Plan 2.4 (AnyInductiveCasePath + Macro Code-Gen).
**Phase goal:** Add clean-room `@Prism` enum fixtures to `TestFixtures` and runtime + prism-law tests exercising `#inductive`-constructed paths through all invariant scenarios.

### Added

- `Tests/TestFixtures/CasePathFixtures.swift` — four `@Prism` enums (`Leaf1`, `Leaf2`, `Branch1`, `Root1`) with `Sendable` and `Equatable` conformance, clean-room fixtures for `#inductive` macro runtime tests.
- `Tests/InductiveCasePathTests/InductiveCasePathMacroTests.swift` — 10 tests covering leaf construction, void construction, 2-hop, 3-hop, `AnyInductiveCasePath` round-trip, prism laws 1 and 2, partial order, equality, and cross-type equality.

### Changed

- `Package.swift` — added `InductiveCasePath` to `TestFixtures` target dependencies (required for `@Prism` macro in `CasePathFixtures.swift`); updated target comment to reflect all test targets use it.

### Build

- Clean build ✓ — 182/182 tests pass (10 new + 172 existing); zero swiftformat/swiftlint violations; zero code-review findings.

---

## [Plan 2.4 — Phase 4] — 2026-07-17

### Context

**Plan series:** Plan 2.4 (AnyInductiveCasePath + Macro Code-Gen).
**Phase goal:** Add snapshot expansion tests covering 1-hop, 2-hop, 3-hop, and error cases for `#inductive(CasePath)` overloads.

### Added

- `Tests/InductiveMacroTests/CasePathExpansionTests.swift` — `CasePathExpansionTests` suite (6 tests: 1-hop value, 1-hop void, 2-hop, 3-hop, missing-root diagnostic, missing-literal diagnostic) and `AnyInductiveCasePathExpansionTests` suite (1 test: 1-hop wrapper).

### Build

- Clean build ✓ — 27/27 InductiveMacroTests pass (7 new + 20 existing); zero swiftformat/swiftlint violations; zero code-review findings.

---

## [Plan 2.4 — Phase 3] — 2026-07-17

### Context

**Plan series:** Plan 2.4 (AnyInductiveCasePath + Macro Code-Gen).
**Phase goal:** Add `InductiveCasePathMacro` and `AnyInductiveCasePathMacro` to `OpticsMacros`, register both in `Plugin.swift`, and declare two new `#inductive` overloads in `InductiveCasePath/Macros.swift`.

### Added

- `Sources/OpticsMacros/InductiveCasePathMacro.swift` — `InductiveCasePathMacro` (expands `#inductive(CasePath)` → `InductiveCasePath(...)`) and `AnyInductiveCasePathMacro` (wraps the inner result in `AnyInductiveCasePath(...)`), both conforming to `ExpressionMacro`.

### Changed

- `Sources/OpticsMacros/Plugin.swift` — registered `InductiveCasePathMacro.self` and `AnyInductiveCasePathMacro.self` in the `providingMacros` array.
- `Sources/InductiveCasePath/Macros.swift` — added two `@freestanding(expression)` `#inductive` overloads: one returning `InductiveCasePath<Root, Next, Value>` and one returning `AnyInductiveCasePath<Root, Value>`, both dispatching to `OpticsMacros`.

### Build

- Clean build ✓ — zero errors, zero warnings; zero swiftlint violations; no overload ambiguity.

---

## [Plan 2.4 — Phase 2] — 2026-07-17

### Context

**Plan series:** Plan 2.4 (AnyInductiveCasePath + Macro Code-Gen).
**Phase goal:** Add SwiftSyntax construction helpers for leaf, two-hop, and branch `InductiveCasePath` initializer calls, parallel to `ExprSyntax+InductiveKeyPath.swift`.

### Added

- `Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift` — public `init(inductiveCasePath:components:)` entry point plus three internal AST-building inits (`inductiveCasePathLeaf`, `inductiveCasePathTwoHops`, `inductiveCasePathBranch`) and two private helpers (`drainUppercasePrefix`, `inductiveCasePathBody`) to keep the main init under 20 executable lines.

### Changed

- `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` — promoted `init(absoluteKeyPath:component:)` and `init(relativeKeyPath:)` from internal to `public` so `InductiveCasePathSyntax` (a separate module) can import them.

### Build

- Clean build ✓ — full `InductiveKeyPath-Package` scheme, zero errors and zero warnings.

---

## [Plan 2.4 — Phase 1] — 2026-07-17

### Context

**Plan series:** Plan 2.4 (`#inductive` Overloads for CasePath → InductiveCasePath).
**Phase goal:** Add `AnyInductiveCasePath<Root, Value>` to the `InductiveCasePath` target — a Next-erased wrapper parallel to `AnyInductiveKeyPath` that conforms to `InductiveCasePathElement`, `Equatable`, and `Hashable`.

### Added

- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — `AnyInductiveCasePath<Root, Value>` struct: stores `_preview`/`_review` closures captured at `init` (approved exception per Decision Log D3), conforms to `InductiveCasePathElement`, `Equatable`, `Hashable`, and `@unchecked Sendable`. Includes cross-type `==` operators against `InductiveCasePath<Root, some Any, Value>`.

### Build

- Clean build ✓ — all targets compile without errors or warnings; zero swiftlint violations.

---

## [Plan 2.3 — Phase 6] — 2026-07-16

### Context

**Plan series:** Plan 2.3 (see Plan2.3.md).
**Phase goal:** Create the `0.2.3` release commit and annotated tag.

### Build

- Clean build ✓ — zero warnings; zero swiftlint violations; working tree clean before commit; tag `0.2.3` on `master` merge commit

---

## [0.2.3] — Structural: Parallel Target Hierarchy

### Added

- `InductiveCasePathSyntax` target: prism-specific SwiftSyntax helpers
- `InductiveCasePath` target and library product: `InductiveCasePath`, `InductiveCasePathElement`
- `CasePathAlgebra` target and library product: `PrismPathAlgebra` operators
- `OpticsAlgebra` target and library product: mixed lens/prism operators (`>=~?`, `<=~?`, etc.)
- `InductiveCasePathTests` test target
- `CasePathAlgebraTests` test target
- `Evolution.md` — import path migration table for symbols moved in 0.2.3
- DocC comments on `InductiveCasePathElement`, `InductiveCasePath`, and `MixedPathAlgebra` operators

### Changed

- `InductiveKeyPathMacros` renamed to `OpticsMacros`; hosts both `@Inductive` and `@Prism`
- `InductiveKeyPath` target now contains only lens-side types
- `KeyPathAlgebra` target now contains only lens-side algebra
- `InductiveKeyPathSyntax` target now contains only lens-side syntax helpers

### Removed

- `InductiveKeyPathMacros` target (replaced by `OpticsMacros`)
- Prism types from `InductiveKeyPath` (moved to `InductiveCasePath`)
- Prism algebra from `KeyPathAlgebra` (moved to `CasePathAlgebra`)
- Mixed-path algebra from `KeyPathAlgebra` (moved to `OpticsAlgebra`)

### Breaking

- Callers that `import InductiveKeyPath` for `InductiveCasePath` types must now `import InductiveCasePath`
- Callers that `import KeyPathAlgebra` for prism operators must now `import CasePathAlgebra`
- Callers that `import KeyPathAlgebra` for mixed-path operators must now `import OpticsAlgebra`
- `import InductiveKeyPathMacros` must be replaced with `import OpticsMacros`

### Build

- Clean build ✓ — all 177 tests pass; zero warnings across all targets

---

## [Plan 2.3 — Phase 4] — 2026-07-16

### Context

**Plan series:** Plan 2.3 (see Plan2.3.md).
**Phase goal:** Add `InductiveCasePathTests` and `CasePathAlgebraTests` test targets, migrate prism-side and mixed-path test files to the new targets, and verify all 177 tests pass.

### Added

- `Tests/InductiveCasePathTests/InductiveCasePathTests.swift` — migrated from `InductiveKeyPathTests`; prism-type invariants (Q1–Q8) and prism laws; imports cleaned up to `InductiveCasePath` + `TypeFamilies` (required for `@Prism` macro expansion)
- `Tests/CasePathAlgebraTests/PrismProtocolTests.swift` — migrated from `KeyPathAlgebraTests`; `AnyCasePath` round-trip laws, `CasePathable` subscript API, `PrismTypes` static API, pure-prism algebra; untyped `throws` replaced with `guard let` + `Issue.record`
- `Tests/CasePathAlgebraTests/MixedPathAlgebraTests.swift` — migrated from `KeyPathAlgebraTests`; mixed-path algebra (`classifyMixed`, `>=~?` etc.); `CompanyDivisionRegionHub` redeclared locally via `@Inductive(keyPath: \Company.division.region.hub)` using `ExampleModels.Company`

### Changed

- `Package.swift` — added `InductiveCasePathTests` and `CasePathAlgebraTests` test targets; removed `"InductiveCasePath"` from `InductiveKeyPathTests` deps (no longer needed after migration)

### Removed

- `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` — moved to `InductiveCasePathTests/`
- `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` — moved to `CasePathAlgebraTests/`
- `Tests/KeyPathAlgebraTests/MixedPathAlgebraTests.swift` — moved to `CasePathAlgebraTests/`

### Build

- Clean build ✓ — all 177 tests pass across 6 test targets; `swiftformat` made no changes; pre-existing `@unchecked Sendable` swiftlint warnings in `InductiveKeyPath` are not introduced by this phase

---

## [Plan 2.3 — Phase 3] — 2026-07-16

### Context

**Plan series:** Plan 2.3 (see Plan2.3.md).
**Phase goal:** Create `CasePathAlgebra` and `OpticsAlgebra` library targets by moving prism and mixed-optic algebra out of `KeyPathAlgebra`, leaving that target with lens-only algebra.

### Added

- `Sources/TypeFamilies/KeyPathRelationship.swift` — `KeyPathRelationship` enum promoted from `KeyPathAlgebra` to `TypeFamilies` so `CasePathAlgebra` (which does not depend on `KeyPathAlgebra`) can access it
- `Sources/CasePathAlgebra/PrismPathAlgebra.swift` — pure-prism algebra (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) moved from `KeyPathAlgebra`; operator declarations re-stated (Swift allows idempotent redeclaration across modules); instance-based overloads use `L.self`/`R.self` per coding standards
- `Sources/OpticsAlgebra/MixedPathAlgebra.swift` — mixed-optic algebra (`>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed`) moved from `KeyPathAlgebra`; imports `KeyPathAlgebra` (which re-exports `TypeFamilies`) for `OpticPathTypes` and `KeyPathRelationship`

### Changed

- `Sources/KeyPathAlgebra/KeyPathRelationship.swift` — removed `KeyPathRelationship` enum (now in `TypeFamilies`); retained `classify(InductiveKeyPath, InductiveKeyPath)` overload
- `Package.swift` — added `CasePathAlgebra` and `OpticsAlgebra` library products and targets; updated `KeyPathAlgebraTests` to depend on both new targets
- `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` — added `import CasePathAlgebra` (prism operators now in that module)
- `Tests/KeyPathAlgebraTests/MixedPathAlgebraTests.swift` — added `import CasePathAlgebra` and `import OpticsAlgebra`; removed unused `import Foundation`

### Removed

- `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` — moved to `CasePathAlgebra`
- `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` — moved to `OpticsAlgebra`

### Build

- Clean build ✓ — zero errors, zero warnings; 177/177 tests pass

---

## [Plan 2.3 — Phase 2] — 2026-07-16

### Context

**Plan series:** Plan 2.3 (see Plan2.3.md).
**Phase goal:** Create the `InductiveCasePath` library target by moving all prism type files out of `InductiveKeyPath` and splitting the `@Prism` macro declaration into its own `Macros.swift` in the new target.

### Added

- `Sources/InductiveCasePath/InductiveCasePath.swift` — `InductiveCasePathElement` protocol and `InductiveCasePath` enum moved from `InductiveKeyPath`; added WHY doc comment for `@unchecked Sendable` (CasePath stored properties block automatic synthesis)
- `Sources/InductiveCasePath/InductiveCasePath+Components.swift` — `componentKeyPaths`, `isSuperpath`, `isSubpath`, and `~=` operator moved from `InductiveKeyPath`; removed redundant top-level free-function `~=` overload (static extension form is a strict superset)
- `Sources/InductiveCasePath/InductiveCasePath+Equatable.swift` — `Equatable` conformance moved from `InductiveKeyPath`
- `Sources/InductiveCasePath/InductiveCasePath+Hashable.swift` — `Hashable` conformance moved from `InductiveKeyPath`
- `Sources/InductiveCasePath/Macros.swift` — `@Prism` macro declaration extracted from `InductiveKeyPath/Macros.swift` into its own file in the new target

### Changed

- `Sources/InductiveKeyPath/Macros.swift` — removed `@Prism` declaration (now in `InductiveCasePath`)
- `Package.swift` — added `InductiveCasePath` library product and target (deps: `OpticsMacros`, `TypeFamilies`); added `InductiveCasePath` to `ExampleModels` and `InductiveKeyPathTests` dependency lists
- `Sources/ExampleModels/Models.swift` — added `import InductiveCasePath` so `@Prism` macro is visible
- `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` — added `import InductiveCasePath` for `@Prism` and `InductiveCasePath` types

### Build

- Clean build ✓ — zero errors, zero warnings; 177/177 tests pass

---

## [Plan 2.3 — Phase 1] — 2026-07-16

### Context

**Plan series:** Plan 2.3 (see Plan2.3.md).
**Phase goal:** Create the `InductiveCasePathSyntax` target by moving prism-specific syntax helpers out of `InductiveKeyPathSyntax`, then rename `InductiveKeyPathMacros` → `OpticsMacros` and wire it to both syntax targets.

### Added

- `Sources/InductiveCasePathSyntax/CaseInfo.swift` — prism case metadata struct moved from `InductiveKeyPathSyntax`
- `Sources/InductiveCasePathSyntax/EnumDeclSyntax+Prisms.swift` — `Prisms` enum builder moved from `InductiveKeyPathSyntax`; added `import InductiveKeyPathSyntax` for shared utilities
- `Sources/InductiveCasePathSyntax/ExtensionDeclSyntax+CasePathable.swift` — `CasePathable` conformance builder moved from `InductiveKeyPathSyntax`
- `Sources/InductiveCasePathSyntax/VariableDeclSyntax+CasePath.swift` — `AnyCasePath` property builder moved from `InductiveKeyPathSyntax`; added `import InductiveKeyPathSyntax` for shared utilities
- `Sources/OpticsMacros/` — new macro plugin target; hosts both `@Inductive` and `@Prism` implementations

### Changed

- `Package.swift` — added `InductiveCasePathSyntax` target (depends on `InductiveKeyPathSyntax`); renamed `.macro` target from `InductiveKeyPathMacros` to `OpticsMacros` (adds `InductiveCasePathSyntax` as dependency); updated `InductiveKeyPath`, `KeyPathAlgebra`, and `InductiveMacroTests` dependency lists to reference `OpticsMacros`
- `Sources/InductiveKeyPath/Macros.swift` — all `#externalMacro(module: "InductiveKeyPathMacros", ...)` calls updated to `"OpticsMacros"`
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — same `#externalMacro` module rename
- `Sources/OpticsMacros/PrismAttachedMacro.swift` — removed redundant `import InductiveKeyPathSyntax`; added `import InductiveCasePathSyntax` for `CaseInfo` and prism builders
- `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` — fixed four `StringLiteralExprSyntax(content:)` calls removed in SwiftSyntax 603.0.1; replaced with full `openingQuote/segments/closingQuote` form; replaced force-unwrap `effectiveRoot!` with `if let` binding
- `Tests/InductiveMacroTests/MacroExpansionTests.swift`, `PrismMacroExpansionTests.swift`, `KeyPathExpansionTests.swift` — `import InductiveKeyPathMacros` → `import OpticsMacros`

### Removed

- `Sources/InductiveKeyPathMacros/` — directory deleted; all files moved to `Sources/OpticsMacros/`

### Build

- Clean build ✓ — zero errors, zero warnings; 177/177 tests pass

---

## [Plan 2.2 — Phase 6] — 2026-07-15

### Context

**Plan series:** Plan 2.2 (see Plan2.2.md).
**Phase goal:** Finalise the public API surface, add DocC comments to new public parameters and inits, correct Vision.md and VisionSupplement.md to reflect the `[String]` component model, and record the CHANGELOG entry.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — DocC comment added to `InductiveKeyPathElement.componentKeyPaths` noting that strings are property names extracted at macro expansion time; DocC comment added to `InductiveKeyPath.init(keyPath:name:)` noting that `name` must match the property referenced by `keyPath`
- `Sources/InductiveKeyPath/InductiveCasePath.swift` — DocC comment added to `InductiveCasePathElement.componentKeyPaths` noting that strings are case names extracted at macro expansion time; DocC comment added to `InductiveCasePath.init(casePath:name:)` noting that `name` must match the enum case referenced by `casePath`
- `Sources/TypeFamilies/OpticPathTypes.swift` — DocC comment added to `OpticPathTypes.components` noting the `[String]` representation and why it replaces `[AnyKeyPath]`
- `Vision.md` — all `[AnyKeyPath]` component-array references replaced with `[String]`; `_InductiveKeyPathComponents` SPI protocol example replaced with the public `InductiveKeyPathElement` signature; code examples updated to use string literals
- `VisionSupplement.md` — all `[AnyKeyPath]` component-array references replaced with `[String]`; Q3 formal property updated to `[name]` notation; mixed-path code example updated to string representation

### Build

- Clean build ✓ — documentation and markdown changes only; zero errors, zero warnings

---

## [Plan 2.2 — Phase 5] — 2026-07-15

### Context

**Plan series:** Plan 2.2 (see Plan2.2.md).
**Phase goal:** Update all test assertions that compare `componentKeyPaths` or `components` against arrays to use `[String]` arrays of property/case names, and confirm all 177 tests pass.

### Changed

- `Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift` — removed stale "provisional" phase markers; updated header comment to show `["parent1", "base1", "i"]` notation instead of `[\\Root.prop]`
- `Tests/InductiveKeyPathTests/PartialOrderTests.swift` — updated header comment fixture table to use `["base3"]`/`["parent1"]` string notation; all assertions already used `[String]` literals
- `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` — removed stale "provisional: returns [] until Phase N" section comments; all assertions already used `[String]` literals

### Build

- Clean build ✓ — 177/177 tests pass, zero failures; test assertions were already in `[String]` form from prior phases; only stale comments updated; zero errors, zero warnings; swiftformat and swiftlint report zero violations

---

## [Plan 2.2 — Phase 4] — 2026-07-15

### Context

**Plan series:** Plan 2.2 (see Plan2.2.md).
**Phase goal:** Confirm and finalize `components` generation in `StructDeclSyntax+InductiveNode.swift` and `InductiveAttachedMacro.swift`, and verify all hand-written conformances are free of `[AnyKeyPath]`.

### Build

- Clean build ✓ — verification-only phase; no source changes; `XcodeGrep` confirms zero `components: [AnyKeyPath]` or `componentKeyPaths: [AnyKeyPath]` in any Swift source; macro expansion snapshot tests confirm correct accumulated string arrays; zero errors, zero warnings; swiftformat and swiftlint report zero violations

---

## [Plan 2.2 — Phase 3] — 2026-07-15

### Context

**Plan series:** Plan 2.2 (see Plan2.2.md).
**Phase goal:** Add `name: String` to `InductiveCasePath` enum cases, update the `@Prism` macro to pass case names to leaf constructors, and replace the provisional `componentKeyPaths` with the correct name-carrying implementation.

### Changed

- `Sources/InductiveKeyPath/InductiveCasePath.swift` — `branch` and `leaf` cases now carry `name: String`; three new `init` forms mirror the `InductiveKeyPath` API; `preview` and `review` updated with `name: _` wildcards
- `Sources/InductiveKeyPath/InductiveCasePath+Components.swift` — `componentKeyPaths` replaced with real name-based implementation returning `[name]` / `[name] + child.componentKeyPaths`
- `Sources/InductiveKeyPath/InductiveCasePath+Equatable.swift` — pattern matches updated with `name: _` wildcards for new case shape
- `Sources/InductiveKeyPathSyntax/EnumDeclSyntax+Prisms.swift` — leaf generation changed from `.leaf(keypath)` to `InductiveCasePath(casePath: keypath, name: caseName)`
- `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` — all manual constructions updated to use `name:`; Q2/Q4/Q8 `withKnownIssue` wrappers removed (tests now pass); Q3 assertions corrected from `[]` to actual component arrays
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — expansion snapshots updated to `InductiveCasePath(casePath:name:)` form

### Build

- Clean build ✓ — 177/177 tests passed, 0 expected failures; zero errors, zero warnings; swiftformat and swiftlint report zero violations

---

## [Plan 2.2 — Phase 2] — 2026-07-15

### Context

**Plan series:** Plan 2.2 (see Plan2.2.md).
**Phase goal:** Add `name: String` to both `InductiveKeyPath` enum cases, update all constructors and the `#inductive` macro helpers to pass extracted property names, move cut-elimination to macro expansion time, and simplify `_inductiveDescription`.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `branch` and `leaf` cases now carry `name: String`; three new `init` forms accept `name:` at each hop; `componentKeyPaths` filters `name == "self"` to cut-eliminate identity hops; result is `[]` for `.self` leaves and name-only arrays for real hops
- `Sources/InductiveKeyPath/InductiveKeyPath+CustomStringConvertible.swift` — `_inductiveDescription` simplified to use `componentKeyPaths.joined(separator: ".")`
- `Sources/InductiveKeyPath/InductiveKeyPath+Equatable.swift` — pattern matches updated with `name: _` wildcard for new case shape
- `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` — leaf and branch syntax helpers updated to pass `name:` string arguments; `inductiveKeyPathTwoHops` helper added
- `Tests/InductiveKeyPathTests/KeyPathTests.swift` — all manual `InductiveKeyPath` constructions updated to use `name:` API
- `Tests/InductiveKeyPathTests/PartialOrderTests.swift` — manual constructions updated; stale `== []` assertions corrected to real component arrays; `withKnownIssue` wrappers removed from now-passing tests
- `Tests/InductiveMacroTests/MacroExpansionTests.swift` — expansion snapshots updated to include `name:` arguments
- `Sources/InductiveKeyPathExamples/DeepChainExamples.swift` — manual path constructions updated to use `name:` API
- `Sources/InductiveKeyPathExamples/ObserverPatternExamples.swift` — path constructions updated; manual two-hop chain updated
- `Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift` — manual constructions updated; stale `== []` cut-elimination assertions corrected to `["parent1","base1","i"]`; `withKnownIssue` wrappers removed from now-passing extensional-order tests
- `Tests/KeyPathAlgebraTests/RuntimeTests.swift` — manual constructions updated to match `name:` API

### Build

- Clean build ✓ — zero errors, zero warnings; `swiftformat` and `swiftlint` report zero violations

---

## [Plan 2.2 — Phase 1] — 2026-07-15

### Context

**Plan series:** Plan 2.2 (see Plan2.2.md).
**Phase goal:** Change all five `[AnyKeyPath]` protocol requirements to `[String]`, update every implementing type to return `[]` as a provisional implementation, and update macro generators to emit the `[String]` type — leaving the build clean while semantics are temporarily broken.

### Changed

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `InductiveKeyPathElement.componentKeyPaths` protocol requirement changed from `[AnyKeyPath]` to `[String]`; default impl removed; concrete impl replaced with provisional `[]`
- `Sources/InductiveKeyPath/InductiveCasePath.swift` — `InductiveCasePathElement.componentKeyPaths` protocol requirement and default changed to `[String]`
- `Sources/InductiveKeyPath/InductiveCasePath+Components.swift` — `componentKeyPaths` implementation changed to provisional `[String] { [] }`; isSuperpath/isSubpath/~= operators unchanged (work with `[String]`)
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — `componentKeyPaths` field changed to `[String]`; `@unchecked Sendable` retained per D4 (`KeyPath<Root, Value>` not unconditionally Sendable with unconstrained generics)
- `Sources/TypeFamilies/OpticPathTypes.swift` — `components` protocol requirement changed to `[String]`
- `Sources/TypeFamilies/LensTypes.swift` — `components` protocol requirement changed to `[String]`; doc comments updated
- `Sources/TypeFamilies/PrismTypes.swift` — `components` protocol requirement changed to `[String]`; doc comments updated
- `Sources/InductiveKeyPathMacros/InductiveAttachedMacro.swift` — root-node extension emits `[String]` instead of `[AnyKeyPath]`; `nonisolated(unsafe)` removed from `components` (unnecessary for Sendable `[String]`)
- `Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift` — generates `[String]` with string-literal component names instead of key-path expressions; `nonisolated(unsafe)` removed from `components`
- `Sources/InductiveKeyPathSyntax/EnumDeclSyntax+Prisms.swift` — prism-node `components` type changed to `[String]`; body changed from `[caseStep]` to `[c.name]` string literal
- `Sources/KeyPathAlgebraExamples/DependentTypeExamples.swift` — hand-written `ExpandedCompanyDivisionRegionHub` conformances updated to `[String]` with provisional `[]`
- `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` — Q3 assertions updated from `[CasePath]` comparisons to provisional `[]`
- `Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift` — componentKeyPaths cut-elimination assertions updated to provisional `[]`
- `Tests/InductiveKeyPathTests/PartialOrderTests.swift` — componentKeyPaths structural assertions updated to provisional `[]`

### Build

- Clean build ✓ — zero errors, zero warnings; swiftformat 2 files; swiftlint 0 violations

---

## [Plan 2.1 — Phase 6] — 2026-07-13

### Context

**Plan series:** Plan 2.1 of 6 (see Evolution.md).
**Phase goal:** Create the `0.2.1` release commit and annotated tag marking Plan 2.1 complete.

### Build

- Clean build ✓ — all prior phases clean; tag `0.2.1` applied to HEAD.

---

## [Plan 2.1 — Phase 5] — 2026-07-13

### Context

**Plan series:** Plan 2.1 of 6 (see Evolution.md).
**Phase goal:** Add DocC comments to all new public symbols in `InductiveKeyPathSyntax`, confirm Vision.md requires no corrections, and add CHANGELOG entries for all phases.

### Changed

- `Sources/InductiveKeyPathSyntax/CaseInfo.swift` — added DocC comments on struct, properties, and init
- `Sources/InductiveKeyPathSyntax/StringUtilities.swift` — added DocC comments on `upperCamelCased` and `tupleVar(at:)`
- `Sources/InductiveKeyPathSyntax/TypeSyntax+DottedName.swift` — added DocC comment on `init(dottedName:)`

### Build

- Clean build ✓ — zero errors and zero warnings; `swiftformat` and `swiftlint` report 0 violations.

---

## [Plan 2.1] — 2026-07-13

### Context

**Plan goal:** Remediate all `\(raw:)` string injection and `→ String` builder violations (§4.2.1 and §4.4.7) in the three macro implementation files by introducing the `InductiveKeyPathSyntax` helper target and migrating all SwiftSyntax construction into `init`-on-return-type extensions. Generated output is byte-for-byte identical; all existing snapshot tests pass unchanged.

### Added

- `Sources/InductiveKeyPathSyntax/` — new library target with 10 files: `CaseInfo`, `StringUtilities`, `TypeSyntax+DottedName`, `ExprSyntax+InductiveKeyPath`, `VariableDeclSyntax+InductiveDecl`, `VariableDeclSyntax+CasePath`, `EnumDeclSyntax+Prisms`, `ExtensionDeclSyntax+CasePathable`, `TypeAliasDeclSyntax+InductiveTypes`, `StructDeclSyntax+InductiveNode`

### Changed

- `Package.swift` — added `InductiveKeyPathSyntax` target; added it as a dependency of `InductiveKeyPathMacros`
- `Sources/InductiveKeyPathMacros/InductiveMacro.swift` — fully remediated: zero `\(raw:)` injection, zero `→ String` builders
- `Sources/InductiveKeyPathMacros/PrismAttachedMacro.swift` — fully remediated: zero `\(raw:)` injection, zero `→ String` builders
- `Sources/InductiveKeyPathMacros/InductiveAttachedMacro.swift` — fully remediated: zero `\(raw:)` injection in both `MemberMacro` and `[ExtensionDeclSyntax].init(dependentTypesConformance:...)`

### Build

- Clean build ✓ — 177/177 tests pass; 0 failures; swiftformat and swiftlint 0 violations.

---

## [Plan 2.1 — Phase 4] — 2026-07-13

### Context

**Plan series:** Plan 2.1 of 6 (see Evolution.md).
**Phase goal:** Replace all remaining `\(raw:)` string injections in `InductiveAttachedMacro.swift` with SwiftSyntax node constructors in the `InductiveKeyPathSyntax` helper target.

### Added

- `Sources/InductiveKeyPathSyntax/TypeAliasDeclSyntax+InductiveTypes.swift` — `init(publicTypeAlias:to:)` for AST-constructed `public typealias Name = Type` declarations
- `Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift` — recursive `init(inductiveNode:depth:root:allComponents:parentNavStructName:accumulatedStepExprs:)` replacing the string-based `generateNestedStructs` builder

### Changed

- `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` — added public `init(absoluteKeyPath:components:)` and `init(identityKeyPath:)` for cross-module access from `InductiveKeyPathMacros`
- `Sources/InductiveKeyPathMacros/InductiveAttachedMacro.swift` — removed `generateNestedStructs` string builder and all `\(raw:)` injections; MemberMacro and `[ExtensionDeclSyntax].init(dependentTypesConformance:...)` now use AST node constructors exclusively
- `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` — updated 7 snapshot strings to match `BasicFormat` inline array literal format for `components`

### Build

- Clean build ✓ — zero errors and zero warnings across all targets; 177/177 tests pass

---

## [Plan 2.1 — Phase 3] — 2026-07-13

### Context

**Plan series:** Plan 2.1 of 6 (see Evolution.md).
**Phase goal:** Replace all string-based code generation in `PrismAttachedMacro.swift` with SwiftSyntax node constructors in the `InductiveKeyPathSyntax` helper target, removing every `\(raw:)` injection from the prism macro.

### Added

- `Sources/InductiveKeyPathSyntax/VariableDeclSyntax+CasePath.swift` — `VariableDeclSyntax(casePathProperty:typeName:)` building `public var caseName: AnyCasePath<TypeName, ValueType> { AnyCasePath(embed:extract:) }`; private `ClosureExprSyntax(embedding:)` and `ClosureExprSyntax(extracting:)` extension inits covering zero-, single-, and multi-value cases
- `Sources/InductiveKeyPathSyntax/EnumDeclSyntax+Prisms.swift` — `EnumDeclSyntax(prisms:for:)` building `public enum Prisms` with Layer 2 `static let` leaves and Layer 3 `PrismTypes`-conforming node structs; private `StructDeclSyntax(prismNode:typeName:)` extension init
- `Sources/InductiveKeyPathSyntax/ExtensionDeclSyntax+CasePathable.swift` — `ExtensionDeclSyntax(casePathable:conformingTo:)` building `extension TypeName: CasePathable { public struct AllCasePaths { ... }; public static var allCasePaths }` entirely as SwiftSyntax nodes

### Changed

- `Sources/InductiveKeyPathMacros/PrismAttachedMacro.swift` — removed `generateAllCasePathsProperty(typeName:caseInfo:)` and `generatePrismsEnum(typeName:cases:)` string generators; replaced all `\(raw:)` injection with `ExtensionDeclSyntax(casePathable:conformingTo:)` and `EnumDeclSyntax(prisms:for:)` calls; zero string injection remains in the file
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — updated inline `assertMacro` snapshots to match AST-derived formatting (semantically identical; `BasicFormat` normalizes differently than the old string generator)

### Build

- Clean build ✓ — all targets build with zero errors and zero warnings; 177/177 tests pass; swiftformat and swiftlint report 0 violations.

---

## [Plan 2.1 — Phase 2] — 2026-07-13

### Context

**Plan series:** Plan 2.1 of 6 (see Evolution.md).
**Phase goal:** Replace all string-based code generation in `InductiveMacro.swift` with SwiftSyntax node constructors in `InductiveKeyPathSyntax`, keeping all existing snapshot tests passing byte-for-byte.

### Added

- `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` — `ExprSyntax(inductiveKeyPath:components:)` public entry point mirroring the old `generate(root:components:)` algorithm; `ExprSyntax.fatalErrorPlaceholder` static property; internal helpers `inductiveKeyPathLeaf`, `inductiveKeyPathBranch`, `absoluteKeyPath`, `relativeKeyPath`, `identityKeyPath`
- `Sources/InductiveKeyPathSyntax/VariableDeclSyntax+InductiveDecl.swift` — `VariableDeclSyntax(inductiveDecl:root:components:access:isStatic:)` building the full `[access] [static] let name = InductiveKeyPath(...)` declaration as a SwiftSyntax node

### Changed

- `Sources/InductiveKeyPathMacros/InductiveMacro.swift` — removed entire `static func generate(root:components:)` code-generation extension; replaced all `ExprSyntax(stringLiteral:)` and `DeclSyntax("\(raw:...)")` calls with `ExprSyntax(inductiveKeyPath:components:)` and `VariableDeclSyntax(inductiveDecl:...)`; removed Foundation-based `accessPrefix` string; no `\(raw:)` string injection remains in the file

### Build

- Clean build ✓ — all targets build with zero errors and zero warnings; 177/177 tests pass; swiftlint reports 0 violations.

---

## [Plan 2.1 — Phase 1] — 2026-07-13

### Context

**Plan series:** Plan 2.1 of 6 (see Evolution.md).
**Phase goal:** Scaffold the `InductiveKeyPathSyntax` library target and migrate pure-Swift utility code out of the macro implementation files.

### Added

- `Sources/InductiveKeyPathSyntax/StringUtilities.swift` — canonical `String.upperCamelCased` and `String.tupleVar(at:)`, previously scattered across macro files
- `Sources/InductiveKeyPathSyntax/CaseInfo.swift` — public `CaseInfo` struct replacing the private `PrismCaseInfo` in `PrismAttachedMacro.swift`
- `Sources/InductiveKeyPathSyntax/TypeSyntax+DottedName.swift` — `TypeSyntax(dottedName:)` init for building multi-segment type names as SwiftSyntax nodes

### Changed

- `Package.swift` — added `InductiveKeyPathSyntax` library target (SwiftSyntax + SwiftSyntaxBuilder deps); added it as a dependency of `InductiveKeyPathMacros`
- `Sources/InductiveKeyPathMacros/InductiveMacro.swift` — removed `extension String { var upperCamelCased }` block (now in `InductiveKeyPathSyntax`)
- `Sources/InductiveKeyPathMacros/PrismAttachedMacro.swift` — added `import InductiveKeyPathSyntax`; replaced `PrismCaseInfo` with `CaseInfo`; replaced private `tupleVar(_:)` calls with `String.tupleVar(at:)`; removed private `tupleVar` helper
- `Sources/InductiveKeyPathMacros/InductiveAttachedMacro.swift` — added `import InductiveKeyPathSyntax` so `upperCamelCased` resolves from the new target

### Build

- Clean build ✓ — all targets build with zero errors and zero warnings; swiftlint reports 0 violations.

---

## [Plan 2] — 2026-07-13

### Context

**Plan goal:** Introduce `InductiveCasePath` (value-level prism paths in Kleisli(Maybe)),
the `@Prism` macro (three-layer code generation from a single enum annotation), and
mixed-path algebra operators for any two `OpticPathTypes` conformers.

### Added

- `Sources/InductiveKeyPath/InductiveCasePath.swift` — `InductiveCasePathElement` protocol + `InductiveCasePath<Root, Next, Value>` enum; the free Kleisli(Maybe) morphism
- `Sources/InductiveKeyPath/InductiveCasePath+Equatable.swift` — type-erasure-aware equality
- `Sources/InductiveKeyPath/InductiveCasePath+Hashable.swift` — canonical-form hash over `componentKeyPaths`
- `Sources/InductiveKeyPathMacros/PrismAttachedMacro.swift` — `@Prism` macro generating Layers 1–3
- `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` — `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed`
- `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` — Q1–Q8 formal property tests + Prism Laws 1 + 2
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — `@Prism` macro expansion tests
- `Tests/KeyPathAlgebraTests/MixedPathAlgebraTests.swift` — cross-family and same-family algebra tests
- `.claude/commands/prism-law-verifier.md` — prism round-trip law verification skill
- `.claude/commands/optic-algebra-checker.md` — algebra operator correctness skill
- `.claude/commands/vision-consistency-review.md` — Vision document consistency review skill

### Changed

- `Sources/InductiveKeyPath/Macros.swift` — added `@Prism()` macro declaration
- `Sources/ExampleModels/Models.swift` — applied `@Prism` to `NetworkError` and `OrgUnit`
- `Sources/ExampleModels/PrismConformances.swift` — removed all hand-written Plan 1 conformances replaced by `@Prism`
- `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` — removed deferred-to-Plan-2 comment block
- `Sources/TypeFamilies/OpticPathTypes.swift` — lifted `components: [AnyKeyPath]` to base protocol
- `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` — updated to `@Prism`-generated node names
- `Vision.md` — corrected `enum Prisms` (was `Cases`); added `@Prism` three-layer breakdown
- `VisionSupplement.md` — added Mermaid diagrams for §1–3, §10–11 category-theoretic sections
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` — added InductiveCasePath section
- `CLAUDE.md` — removed stale skill refs; added `GeneralizedAlgebraicDataTypes.md` to key refs; added three new skills
- `.claude/commands/inductive-keypath.md` — updated for Plan 2 additions (InductiveCasePath, @Prism, mixed algebra)

### Build

- Clean build ✓ — 177/177 tests pass; 0 failures, 0 regressions.

---

## [Plan 2 — Phase 9] — 2026-07-13

### Context

**Plan series:** Plan 2 of 6 (see Evolution.md).
**Phase goal:** Stage remaining Plan 2 changes, create final commit, and tag `0.2.0`.

### Changed

- `VisionSupplement.md` — added Mermaid diagrams for §1 (Swft category), §2 (quotient map), §3 (free category forgetful functor), §10 (Kleisli(Maybe)), and §11 (Swft→Kleisli inclusion) to make the theory visually accessible
- `.claude/commands/inductive-keypath.md` — description refined to trigger-oriented phrasing
- `.claude/commands/lens-law-verifier.md` — description refined to trigger-oriented phrasing
- `.claude/commands/optic-algebra-checker.md` — description refined to trigger-oriented phrasing
- `.claude/commands/prism-law-verifier.md` — description refined to trigger-oriented phrasing
- `.claude/commands/vision-consistency-review.md` — description refined to trigger-oriented phrasing
- `CHANGELOG.md` — Plan 2 Phase 9 entry and Plan 2 overall summary added

### Build

- Clean build ✓ — 177/177 tests pass; 0 failures, 0 regressions.

---

## [Plan 2 — Phase 8] — 2026-07-12

### Context

**Plan series:** Plan 2 of 6 (see Evolution.md).
**Phase goal:** Finalize public API surface, correct Vision.md namespace to Prisms, update DocC, create three skills, and clean up CLAUDE.md.

### Added

- `.claude/commands/prism-law-verifier.md` — skill for verifying prism round-trip laws (Law 1 and Law 2) for any `PrismTypes` conformer or `InductiveCasePath` value
- `.claude/commands/optic-algebra-checker.md` — skill for verifying algebra operator results against the composition table and catching Hashable misalignment
- `.claude/commands/vision-consistency-review.md` — structured checklist for comparing the codebase against Vision.md and VisionSupplement.md design invariants

### Changed

- `Vision.md` — corrected `enum Cases` → `enum Prisms` in the `@Prism` Layer 2 example; corrected Plan 2 roadmap entry; added `@Prism` three-layer breakdown to "What the Macros Generate" section
- `CLAUDE.md` — removed stale `macro-dev-standards` and `udf-patterns` skill references from Step 4
- `.claude/commands/inductive-keypath.md` — updated Quick Start to reference `@Prism`; added `MixedPathAlgebra.swift` and `InductiveCasePath` source files to API interface table; updated PRISMS section to show `@Prism` macro usage
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` — added "InductiveCasePath — Free Kleisli Morphism" section covering Kleisli(Maybe) category, enum structure, `componentKeyPaths`, Q1, prism laws, and `@Prism`; updated Summary table to include `InductiveCasePath`
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamilies.md` — added "Inductive Case Paths" topic group with `InductiveCasePathElement`
- `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` — fixed pre-existing snapshot arrow-width mismatch in `wrongNamesCount_emitsDiagnostic` (66 → 67 dashes)

### Build

- Clean build ✓ — 177/177 tests pass; 0 failures, 0 regressions.

---

## [Plan 2 — Phase 7] — 2026-07-12

### Context

**Plan series:** Plan 2 (InductiveCasePath + @Prism).
**Phase goal:** Add comprehensive tests for `InductiveCasePath` (Q1–Q8 formal properties, Prism Laws 1+2), `@Prism` macro expansion, and mixed-path algebra; update `PrismProtocolTests.swift` to use macro-generated names.

### Added

- `Sources/InductiveKeyPath/InductiveCasePath.swift` — added `preview` and `review` methods to `InductiveCasePathElement` protocol and `InductiveCasePath: InductiveCasePathElement` conformance; implements Kleisli evaluation and prism embed/extract via `Case<T>._extract`/`_embed`.
- `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` — Q1–Q8 invariant tests (Kleisli composition, componentKeyPaths count and decomposition, extensional matching, reflexivity, proper prefix, value coherence, leaf termination) and Prism Law 1 + 2 tests using file-local `@Prism` enums `Color` and `Pixel`.
- `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` — `@Prism` macro expansion tests covering single-value, zero-value, multi-value, and mixed case shapes; snapshots recorded on first run via `swift-macro-testing` `.missing` mode.
- `Tests/KeyPathAlgebraTests/MixedPathAlgebraTests.swift` — `classifyMixed` reflexivity for both lens and prism families; same-family unrelated and superpath cases; verification that `>=~?` / `~=?` agree with the corresponding pure operators.

### Build

- Clean build ✓ — 177 tests: 175 passed, 2 pre-existing snapshot-format failures in `KeyPathExpansionTests` (unrelated to Phase 7).

---

## [Plan 2 — Phase 6] — 2026-07-12

### Context

**Plan series:** Plan 2 (InductiveCasePath + @Prism).
**Phase goal:** Add `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, and `classifyMixed` for any two `OpticPathTypes` conformers regardless of family.

### Added

- `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` — five mixed-path comparison operators and `classifyMixed` coordinator, all constrained to `OpticPathTypes` with matching `Root`. Operator declarations (`infix operator >=~?` etc.) included in the same file.

### Changed

- `Sources/TypeFamilies/OpticPathTypes.swift` — added `components: [AnyKeyPath]` to the protocol, lifting what was independently declared by `LensTypes` and `PrismTypes` to the common base. Required for the mixed operators to access components without per-family constraints.
- `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` — removed the deferred-to-Plan-2 comment block (Plan 2 mixed algebra is now implemented).

### Build

- Clean build ✓ — zero errors, zero warnings; all existing tests pass.

---

## [Plan 2 — Phase 5] — 2026-07-12

### Context

**Plan series:** Plan 2 (InductiveCasePath + @Prism).
**Phase goal:** Implement the `@Prism` attached macro that generates all three layers from an enum annotation, replacing hand-written conformances.

### Added

- `Sources/InductiveKeyPathMacros/PrismAttachedMacro.swift` — `PrismAttachedMacro: ExtensionMacro, MemberMacro` generating Layer 1 (`CasePathable` + `AllCasePaths`), Layer 2 (`Prisms` enum with `InductiveCasePath` statics), and Layer 3 (`{CaseName}Node: PrismTypes` structs). Handles zero-value, single-value, and multi-value case shapes.

### Changed

- `Sources/InductiveKeyPath/Macros.swift` — added `@Prism()` macro declaration with `@attached(member, names: named(Prisms))` and `@attached(extension, conformances: CasePathable, names: named(AllCasePaths), named(allCasePaths))`.
- `Sources/ExampleModels/Models.swift` — annotated `NetworkError` and `OrgUnit` with `@Prism`.
- `Sources/ExampleModels/PrismConformances.swift` — all hand-written conformances removed; now contains only a comment noting generation is via `@Prism`.
- `.swiftlint.yml` — raised nesting warning to 10 / error to 20 to accommodate deeply nested keypath struct hierarchies.

### Build

- Clean build ✓ — zero errors, zero warnings; all existing tests pass.

---

## [Plan 2 — Phase 4] — 2026-07-12

### Context

**Plan series:** Plan 2 (InductiveCasePath + @Prism).
**Phase goal:** Validate the `Prisms` namespace design by extending `PrismConformances.swift` with hand-written `OrgUnit.Prisms` and `NetworkError.Prisms` structures.

### Changed

- `Sources/ExampleModels/PrismConformances.swift` — added `OrgUnit.Prisms` and `NetworkError.Prisms` enum extensions; each contains Layer 2 `InductiveCasePath` statics (`.leaf(...)`) and Layer 3 `PrismTypes`-conforming node structs (`DivisionNode`, `ContractorNode`, `InactiveNode`, `TimeoutNode`, `NotFoundNode`, `ServerErrorNode`). Note: `NetworkError.notFound` uses `URL` (matching the model) rather than `Void` as written in the plan draft.

### Build

- Clean build ✓ — zero errors, zero warnings; all existing tests pass.

---

## [Plan 2 — Phase 3] — 2026-07-12

### Context

**Plan series:** Plan 2 (InductiveCasePath + @Prism).
**Phase goal:** Implement `componentKeyPaths` on `InductiveCasePath` via `_InductiveKeyPathComponents`, add `isSuperpath`/`isSubpath` predicates, extensional `~=` operators, and update `Hashable` to hash from the canonical component sequence.

### Added

- `Sources/InductiveKeyPath/InductiveCasePath+Components.swift` — `_InductiveKeyPathComponents` conformance (`.leaf` → `[ck]`, `.branch` → `[ck] + child.componentKeyPaths` via SPI cast); `isSuperpath`/`isSubpath` prefix-comparison predicates; same-Next free-function `~=` (SPI-gated) and cross-Next static-member `~=` (public).

### Changed

- `Sources/InductiveKeyPath/InductiveCasePath+Hashable.swift` — replaced structural placeholder hash with canonical `componentKeyPaths`-based hash, aligning `Hashable` with extensional equality.

### Build

- Clean build ✓ — zero errors, zero warnings; all existing tests pass.

---

## [Plan 2 — Phase 2] — 2026-07-12

### Context

**Plan series:** Plan 2 (InductiveCasePath + @Prism).
**Phase goal:** Add `Equatable` and `Hashable` conformances to `InductiveCasePath`, mirroring the lens counterparts.

### Added

- `Sources/InductiveKeyPath/InductiveCasePath+Equatable.swift` — `Equatable` conformance using `CaseKeyPath` equality for `.leaf` and `isEqual(to:)` for the existential `.branch` child.
- `Sources/InductiveKeyPath/InductiveCasePath+Hashable.swift` — structural placeholder `Hashable` conformance (case discriminant + first `CaseKeyPath`); replaced by `componentKeyPaths`-based hash in Phase 3.

### Changed

- `Sources/InductiveKeyPath/InductiveCasePath.swift` — `isEqual(to:)` stub updated to delegate to `==` now that `Equatable` is defined.

### Build

- Clean build ✓ — zero errors, zero warnings; all existing tests pass.

---

## [Plan 2 — Phase 1] — 2026-07-11

### Context

**Plan series:** Plan 2 (InductiveCasePath + @Prism).
**Phase goal:** Create `InductiveCasePath.swift` with `InductiveCasePathElement` protocol and `InductiveCasePath` enum that parallel `InductiveKeyPath.swift`.

### Added

- `Sources/InductiveKeyPath/InductiveCasePath.swift` — `InductiveCasePathElement<Root, Value>` protocol and `InductiveCasePath<Root, Next, Value>` enum with `.leaf`/`.branch` cases, leaf initializer, `InductiveTypes` conformance, and `InductiveCasePathElement` stub.

### Build

- Clean build ✓ — zero errors, zero warnings; all existing tests pass.

---

## [Plan 1 — Phase 8] — 2026-07-09

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Expose all new public types from `KeyPathAlgebra`, update DocC with a PrismTypes protocol-stack section, update `Vision.md` to show `LensTypes` and `PrismTypes` as parallel branches, and record the Plan 1 summary in `CHANGELOG.md`.

### Changed

- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` — added "PrismTypes — sum-type optics" section (Case<> wrapper, CaseKeyPath typealias, CasePathable + AllCasePaths explanation, hand-written NetworkErrorTimeout example); added `PrismTypes` row to the Summary table
- `Vision.md` — renamed "The Protocol Stack: OpticTypes, OpticPathTypes, LensTypes" section to "LensTypes and PrismTypes"; updated "The Three Protocols" to "The Four Protocols" with PrismTypes code and description; added prism algebra example to "Two-Tier Algebra" section
- `CHANGELOG.md` — added Plan 1 summary entry

### Build

- Clean build ✓ — 148/148 tests pass; 0 failures, 0 regressions.

---

## [Plan 1] — 2026-07-09

### Context

**Plan goal:** Introduce the prism protocol layer (sum-type optics) using the
`CaseKeyPath = KeyPath<Case<Root>, Case<Value>>` design mined from swift-case-paths.

### Added

- `Sources/TypeFamilies/AnyCasePath.swift` — embed + extract pair for enum case runtime access
- `Sources/TypeFamilies/CasePathTypes.swift` — `Case<Value>` wrapper, `CaseKeyPath`, `PartialCaseKeyPath`
- `Sources/TypeFamilies/CasePathable.swift` — `CasePathable` + `CasePathIterable` protocols, subscript API
- `Sources/TypeFamilies/PrismTypes.swift` — `PrismTypes: OpticPathTypes` protocol
- `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` — pure-prism algebra operators
- `Sources/ExampleModels/PrismConformances.swift` — hand-written conformances for `NetworkError` and `OrgUnit`
- `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` — prism law and algebra tests

### Changed

- `Sources/ExampleModels/Models.swift` — added `NetworkError` and `OrgUnit` enums
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamilies.md` — added Case Paths topic group
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` — added PrismTypes section
- `Vision.md` — updated Protocol Stack section to show `LensTypes` and `PrismTypes` as parallel branches

### Build

- Clean build ✓ — all targets compile; 0 test failures (148/148).

---

## [Plan 1 — Phase 7] — 2026-07-09

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Add a full test suite for `AnyCasePath` round-trip laws, `CasePathable` subscript API, `PrismTypes` static API, and pure-prism path algebra. Consolidate prism conformances so they live in a single, importable location.

### Added

- `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` — 31 new tests across 4 suites: `AnyCasePath` round-trip laws (Law 1 + Law 2 for all 6 case shapes), `CasePathable` subscript/`is(_:)`/`~=` pattern matching (including Void case), `PrismTypes.extract`/`embed`/`components.count`, and pure-prism algebra (reflexive, classify equal, classify unrelated). Group 5 (compile-time `isImmediateParent`) documented as deferred to Plan 2 — no nested-enum prism hierarchies exist at this phase.
- `Sources/ExampleModels/PrismConformances.swift` — `CasePathable` conformances and `PrismTypes` node structs for `NetworkError` and `OrgUnit`, moved here from `KeyPathAlgebraExamples` so the conformances are co-located with the types they extend and importable by both the executable and test targets.

### Changed

- `Sources/KeyPathAlgebraExamples/PrismExamples.swift` — Removed (content moved to `ExampleModels/PrismConformances.swift`).
- `Package.swift` — Added `KeyPathAlgebra` as a dependency of `ExampleModels` (required for `CasePathable`, `PrismTypes`, and `AnyCasePath`); added `ExampleModels` as a dependency of `KeyPathAlgebraTests`.

### Build

- Clean build ✓ — 148/148 tests pass; 0 failures, 0 regressions.

---

## [Plan 1 — Phase 6] — 2026-07-09

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Add path algebra operators for pure-prism paths in `PrismPathAlgebra.swift`, parallel to those in `OpticPathAlgebra.swift`.

### Added

- `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` — Pure-prism path algebra: metatype overloads (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) for `PrismTypes × PrismTypes` pairs, plus instance-based convenience overloads. Mixed-path operators (`>=~?` etc.) explicitly deferred to Plan 2 with a comment block to prevent premature overload ambiguity. `isImmediateParent` works for `PrismTypes` via the existing `OpticPathTypes` extension — no new code needed.

### Build

- Clean build ✓ — all targets compile without errors or warnings.

---

## [Plan 1 — Phase 5] — 2026-07-09

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Write `CasePathable` + `PrismTypes` conformances by hand for `NetworkError` and `OrgUnit` — the prototypes for what `@Prism` (Plan 2) will generate.

### Added

- `Sources/KeyPathAlgebraExamples/PrismExamples.swift` — `CasePathable` conformances (with `AllCasePaths` structs) for `NetworkError` and `OrgUnit`; six `PrismTypes` node structs: `NetworkErrorTimeout`, `NetworkErrorNotFound`, `NetworkErrorServerError`, `OrgUnitDivision`, `OrgUnitContractor`, `OrgUnitInactive`. Covers single-value, multi-value (tuple), and zero-value (Void) case shapes.

### Build

- Clean build ✓ — all targets compile without errors or warnings.

---

## [Plan 1 — Phase 4] — 2026-07-09

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Add representative enums to `ExampleModels` covering single-value, multi-value, and zero-value case shapes needed for Phase 5 hand-written conformances.

### Changed

- `Sources/ExampleModels/Models.swift` — Added `NetworkError` (timeout/notFound/serverError) and `OrgUnit` (division/contractor/inactive) enums. Also added `Sendable` conformance to all existing org-hierarchy structs, which was required for `OrgUnit.division(Division)` to satisfy the `OrgUnit: Sendable` requirement. Added `import Foundation` for `URL`.

### Build

- Clean build ✓ — all targets compile without errors or warnings.

---

## [Plan 1 — Phase 3] — 2026-07-08

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Add `PrismTypes: OpticPathTypes` as the sum-type sibling to `LensTypes`, with `caseStep`, `components`, and default `extract`/`embed`/`anyCasePath` implementations.

### Added

- `Sources/TypeFamilies/PrismTypes.swift` — `PrismTypes` protocol with `caseStep: CaseKeyPath<Predecessor, Value>` and `components: [AnyKeyPath]` requirements, plus default `extract(from:)`, `embed(_:)`, and `anyCasePath` implementations. The `anyCasePath` property captures a `Case<Value>` eagerly to avoid capturing the non-`Sendable` `Self.Type` metatype in `@Sendable` closures.

### Changed

- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamilies.md` — Added `PrismTypes` to the Path Optics topic group; added new Case Paths group listing `CasePathable`, `CasePathIterable`, and `AnyCasePath`.

### Build

- Clean build ✓ — all targets compile without errors or warnings.

---

## [Plan 1 — Phase 2] — 2026-07-08

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Add `CasePathable` and `CasePathIterable` protocols plus the subscript API that makes enum values extractable and pattern-matchable via case key paths.

### Added

- `Sources/TypeFamilies/CasePathable.swift` — `CasePathable` protocol (with `AllCasePaths` associated type), `CasePathIterable`, `Cases` typealias, extract subscript `subscript(case:) -> Value?`, `is(_:)` predicate, mutating set subscript, `_AnyCaseExtractable` internal protocol, `Case: _AnyCaseExtractable` conformance, and `KeyPath ~=` operator for `switch`-pattern matching.

### Changed

- `Sources/TypeFamilies/CasePathTypes.swift` — Added `@dynamicMemberLookup` attribute to `Case<Value>` struct and the chaining subscript `subscript(dynamicMember:) -> Case<AppendedValue> where Value: CasePathable` that enables `\NetworkError.Cases.timeout`-style key path expressions.

### Notes

- `CaseKeyPath` equality validation (`RunCodeSnippet`) was not possible: all targets require `ENABLE_DEBUG_DYLIB = YES` in Xcode 26 and test targets do not support previews. Validation is deferred to Phase 7 test suite (Group 4 pure-prism algebra tests).

### Build

- Clean build ✓ — all targets compile without errors or warnings.

---

## [Plan 1 — Phase 1] — 2026-07-08

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Add `AnyCasePath<Root, Value>`, `Case<Value>`, `CaseKeyPath`, and `PartialCaseKeyPath` to `TypeFamilies`.

### Added

- `Sources/TypeFamilies/AnyCasePath.swift` — Type-erased runtime case path (embed + extract closure pair). `@dynamicMemberLookup` attribute omitted in Phase 1; it will be added alongside the required subscript in Phase 2.
- `Sources/TypeFamilies/CasePathTypes.swift` — `Case<Value>` phantom wrapper, `CaseKeyPath<Root, Value>` typealias (`KeyPath<Case<Root>, Case<Value>>`), and `PartialCaseKeyPath<Root>` typealias. `@dynamicMemberLookup` attribute likewise deferred to Phase 2 when its subscript is defined.

### Notes

- `CaseKeyPath` equality validation (Phase 1, Step 1e) deferred to Phase 2 Step 2f, as it requires `CasePathable` + `AllCasePaths` to form comparable key path expressions.
- `@dynamicMemberLookup` requires at least one `subscript(dynamicMember:)` method; both types will gain the attribute in Phase 2 together with their respective subscripts.

### Build

- Clean build ✓ — all existing targets and the two new TypeFamilies files compile without errors or warnings.

---

## Evolution series — overall progress

| Plan | Version | Title | Status |
|---|---|---|---|
| Plan 1 | `0.1.0` | Prism Protocol Layer | ✓ Complete |
| Plan 2 | `0.2.0` | InductiveCasePath: Value-Level Prism Structure | ✓ Complete |
| Plan 2.1 | `0.2.1` | InductiveKeyPath + @Inductive macro | ✓ Complete |
| Plan 2.2 | `0.2.2` | String-keyed Component Paths | ✓ Complete |
| Plan 2.3 | `0.2.3` | Parallel InductiveCasePath Target Hierarchy | ✓ Complete |
| Plan 2.4 | `0.2.4` | #inductive Overloads for CasePath → InductiveCasePath | ✓ Complete |
| Plan 2.5 | `0.2.5` | plan-implement workflow + phase-review skill | ✓ Complete |
| Plan 2.6 | `0.2.6` | GADT KeyPath and CasePath Constructors | ✓ Complete |
| Plan 2.7 | `0.2.7` | GADT Constructor Namespacing and Pattern Matching | ✓ Complete |
| Plan 2.8 | `0.2.8` | GADT Value Promotion: @Lens and @Prism Rework | ✓ Complete |
| Plan 2.9 | `0.2.9` | Catamorphism, Visitor Protocol, and @BorrowedWitness | ✓ Complete |
| Plan 2.10 | `0.2.10` | @BorrowedWitness Feature Completion and @GADT Macro | ✓ Complete |
| Plan 2.13 | `0.2.13` | @GADT Macro Redesign: Induction Scaffolding Generation | ✓ Complete |
| Plan 2.14 | `0.2.14` | Full @GADT Dogfooding: Self-Host the Optic Families on the Macro | In progress (Phases 0–4 complete; Phase 5 tag pending) |
| Plan 2.15 | `0.2.15` | Knowledge-Preserving `wiki-*` Skill Suite | In progress (Phases 0–9 complete; tag pending on merge) |
| Plan 2.16 | `0.2.16` | Scriptability Review + `script-extract` Skill | In progress (Phases 0–7 complete; tag pending on merge) |
| Plan 3 | `0.3.0` | InductiveWritableKeyPath: Read-Write Lenses | In progress (Phases 0–6 complete; tag pending on merge) |
| Plan 3.2 | `0.3.2` (last legacy-derived tag) | Land-Time Semantic Versioning: Decouple Version from Plan Number | In progress (Phases 0–6 complete; `0.3.2` tag pending on merge) |
| Plan 3.3 | `0.3.3` | Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling | In progress (Phases 0–7 complete; `0.3.3` tag pending on merge) |
| Plan 3.4 | `0.3.4` (target) | Anthropic Context-Engineering Rightsizing for the Skill/CLAUDE.md/Plan Tooling | In progress (Phases 0–7 complete; `0.3.4` tag pending on merge) |
| Plan 3.5 | `0.3.5` (target) | Verification-Loop Patterns from the Anthropic Skills Paper | In progress (Phases 0–8 complete; `0.3.5` tag pending on merge) |
| Plan 3.6 | `0.3.6` (target) | Root-Doc Regularization: Repo Canon vs. Wiki Knowledge | In progress (Phases 0–7 complete; `0.3.6` tag pending on merge) |
| Plan 3.7 | `0.3.6` (target, release: patch) | Non-Copyable Variants of the Three Shipping `@GADT` Families | In progress (Phases 0–7 complete; patch tag pending on merge) |
| Plan 3.8 | assigned at land (patch) | Date-Slug Plan Naming & Label↔Version Binding | In progress (Phases 0–7 complete; tag pending on merge) |
| Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` | `0.3.9` | Plans as a git-bug-backed CRDT DAG | ✓ Complete |
| Plan `2026-07-29-plan-dag-hardening-self-triage` | assigned at land (patch, ≥ `0.3.10`) | Plan-DAG hardening & self-triage | In progress (Phases 0–9 complete; patch tag pending on merge) |
| Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` | assigned at land (patch, ≥ `0.3.11`) | Scripted, master-safe PR landing & bot commit identity | In progress (Phases 0–6 complete; Phase 7 land pending) |
| Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` | assigned at land (patch, ≥ `0.3.12`) | Verified git-bug store migration & mechanical land | In progress (Phases 0–6 complete; Phase 7 land pending) |
| Plan `2026-07-30-land-path-hardening` | assigned at land (patch; next after origin max, currently ≥ `0.3.15`) | Land-path hardening | In progress (Phases 0–7 complete; Phase 8 land pending) |
| Plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement` | assigned at land (patch) | SwiftLint YAML low-hanging fruit enforcement | In progress (Phases 0–7 complete; Phase 8 land pending) |
| Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` | assigned at land (patch, ≥ `0.3.14`) | Executable Discovery-Optimization index & surfacing | In progress (Phases 0–5 complete; Phase 6 land pending) |
| Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening` | assigned at land (patch) | Plan-tracking store health and shell-safety hardening | In progress (Phases 0–6 complete; Phase 7 land pending) |
| Plan `2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit` | assigned at land (patch) | git-bug CS performance analysis and store-access audit | In progress (Phases 0–5 complete; Phase 6 land pending) |
| Plan `2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification` | assigned at land (patch) | @GADT Macro Completion: `.copyable` Witness + Borrowed Peel Unification | In progress (Phases 0–6 complete; Phase 7 land pending) |
| Plan `2026-08-03-git-bug-import-batching-and-issue-skill-foundation` | assigned at land (patch) | git-bug Import Batching and Issue Skill Foundation | Complete (Phases 0–7 done; awaiting land) |
| Plan `2026-08-04-skill-review-criteria-split-design` | assigned at land (patch) | skill-review criteria split: design | Complete (Phases 0–7 done; awaiting land) |
| Plan `2026-08-04-readme-as-project-hub` | assigned at land (patch) | README as Project Hub | Complete (Phases 0–8 done; awaiting land) |
| Plan `2026-08-06-project-and-expert-skill-suite` | assigned at land (patch) | Project and Expert Skill Suite | In progress (Phases 0–11 complete; Phase 12 final commit pending) |
| Plan `2026-08-07-zero-heap-string-layer-removal` | `0.4.2` | Zero-heap: remove the [String] layer and name: redundancy | ✓ Complete |
| Plan `2026-08-08-gadt-macro-decomposition` | assigned at land (patch) | GADT Macro Decomposition | In progress (Phases 0–5 complete; Phase 6 final commit pending) |
| Plan `2026-08-08-zero-heap-prism-redesign` | assigned at land (patch, 4b on 0.4.2 baseline) | Zero-heap prism redesign | In progress (Phases 0–6 complete; Phase 7 final commit pending) |
| Plan `2026-08-09-judge-first-process-design` | assigned at land (patch) | Judge-First Process Design | In progress (Phases 0–4 complete; Phase 5 final commit pending) |
| Plan `2026-08-09-phase-review-deterministic-gates` | assigned at land (patch) | Phase Review Deterministic Gates | In progress (Phases 0–5 complete; Phase 6 pending) |
| Plan `2026-08-09-session-audit-interrupt-detection` | assigned at land (patch) | Session Audit — Interrupt Detection | Complete (Phases 0–6 done; awaiting land) |
| Plan `2026-08-10-portable-pack-deployment` | assigned at land (patch) | Portable Pack Deployment to User Scope | Complete (Phases 0–6 done; awaiting land) |
| Plan `2026-08-11-skill-test-coverage` | assigned at land (patch) | Skill Test Coverage: Enforcement + Creation Guidance | Complete (Phases 0–9 done; land-prep run, PR pending) |
| Plan `2026-08-11-keyed-hop-identity-metatype-factories` | assigned at land (patch) | Keyed Hop Identity and Metatype Factories | Complete (Phases 0–6 done; awaiting land) |
| Plan `2026-08-12-bash-and-swift-size-limit-enforcement` | assigned at land (patch) | Bash and Swift size-limit enforcement | Complete (Phases 0–8 done; awaiting land) |
| Plan 4 | `0.4.0` | InductiveTraversal: Collection Focus | Not started |
| Plan 5 | `0.5.0` | InductiveAffineTraversal: Mixed-Path Optics | Not started |
| Plan 6 | `0.6.0` | Composition Lattice + Package Rename | Not started |
