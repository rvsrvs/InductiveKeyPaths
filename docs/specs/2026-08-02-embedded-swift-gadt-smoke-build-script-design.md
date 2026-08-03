# Design: Embedded-Swift GADT Smoke — Standalone Build Script

> **Status:** Approved for plan-create  
> **Date:** 2026-08-02  
> **Release:** patch  
> **Refines:** Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (deferred Embedded smoke, Phase 6 degradation gap)

---

## Scope

A single shell script (`build-embedded-gadt-smoke.sh`) that compiles `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` with `-enable-experimental-feature Embedded` against a bare-metal triple, proving the substrate is genuinely heap-free and existential-free under the Embedded Swift compilation model.

**No `Package.swift` changes.** The existing `EmbeddedGADTSmoke` host-executable target in `Package.swift` is left in place (it still proves the logic compiles on the host); the script is an additive, out-of-SPM check.

---

## Motivation

Plan 0.3.12 Phase 6 added `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` but the target builds as a plain macOS host executable — not under `-enable-experimental-feature Embedded` — because the macOS host SDK cannot resolve the Swift module for a bare-metal triple. The CHANGELOG records this gap explicitly:

> "The target is a plain host `.executableTarget`, not built under `-enable-experimental-feature Embedded`: on the macOS host SDK that build fails with `Unable to resolve module dependency: 'Swift'`."

This plan closes the gap with a standalone script that uses a swift-sdk or nightly toolchain with Embedded support.

---

## Script Design

### Location and name

`.claude/scripts/build-embedded-gadt-smoke.sh`

Added to `.claude/scripts/INDEX.md` under the "Smoke / validation" section.

### Behaviour

```
build-embedded-gadt-smoke.sh [--triple <triple>] [--swiftc <path>]
```

| Scenario | Exit code | Output |
|---|---|---|
| No Embedded-capable toolchain found | 125 | `SKIP: no Embedded-capable swift-sdk or toolchain found` |
| Compile succeeds | 0 | `OK: EmbeddedGADTSmoke compiled under Embedded Swift (<triple>)` |
| Toolchain found but compile fails | 1 | swiftc stderr + `FAIL: Embedded compilation failed` |

Exit 125 is the POSIX/git "SKIP" convention — CI runners that use `git bisect run` treat it as "skip this revision"; CI scripts can treat it as a non-blocking result on machines without the Embedded toolchain.

### Toolchain probe (Phase 1 research gate)

The script probes in order:

1. `swift sdk list` — looks for a swift-sdk whose name contains `embedded`, `wasm`, `none-none`, or `bare`
2. `xcrun --find swiftc` — checks if the active Xcode toolchain's `swiftc` supports `-enable-experimental-feature Embedded` (nightly / Xcode 26+)
3. `--swiftc` override if provided on the command line

If none found → exit 125.

**Phase 1 of the plan runs this probe on the development machine and records the result in the plan file**, so the script is written to match available tooling.

### Triple selection

`wasm32-unknown-none` is preferred (smallest, most widely available swift-sdk). `armv7-none-none-eabi` is the fallback for ARM bare-metal if wasm is not available. The probe selects the first available triple from the detected sdk.

### Compile invocation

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

`-o /dev/null` — we only need the compile to succeed, not produce a runnable binary on the host. `-wmo` (whole-module optimisation) is standard for Embedded Swift. `-parse-as-library` matches the `@main` entry point in the source.

### Source file

`Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` — unchanged. The script compiles it as-is; the existing `precondition`-based assertions double as static correctness checks (Embedded Swift evaluates `precondition` at compile time in simple cases).

---

## Documentation updates

### `EmbeddedGADTSmoke.swift` header comment

Replace:

> "The target is a plain host `.executableTarget`, not built under `-enable-experimental-feature Embedded`…"

With:

> "Run `.claude/scripts/build-embedded-gadt-smoke.sh` to compile this source under `-enable-experimental-feature Embedded`. The SPM target in `Package.swift` remains a host executable for IDE integration; the script is the authoritative Embedded proof."

### `Package.swift` comment

The inline comment on the `EmbeddedGADTSmoke` target already documents the gap. Update it to point at the script.

### `GeneralizedAlgebraicDataTypes.md` D7

Update the D7 row in the "Delivered vs. deferred" table from "Dedicated Embedded smoke — none" to "see `build-embedded-gadt-smoke.sh`".

---

## Phase Plan

| Phase | Title | Deliverable |
|---|---|---|
| 0 | Housekeeping | Any leftover items from prior plan |
| 1 | Toolchain probe | Run probe on dev machine; record available sdk/triple in plan file; confirm `wasm32-unknown-none` or fallback |
| 2 | Write `build-embedded-gadt-smoke.sh` | Script with probe + compile + skip/ok/fail exit codes; added to `INDEX.md` |
| 3 | Documentation | Update `EmbeddedGADTSmoke.swift` header, `Package.swift` comment, `GeneralizedAlgebraicDataTypes.md` D7 |

---

## Constraints

- Bash-5 shebang (`#!/opt/homebrew/bin/bash`); `set -euo pipefail`; shellcheck clean
- No `Package.swift` changes
- `EmbeddedGADTSmoke.swift` source not modified (it is the compile fixture, not this plan's deliverable)
- Script must be idempotent and safe to run repeatedly (no side-effects beyond a `/tmp` object file if the compiler writes one; clean up with `trap`)

---

## Open Questions

**OQ1 — swift-sdk availability on CI.**  
The swift-sdk for `wasm32-unknown-none` may not be installed on the GitHub Actions runner. The script's exit-125 skip path handles this: CI records the step as skipped (not failed). A follow-up plan can add sdk installation to the CI workflow if full Embedded verification is desired on every PR.

**OQ2 — `@main` vs top-level code.**  
`EmbeddedGADTSmoke.swift` currently uses `@main`. Embedded Swift may require `-parse-as-library` or may not support `@main` on all triples. Phase 1 validates this and the script may need to pass `-parse-as-library` or strip `@main` via a sed preprocessor step. The source file is not modified — any adaptation is in the script.
