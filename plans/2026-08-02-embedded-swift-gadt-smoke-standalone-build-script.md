# Embedded-Swift GADT Smoke: Standalone Build Script

> **Release:** patch
> **Depends on:** _none_
> **Landed:** _assigned at land_

---

## Overview

Plan 0.3.12 Phase 6 added `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` but the SPM target builds as a plain macOS host executable — not under `-enable-experimental-feature Embedded` — because the macOS host SDK cannot resolve the Swift module for a bare-metal triple. This plan closes that gap with a standalone shell script (`.claude/scripts/build-embedded-gadt-smoke.sh`) that probes for an Embedded-capable toolchain and compiles the smoke source against a bare-metal triple, proving the substrate is genuinely heap-free and existential-free under the Embedded Swift compilation model.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Embedded smoke compile | Host-executable fallback only (Plan 0.3.12 Phase 6 gap) | Standalone script compiles under `-enable-experimental-feature Embedded`; skip path on machines without the toolchain |
| SPM `EmbeddedGADTSmoke` target | Plain `executableTarget` (unchanged) | Unchanged — script is additive, no `Package.swift` changes |
| CI Embedded toolchain install | Not present | Not present — script exits 125 (SKIP) on machines without sdk; CI follow-up deferred |

### Unchanged behaviors

