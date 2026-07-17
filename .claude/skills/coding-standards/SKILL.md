---
name: coding-standards
description: This skill should be used when the user asks for Swift coding style rules, naming conventions, comment policy, or the exception process for any convention in this project.
---

# Coding Standards Review

## When to invoke

- After writing any Swift source file
- Before marking a phase complete (Step 5b in CLAUDE.md)
- When `code-review` flags a potential violation
- When writing code examples in a new plan

## Quick reference — top violations

The rules below are NOT exhaustive. Every rule in the reference documents exists because a previous
version of Claude violated it. Read the full documents before concluding something is allowed.

| Violation | Fix | Full rule |
|---|---|---|
| `Any`, `AnyObject` as type | Generic `<T>` constraint | [01-QuickReference.md](references/01-QuickReference.md) |
| `@escaping` closure | `async/await` or `borrowing` | [03-EmbeddedSwift/01-TypeRestrictions.md](references/03-EmbeddedSwift/01-TypeRestrictions.md) |
| `throws` (untyped) | `throws(MyError)` or `Result<T, E>` | [08-ErrorHandling.md](references/08-ErrorHandling.md) |
| `class Foo` in non-macro source | `struct` or `actor` | [03-EmbeddedSwift/03-TypeSystemRestrictions.md](references/03-EmbeddedSwift/03-TypeSystemRestrictions.md) |
| `DispatchQueue` | `async`/`Task` | [03-EmbeddedSwift/04-AdvancedRestrictions.md](references/03-EmbeddedSwift/04-AdvancedRestrictions.md) |
| `Mirror` / `type(of:)` | Compile-time generics | [03-EmbeddedSwift/02-RuntimeRestrictions.md](references/03-EmbeddedSwift/02-RuntimeRestrictions.md) |
| `@objc` / `NSObject` | Pure Swift only | [03-EmbeddedSwift/02-RuntimeRestrictions.md](references/03-EmbeddedSwift/02-RuntimeRestrictions.md) |
| `any Protocol` in stored property | `some Protocol` or generic parameter | [03-EmbeddedSwift/03-TypeSystemRestrictions.md](references/03-EmbeddedSwift/03-TypeSystemRestrictions.md) |
| No-arg `func foo() -> T` | Computed property `var foo: T` | [02-CodeOrganization.md](references/02-CodeOrganization.md) |
| Method body >20 executable lines | Refactor | [02-CodeOrganization.md](references/02-CodeOrganization.md) |
| Top-level free function | `init` on return type | [02-CodeOrganization.md](references/02-CodeOrganization.md) |
| Static builder on another type | `init` on return type | [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md) |
| String interpolation for SwiftSyntax | Node constructors | [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md) |

## Scope — what these rules apply to

**Applies:**
- All production Swift code except macro implementation targets
- Code **generated** by macros at the call site

**Exempt:**
- Macro **implementation** targets (check CLAUDE.md or `Package.swift` to identify which targets are macro implementations — they are the only exempt targets)

## Full reference documents

Start with [01-QuickReference.md](references/01-QuickReference.md).
For any rule in the quick reference, follow its link to the chapter document for the full constraint and fix examples.

| Document | Covers |
|---|---|
| [01-QuickReference.md](references/01-QuickReference.md) | All prohibited constructs, one-line summary |
| [02-CodeOrganization.md](references/02-CodeOrganization.md) | Method length, computed properties, file structure |
| [03-EmbeddedSwift.md](references/03-EmbeddedSwift.md) | Embedded Swift scope and chapter index |
| [03-EmbeddedSwift/01-TypeRestrictions.md](references/03-EmbeddedSwift/01-TypeRestrictions.md) | `Any`, `@escaping`, untyped `throws`, class instantiation |
| [03-EmbeddedSwift/02-RuntimeRestrictions.md](references/03-EmbeddedSwift/02-RuntimeRestrictions.md) | `Mirror`, `@objc`, `@dynamicMemberLookup` |
| [03-EmbeddedSwift/03-TypeSystemRestrictions.md](references/03-EmbeddedSwift/03-TypeSystemRestrictions.md) | Existentials, heap types, metatypes |
| [03-EmbeddedSwift/04-AdvancedRestrictions.md](references/03-EmbeddedSwift/04-AdvancedRestrictions.md) | Concurrency, `DispatchQueue`, Foundation types |
| [04-MacroDevelopment.md](references/04-MacroDevelopment.md) | Macro chapter index |
| [04-MacroDevelopment/01-MacroBasics.md](references/04-MacroDevelopment/01-MacroBasics.md) | Macro patterns, exemption scope |
| [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md) | SwiftSyntax code generation rules |
| [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md) | Why static builders are prohibited |
| [04-MacroDevelopment/03-FormattingStandards.md](references/04-MacroDevelopment/03-FormattingStandards.md) | `.spaces(n)` trivia, trivia rules |
| [04-MacroDevelopment/04-InliningStandards.md](references/04-MacroDevelopment/04-InliningStandards.md) | `@inlinable`, `@inline(__always)` |
| [06-TypeSafety.md](references/06-TypeSafety.md) | Generics, opaque types, protocol constraints |
| [07-MemoryManagement.md](references/07-MemoryManagement.md) | `~Copyable`, `borrowing`/`consuming`/`inout`, `async` defaults |
| [08-ErrorHandling.md](references/08-ErrorHandling.md) | Typed throws, `Result<T, E>` |
| [09-Testing.md](references/09-Testing.md) | `assertMacro`, `diagnostics:`, snapshot rules, file length |
| [10-Recording.md](references/10-Recording.md) | Snapshot recording configuration, `RecordingConfiguration.current()` |
| [12-ExceptionProcess.md](references/12-ExceptionProcess.md) | How to request a standards exception |

## Migration constraints

Read `Evolution.md` for the current plan-to-plan migration constraints. All listed constructs are hard errors — flag and fix immediately. Do not enumerate them here; derive at runtime so this skill stays current across plans.

## Exception process

If a standard must be violated, follow [12-ExceptionProcess.md](references/12-ExceptionProcess.md):
1. **Request permission** — do not simply make the exception
2. Document the reason in a code comment at the violation site
3. Reference the exception in the phase CHANGELOG entry
