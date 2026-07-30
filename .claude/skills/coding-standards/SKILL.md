---
name: coding-standards
description: This skill should be used when the user asks for a coding or file-format standard in this project — Swift style/naming/comment rules (including Embedded, SwiftUI, macro, or test targets) when working on `.swift`; shell-script standards when working on `.sh`; workflow/JavaScript-harness standards for `.claude/workflows/*.js`; context-engineering/markdown standards when authoring a skill or `CLAUDE.md`; or the shared exception process behind any convention.
---

# Coding Standards

This skill is a **hub**. Every file format the standards know about gets its own reference
hierarchy under `references/`; `SKILL.md` is the **navigation map** that routes each task to
exactly the format (and sub-format) it needs. Consult the map below to find yours.

## Step 1 — Detect project capabilities

Before applying conditional rules, inspect the project:

```bash
REPO=$(git rev-parse --show-toplevel)

# Embedded Swift: look for the flag or a .embedInfo file
grep -qE 'Embedded|embeddedSwift|-enable-experimental-feature Embedded' "$REPO/Package.swift" \
  && echo "EMBEDDED=true" || echo "EMBEDDED=false"

# Macro targets: .macro( product type or .executableTarget with macro keyword
grep -qE '\.macro\(' "$REPO/Package.swift" \
  && echo "MACROS=true" || echo "MACROS=false"

# README can also declare these (check first 100 lines)
head -100 "$REPO/README.md"
```

| Finding | Action |
|---|---|
| Embedded declared in Package.swift or README.md | `swift/embedded/`: **mandatory** — all non-Embedded constructs are errors |
| No Embedded declaration | `swift/embedded/`: **preferred practice** — choose Embedded-compatible constructs when a choice exists; do not flag non-Embedded constructs as errors |
| Macro targets in Package.swift or README.md declares macro development | Load `swift/macros/` and the macro-testing refs under `swift/testing/` |
| No macro targets | Skip `swift/macros/` and the macro-testing refs under `swift/testing/` |

---

## Step 2 — Navigation map

Every file format the standards know about gets its own reference hierarchy. Match the file or
task being edited on the left; consult the hierarchy on the right.

| Editing / task | Hierarchy |
|---|---|
| `.swift` production/source | [`swift/`](references/swift/core/README.md) → `core`, plus [`embedded`](references/swift/embedded/README.md) (Embedded), [`ui`](references/swift/ui/README.md) (SwiftUI), [`macros`](references/swift/macros/README.md) (macro targets) |
| `.swift` tests | [`swift/testing/`](references/swift/testing/README.md) |
| `.sh` shell script | [`bash/`](references/bash/README.md) |
| `.claude/workflows/*.js` | [`workflow/`](references/workflow/README.md) |
| skill / `CLAUDE.md` / markdown / context authoring | [`context/`](references/context/README.md) |
| requesting a standards exception; trailers | [`governance/`](references/governance/README.md) |

Each hierarchy's `README.md` names what lives there and indexes its files, which are numbered
locally from `01` inside that hierarchy.

---

## Migration constraints

Read `Evolution.md` (if present) for the current plan-to-plan migration constraints. All listed
constructs are hard errors — flag and fix immediately.

**Mechanical lint:** many Swift / Evolution prohibitions are also enforced by Homebrew
SwiftLint via root `.swiftlint.yml` and `Tests/.swiftlint.yml` (P1 YAML subset — see
`docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` § P1 enforcement
table). Treat a clean `swiftlint` as necessary but not sufficient: structural standards remain
review-only until native rules (design P2) land.

---

## Exception process

If a standard must be violated, follow the exception process in
[`governance/`](references/governance/README.md):

1. **Request permission** — do not simply make the exception
2. Document the reason in a code comment at the violation site
3. Reference the exception in the phase CHANGELOG entry