- `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` executable logic is not modified (Phase 3 updates the file's header comment only)
- `Package.swift` target configuration is not modified — the existing `EmbeddedGADTSmoke` host-executable target remains (Phase 3 updates its inline comment only)
- No other SPM targets are affected

---

## Non-Goals

- Installing the Embedded swift-sdk on CI (deferred; script exit-125 is the non-blocking skip path)
- Modifying `EmbeddedGADTSmoke.swift` to adapt to Embedded constraints (script adapts at compile time if needed)
- Any `Package.swift` dependency changes
- Any Swift source changes outside the smoke target's header comment

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| No Embedded-capable toolchain available on dev machine | Med | Script exits 125 (SKIP); Phase 1 records result in plan; script is still written and committed for future use |
| `@main` incompatible with `-parse-as-library` on the target triple | Low | Phase 1 probe validates this; script can pass `-parse-as-library` or adapt via a pre-process step without modifying the source |
| `swift sdk list` command unavailable on older toolchains | Low | Script falls back to `xcrun --find swiftc` probe path |

---

## Global Constraints

- Bash-5 shebang (`#!/opt/homebrew/bin/bash`); `set -euo pipefail`; shellcheck clean
- No `Package.swift` changes
- `EmbeddedGADTSmoke.swift` executable logic not modified (Phase 3 updates the header comment only — the compile fixture is unchanged)
- Script must be idempotent and safe to run repeatedly (clean up any `/tmp` artifacts with `trap`)
- Script must include the mandatory three-field header (`# when:` / `# usage:` / `# approved:`); `build-executable-index.sh` fails on scripts missing `# when:`

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree before Phase 1 |
| 1 | Toolchain probe | Run probe on dev machine; record available sdk/triple in this plan file |
| 2 | Write `build-embedded-gadt-smoke.sh` | Script with probe + compile + skip/ok/fail exit codes; added to `INDEX.md` |
| 3 | Exports, Docs, CHANGELOG | Update `EmbeddedGADTSmoke.swift` header, `Package.swift` comment, `GeneralizedAlgebraicDataTypes.md`, CHANGELOG |
| 4 | Commit & Tag | Plan commit; release kind recorded; version tag at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Standalone script over SPM integration | Host macOS SDK cannot resolve Swift module for bare-metal triple; `Package.swift` plugin would need cross-compilation support | (A) SPM plugin; (B) Standalone script with toolchain probe | B — standalone script: no Package.swift changes, skip path on missing toolchain |
| D2 | Exit-125 as SKIP convention | CI needs a non-blocking result when Embedded toolchain is absent | (A) exit 0 always (hides missing toolchain); (B) exit 1 always (breaks CI); (C) exit 125 (POSIX/git SKIP) | C — exit 125 is the POSIX/git `bisect run` skip code; CI can treat as non-blocking |

### D1 — Standalone script over SPM integration

A SPM plugin or custom build target would require Package.swift changes and cross-compilation infrastructure, which are both out of scope and fragile on standard macOS toolchains. A standalone shell script with a toolchain probe keeps `Package.swift` untouched, is trivially idempotent, and can be skipped gracefully on machines without the Embedded swift-sdk. The existing host-executable target in `Package.swift` continues to serve IDE integration and compile-time logic verification.

```bash
# Probe order (build-embedded-gadt-smoke.sh):
# 1. swift sdk list — look for embedded/wasm/none-none/bare sdk
# 2. xcrun --find swiftc — check active Xcode toolchain for Embedded support
# 3. --swiftc override from command line
```

### D2 — Exit-125 as SKIP convention

Exit 125 is the POSIX skip code used by `git bisect run` to mark "skip this revision". CI runners that source this convention record the step as skipped rather than failed, allowing the pipeline to proceed on machines where the Embedded swift-sdk is not installed. Exit 0 would silently hide the missing toolchain; exit 1 would break CI unnecessarily. Exit 125 makes the skip explicit and auditable.

---

## Architectural Notes

The `## Decision Log` above is the authoritative architectural notes section for this plan. D1 justifies the standalone-script approach over a SPM plugin (no `Package.swift` changes, skip-125 path for missing toolchain). D2 records the exit-125 SKIP convention and why exit-0 / exit-1 are wrong for CI. Both decisions are non-obvious toolchain-integration choices; the design spec at `docs/specs/2026-08-02-embedded-swift-gadt-smoke-build-script-design.md` has the full rationale.

---

## Phase 0 — Housekeeping

### Goal

Commit any leftover files from the prior plan and leave a clean tree before Phase 1.

### Prerequisites

Prior plan's final phase checklist complete `[x]` (wt/slot1 clean tree).

### Steps

1. Run `git status` — list all modified/untracked files.
2. Stage and commit any orphaned files with a phase-0 message naming this plan's label.
3. Confirm the working tree is clean.

### Checklist

- [ ] Working tree clean after commit
- [ ] No annotated release tag created in this phase

---

## Phase 1 — Toolchain Probe

### Goal

Run the toolchain probe on the development machine and record the result — available sdk, triple, and `@main` / `-parse-as-library` compatibility — in this plan file so Phase 2 writes the script to match available tooling.

### Interfaces

- **Consumes:** `swift sdk list` output; `xcrun --find swiftc` output
- **Produces:** Phase 1 finding recorded in this plan file (sdk name, triple, `@main` support) — **runtime artifact, filled at Phase 1 execution time, not a static file**. Phase 2 must not begin until checklist item `Phase 1 Finding recorded` is `[x]`.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Run `xcrun swift sdk list` (using `xcrun` to ensure the active Xcode toolchain's sdk command is invoked) and check for a sdk whose name contains `embedded`, `wasm`, `none-none`, or `bare`. Record the result.

   ```bash
   xcrun swift sdk list 2>&1 || echo "swift sdk list unavailable"
   ```

2. If no Embedded sdk found, check whether the active Xcode `swiftc` supports `-enable-experimental-feature Embedded` with a trivial smoke invocation:

   ```bash
   echo 'func test() {}' | xcrun swiftc \
     -enable-experimental-feature Embedded \
     -target wasm32-unknown-none \
     -parse-as-library -wmo - -o /dev/null 2>&1 | head -5
   ```

3. If neither path succeeds, record: "No Embedded-capable toolchain found on this machine; script will unconditionally exit 125 until one is available."
4. Record the finding in this plan file under a **Phase 1 Finding** subsection.

### Phase 1 Finding

_To be filled after running the probe above._

### Checklist

- [ ] `xcrun swift sdk list` output examined
- [ ] Active Xcode toolchain Embedded support probed (if no sdk found)
- [ ] Phase 1 Finding recorded in this plan file
- [ ] `swiftformat`: N/A — Phase 1 modifies no Swift files
- [ ] `swiftlint`: N/A — Phase 1 modifies no Swift files
- [ ] `code-review`: N/A — Phase 1 modifies no Swift files

---

## Phase 2 — Write `build-embedded-gadt-smoke.sh`

### Goal

Write the standalone build script with probe, compile, and skip/ok/fail exit codes; register it in `.claude/scripts/INDEX.md`.

### Interfaces

- **Consumes:** Phase 1 Finding (sdk name / triple / `@main` support)
- **Produces:** `.claude/scripts/build-embedded-gadt-smoke.sh`; updated `.claude/scripts/INDEX.md`

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Create `.claude/scripts/build-embedded-gadt-smoke.sh`. The file must begin with the mandatory three-field executable header (required by `build-executable-index.sh`; absence of `# when:` is a hard error):

   ```bash
   #!/opt/homebrew/bin/bash
   set -euo pipefail
   # when: you need to verify EmbeddedGADTSmoke.swift compiles under -enable-experimental-feature Embedded
   # usage: build-embedded-gadt-smoke.sh [--triple <triple>] [--swiftc <path>]
   # approved: yes
   # Exit 0: compile succeeded under Embedded Swift
   # Exit 1: toolchain found but compile failed
   # Exit 125: no Embedded-capable toolchain found (SKIP)
   ```

   Probe order: `swift sdk list` → active Xcode swiftc → `--swiftc` override.

   Compile invocation (using `-o /dev/null`; no runnable binary needed on host):
   ```bash
   "${SWIFTC}" \
     -enable-experimental-feature Embedded \
     -target "${TRIPLE}" \
     -parse-as-library \
     -module-name EmbeddedGADTSmoke \
     -wmo \
     "${SOURCE}" \
     -o /dev/null
   ```

   Add `trap 'rm -f /tmp/embedded-smoke-*.o' EXIT` to clean up any compiler temp files.

2. `chmod +x .claude/scripts/build-embedded-gadt-smoke.sh`.

2b. Write `.claude/scripts/tests/build-embedded-gadt-smoke.bats` — coding-standards §5.7.1 requires a companion test script for every shared `.claude/scripts/*.sh`. Minimum cases:
   - Probe path returns 125 when both `swift sdk list` and the Xcode swiftc probe produce no Embedded-capable result (use `--swiftc /bin/false` to force the compile path to fail, or mock by overriding the probe functions).
   - Script exits 125 when invoked with no toolchain available.
   - Script exits 0 or 1 (not 125) when `--swiftc <path>` is provided (path exists or doesn't).

3. Register the script in `.claude/scripts/INDEX.md` by running `build-executable-index.sh` to regenerate the file. Do **not** hand-edit `INDEX.md` — it is auto-generated (header: `<!-- Generated by build-executable-index.sh — do not edit by hand -->`). The three-field header added in Step 1 is what `build-executable-index.sh` uses to pick up the script.

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/scripts/build-executable-index.sh"
   ```

4. Run `shellcheck .claude/scripts/build-embedded-gadt-smoke.sh` and fix all warnings.

5. Run `shfmt -d -i 4 -ci .claude/scripts/build-embedded-gadt-smoke.sh` and apply any formatting changes.

6. Run the script; confirm it exits 0 (OK) or 125 (SKIP) — not 1 (FAIL) — on this machine.

### Checklist

- [ ] `.claude/scripts/build-embedded-gadt-smoke.sh` written with correct shebang, `set -euo pipefail`, and mandatory three-field header (`# when:` / `# usage:` / `# approved:`)
- [ ] `.claude/scripts/tests/build-embedded-gadt-smoke.bats` written and passes
- [ ] Script exits 0 (OK) or 125 (SKIP) on this machine (not 1)
- [ ] `shellcheck` reports zero warnings
- [ ] `shfmt -d -i 4 -ci` reports zero diffs; script reformatted if needed
- [ ] `INDEX.md` regenerated via `build-executable-index.sh` (not hand-edited)
- [ ] `script-review` skill run; violations fixed

---

## Phase 3 — Exports, Docs, CHANGELOG

### Goal

Update `EmbeddedGADTSmoke.swift` header, `Package.swift` inline comment, and `GeneralizedAlgebraicDataTypes.md` to reflect that the Embedded smoke gap is now addressed by the script; record CHANGELOG entries for all phases.

### Interfaces

- **Consumes:** `.claude/scripts/build-embedded-gadt-smoke.sh` (Phase 2)
- **Produces:** Updated header in `EmbeddedGADTSmoke.swift`; updated comment in `Package.swift`; updated `GeneralizedAlgebraicDataTypes.md`; `CHANGELOG.md` entries for all phases

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. In `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift`, replace the comment noting the host-executable gap with:

   > "Run `.claude/scripts/build-embedded-gadt-smoke.sh` to compile this source under `-enable-experimental-feature Embedded`. The SPM target in `Package.swift` remains a host executable for IDE integration; the script is the authoritative Embedded proof."

2. In `Package.swift`, update the inline comment on the `EmbeddedGADTSmoke` target to point at the script.

3. In `GeneralizedAlgebraicDataTypes.md`, add a callout in the section nearest to the Embedded-Swift heap-freedom discussion (the Embedded Swift / bare-metal section) noting that `.claude/scripts/build-embedded-gadt-smoke.sh` provides out-of-SPM verification. The gap is currently documented only in the source files (`EmbeddedGADTSmoke.swift` header and `Package.swift` comment, updated in Steps 1–2); this step adds the reference to the design document. If no existing section is a good fit, add a brief callout block under the most relevant heading rather than creating a new table.

4. Add CHANGELOG entries for all phases of this plan (Phases 0–3).

5. Update the Evolution series — overall progress table in `CHANGELOG.md` if applicable.

6. Run `/context-review`; resolve all Must-fix items before proceeding.
   - `CLAUDE.md` must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.

7. Remove any stale skill references from `CLAUDE.md`.

8. Run `swiftformat Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift Package.swift`; stage any reformatted files.

9. Run `swiftlint`; fix any violations in modified files.

10. Run `code-review` skill (low effort) on modified files; fix violations.

### Checklist

- [ ] `EmbeddedGADTSmoke.swift` header updated
- [ ] `Package.swift` comment updated
- [ ] `GeneralizedAlgebraicDataTypes.md` callout added per Step 3 (bare-metal section, no new table required)
- [ ] CHANGELOG entries added for all phases (Phases 0–3)
- [ ] Evolution series progress table in `CHANGELOG.md` updated if applicable
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] Stale skill references removed from `CLAUDE.md`
- [ ] New skills: N/A (this plan creates no new skills)
- [ ] Public Swift symbols: N/A (no new public API)
- [ ] `Vision.md`: N/A (no API changes)
- [ ] `CLAUDE.md` project-overview table reviewed; N/A — no new reference doc added to the table
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed Swift files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat` scoped to modified files; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not created here — it is computed at land from the header `Release:` kind and origin's max tag.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message naming the plan label (date-slug), not an invented version:

   ```text
   Plan 2026-08-02-embedded-swift-gadt-smoke-standalone-build-script · Phase 4 — Commit & Tag

   Adds .claude/scripts/build-embedded-gadt-smoke.sh — probes for an Embedded-capable Swift
   toolchain and compiles EmbeddedGADTSmoke.swift under -enable-experimental-feature Embedded;
   exits 125 (SKIP) when no toolchain is found. Closes the Plan 0.3.12 Phase 6 gap. No
   Package.swift or source changes.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch. The land path stamps the version on the master merge commit.

### Checklist

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

**OQ1 — swift-sdk availability on CI.**
The swift-sdk for `wasm32-unknown-none` may not be installed on the GitHub Actions runner. The script's exit-125 skip path handles this: CI records the step as skipped (not failed). A follow-up plan can add sdk installation to the CI workflow if full Embedded verification is desired on every PR.

**OQ2 — `@main` vs top-level code.**
`EmbeddedGADTSmoke.swift` currently uses `@main`. Embedded Swift may require `-parse-as-library` or may not support `@main` on all triples. Phase 1 validates this and Phase 2 adapts the script compile flags accordingly. The source file is not modified.
