---
name: xcode-build-expert
description: This skill should be used when invoking Xcode builds (Package or App/Tuist track), choosing between Xcode IDE MCP tools and raw xcodebuild, selecting schemes and destinations, archiving for distribution, interpreting build diagnostics, or understanding Apple platform SDK constraints and deployment target requirements.
metadata:
  type: reference
  role: advisory build-expertise (not enforcement)
  tier: project
  pack: project
  invocation: discovered
---

# Build + Xcode Expert

Advisory reference for Xcode build commands, IDE vs headless routing, Apple platform
constraints, and diagnostic interpretation. This skill supplies **how to build, when to use
which tool, and what errors mean** — the companion to `standards:coding-standards`, which owns the
enforced rules. It does not police or rewrite code; it explains, routes, and shows correct
build patterns.

Companion to `swift:swift-ownership-expert` (language semantics) and `swift:swift-macro-expert` (macro
module setup). For project scaffolding and layout see `swift:project-create`.

---

## Quick routing table

| Task | Reference |
|---|---|
| Choose MCP vs `xcodebuild` | [references/xcode-mcp/README.md](references/xcode-mcp/README.md) |
| Detect build environment (IDE running?) | `scripts/detect-build-environment.sh` |
| List schemes (no default pick) | `scripts/list-schemes.sh` (`XCODEBUILD=` override) |
| Parse test-log totals | `.claude/scripts/parse-test-log.sh` |
| Basic `xcodebuild` flags | [references/xcodebuild/01-BasicInvocation.md](references/xcodebuild/01-BasicInvocation.md) |
| Schemes and run destinations | [references/xcodebuild/02-SchemesAndDestinations.md](references/xcodebuild/02-SchemesAndDestinations.md) |
| Archiving / XCFramework assembly | [references/xcodebuild/03-Archiving.md](references/xcodebuild/03-Archiving.md) |
| Apple platform SDK matrix | [references/platforms/01-PlatformSDKMatrix.md](references/platforms/01-PlatformSDKMatrix.md) |
| Deployment target minimums | [references/platforms/02-DeploymentTargets.md](references/platforms/02-DeploymentTargets.md) |
| Embedded Swift build constraints | [references/platforms/03-EmbeddedConstraints.md](references/platforms/03-EmbeddedConstraints.md) |
| Build failure interpretation | [references/diagnostics/01-BuildFailures.md](references/diagnostics/01-BuildFailures.md) |
| Warning suppression rules | [references/diagnostics/02-WarningSuppression.md](references/diagnostics/02-WarningSuppression.md) |

---

## Step 1 — Detect the build environment

Before choosing a build command, run the environment detector:

```bash
/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/detect-build-environment.sh"
# OUTPUT: BUILD_ENV=mcp|xcodebuild|unavailable
```

| `BUILD_ENV` value | Meaning | Action |
|---|---|---|
| `mcp` | Xcode IDE is running; MCP tools available | Use `BuildProject` / `RunAllTests` / `GetBuildLog` |
| `xcodebuild` | Xcode IDE is not running; headless only | Use `xcodebuild` directly |
| `unavailable` | Xcode is not installed | Stop; install Xcode first |

**Routing rule (HARD):** raw `swift build` and `xcodebuild` are blocked as build gates by
`block-raw-build.sh` when the Xcode IDE is open. Always prefer MCP in that context.

---

## Step 2 — Navigation map

Match the build task to the reference hierarchy:

### MCP vs xcodebuild choice

`references/xcode-mcp/` — when to use each MCP tool, which MCP tools map to which
`xcodebuild` subcommands, and when `xcodebuild` is the right fallback.

### Raw xcodebuild usage

`references/xcodebuild/` — flag reference, scheme and destination selection, archiving
for distribution. Three topic files cover basic invocation through archiving.

### Platform and SDK guidance

`references/platforms/` — SDK matrix (which platforms are available per Xcode release),
deployment target recommendations, and Embedded Swift build constraints. Deployment target
minimums are **also documented** in
[`project-create/references/platform-deployment-minimums.md`](../project-create/references/platform-deployment-minimums.md)
— consult `platform-deployment-minimums.md` for the canonical recommended minimums table; this skill's
`references/platforms/02-DeploymentTargets.md` cross-references it and adds build-time
advice for setting targets correctly.

### Diagnostics

`references/diagnostics/` — reading build failure output, finding the root error in a
cascade, and suppressing warnings correctly without violating zero-warnings policy.

---

## Key rules (summary)

- **MCP first:** use `BuildProject` / `RunAllTests` when Xcode IDE is running. See
  `references/xcode-mcp/01-MCPTools.md` for the full tool list.
- **Zero warnings is mandatory:** `Package.swift` treats warnings as errors. Do not
  suppress with `#warning` or `-suppress-warnings` unless `standards:coding-standards` explicitly
  allows it.
- **Block-raw-build policy:** `block-raw-build.sh` will abort raw `swift build` /
  `xcodebuild` when the IDE is running. This is enforced; do not route around it.
- **Project layout cross-reference:** canonical SPM and Tuist build paths live in
  `project-create/references/canonical-layouts.md`. This skill does not duplicate those
  folder trees.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
