---
name: package-standards-review
description: This skill should be used when a release tag is about to be created or a full-package style audit has been requested.
allowed-tools: [Agent]
metadata:
  tier: pack
  pack: swift
  invocation: explicit
---

# Package Standards Review

Dispatch the audit to a fresh-context agent — do not run the audit inline.

## Dispatch

Substitute `[--low or --full]` with the actual effort flag received from the user before dispatching the agent.

Use the Agent tool with this prompt:

> You are an independent package auditor. Assume nothing about standards compliance until you have read the source files.
>
> Effort level: [--low or --full].
>
> **Step 1 — Identify targets and exemptions**
> Read `Package.swift`. Identify macro implementation targets (exempt from coding-standards): target name ends in `Macro`/`MacroImpl`/`MacroPlugin`, depends on `SwiftSyntax`/`SwiftSyntaxMacros`/`SwiftCompilerPlugin`, or type is `.macro(...)`. Build two lists: reviewable targets and exempt targets.
>
> **Step 2 — Discover source files**
> For each reviewable target, use `XcodeGlob` (or `find Sources Tests -name "*.swift"`) to list all `.swift` files under `Sources/<TargetName>/` and `Tests/<TargetName>/`. Group files by target.
>
> **Step 3 — Dispatch parallel review agents**
> Spawn one agent per target. Each agent receives its target's file list, effort level, and target name. Each agent iterates over its files using the for-each pattern, checking against coding-standards rules:
>
> - Low effort: top violations (untyped throws, no-arg funcs >20 lines, free functions) + migration constraints
> - Full effort: all rules including ownership defaults, `~Copyable`, `async` defaults, and test rules
>
> **Step 4 — Aggregate and report**
> Format output as:
>
> ```text
> ## Package Standards Review — <effort>
> ### Summary
> - Targets reviewed: N / exempt: M / files: K / violations: V
> ### Violations by target
> #### <TargetName>
> FILE: ...  RULE: ...  CODE: ...  FIX: ...
> ### Exempt targets
> - <MacroTargetName> — macro implementation
> ```
>
> If clean: "All N files across M targets: no violations found."
>
> Execute all four steps, including dispatching parallel agents per target. Return the full audit report.

Report the agent's verdict to the user.

---

## Purpose

Review every Swift source file in the package against the project's `standards:coding-standards` skill. This is a whole-package audit, not a diff-scoped check. Use it for periodic health checks or before tagging a release.

## Invocation

```text
/swift:package-standards-review --low
/swift:package-standards-review --full
```

If no effort flag is provided, ask before proceeding:

> "Please specify an effort level: `--low` (top violations + migration constraints) or `--full` (all rules, including ownership defaults, `~Copyable`, `async` defaults)."

---

## Step 1 — Identify targets and exemptions

Read `Package.swift` to enumerate all targets. Identify which targets are **macro implementation targets** — these are exempt from `standards:coding-standards` (macro code necessarily uses constructs prohibited in production Swift).

Heuristics for identifying a macro implementation target:

- Target name ends in `Macro`, `MacroImpl`, or `MacroPlugin`
- Target depends on `SwiftSyntax`, `SwiftSyntaxMacros`, or `SwiftCompilerPlugin`
- Target type is `.macro(...)` in `Package.swift`

If the classification is ambiguous, ask the user before excluding a target.

Record two lists:

- **Reviewable targets** — all targets not identified as macro implementations
- **Exempt targets** — macro implementation targets (skip entirely)

---

## Step 2 — Discover source files

For each reviewable target, use `XcodeGlob` to list all `.swift` files under that target's source directory. Typical paths are `Sources/<TargetName>/` and `Tests/<TargetName>/`.

Group files by target. This grouping matters for the report and for dispatching parallel agents in Step 3.

If `XcodeGlob` is unavailable, fall back to:

```bash
find Sources Tests -name "*.swift" | sort
```

---

## Step 3 — Dispatch parallel review agents, each iterating its files

Spawn one review agent per target using the `core:parallel-agents` skill. Each agent receives:

- The list of `.swift` files for that target
- The effort level (`--low` or `--full`)
- The target name (for labelling violations in the report)

Each agent uses the `core:for-each` skill to iterate over its files one at a time, accumulating violations across the loop:

1. For each file: read it with `XcodeRead`, apply `standards:coding-standards` rules at the specified effort level
2. Record any violations found before moving to the next file
3. After all files: return a structured list of all violations (or "No violations" if clean)

Effort level reference for each agent:

- **Low effort:** top violations from the quick-reference table + migration constraints (no `deinit`, no `weak self` in stored closures, no inheritance)
- **Full effort:** all rules in `standards:coding-standards`, including ownership defaults (`borrowing`/`consuming`/`inout`), `~Copyable` defaults, `async` defaults, and all test rules

---

## Step 4 — Aggregate and report

Collect all agent results. Format the final report as follows:

```text
## Package Standards Review — <effort level>

### Summary
- Targets reviewed: N
- Targets exempt (macro): M
- Files reviewed: K
- Violations found: V

### Violations by target

#### <TargetName>
FILE: Sources/<TargetName>/Foo.swift:42
RULE: @escaping closure prohibited outside macro targets
CODE: func register(handler: @escaping () -> Void)
FIX:  func register() async -> Void

...

### Exempt targets (not reviewed)
- <MacroTargetName> — macro implementation
```

If no violations are found across all targets:

```text
## Package Standards Review — <effort level>
All N files across M targets: no violations found.
```

---

## Effort level reference

| Rule category | --low | --full |
|---|---|---|
| Top violations (quick-reference table) | ✓ | ✓ |
| Migration constraints (no deinit, no weak self, no inheritance) | ✓ | ✓ |
| Ownership defaults (borrowing/consuming/inout) | — | ✓ |
| `~Copyable` defaults | — | ✓ |
| `async` defaults | — | ✓ |
| Test rules (assertMacro, snapshot recording, file length) | — | ✓ |

---

## Notes

- This skill delegates rule knowledge entirely to `standards:coding-standards`. It does not duplicate rule content. When `standards:coding-standards` is updated, this skill automatically benefits.
- Test targets are reviewable by default. Test-specific rules (from `standards:coding-standards` references `references/swift/testing/01-General.md` and `references/swift/testing/02-MacroTesting.md`) apply to test files at full effort.
- Generated files (e.g. DocC output, `.build/`) are never in the Xcode project tree and are never listed by `XcodeGlob` — no explicit exclusion is needed.
- If a target's source directory cannot be found, report it as a warning in the summary rather than silently skipping it.

## Post-completion audit (optional)

After this skill completes, run:

```bash
harness exec session-subagent-audit.sh \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
