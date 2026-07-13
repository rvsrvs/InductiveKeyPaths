# AGENTS.md — Review Dimension Manifest

This file defines the review dimensions used for full-effort parallel code review.
It is read by the `code-review` skill when dispatching subagents.

---

## Dispatch rules

### When to use `parallel-agents`

Dispatch one agent per dimension simultaneously when:
- The changed-file set is **≤ 10 files** (fits comfortably in one agent's context)
- Dimensions are independent — findings in one do not affect another
- Speed matters: all dimension agents run at the same time and return together

Pattern: fan out N dimension-agents over the same file list → synthesize after all return.

### When to use `for-each`

Process files one at a time when:
- The file set is **> 10 files** (a full target or package sweep)
- Fail-fast is required: stop and report after the first violation before continuing
- A checkpoint is needed so an interrupted sweep can resume from where it stopped

Pattern: iterate over files sequentially; each file-agent checks all applicable dimensions.

### Hybrid (large changeset + full effort)

When a changeset is large (> 10 files) and full-effort review is required:
1. Use `parallel-agents` to start all dimension-agents simultaneously
2. Each dimension agent uses `for-each` internally to iterate over its file list
3. Synthesize findings after all dimension agents return

This maximises parallelism at the dimension level while keeping per-agent context manageable.

---

## Dimension index

| ID | Scope | Reference |
|---|---|---|
| `type-restrictions` | non-macro production | `03-EmbeddedSwift/01-TypeRestrictions.md` |
| `runtime-restrictions` | non-macro production | `03-EmbeddedSwift/02-RuntimeRestrictions.md` |
| `type-system` | non-macro production | `03-EmbeddedSwift/03-TypeSystemRestrictions.md` + `06-TypeSafety.md` |
| `concurrency` | non-macro production | `03-EmbeddedSwift/04-AdvancedRestrictions.md` |
| `code-organization` | non-macro production | `02-CodeOrganization.md` |
| `memory-management` | non-macro production | `07-MemoryManagement.md` |
| `error-handling` | non-macro production | `08-ErrorHandling.md` |
| `macro-codegen` | macro targets only | `04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md` + `03-FormattingStandards.md` + `04-InliningStandards.md` |
| `migration` | all targets | `Evolution.md` (Plan 1 → Plan 2+ hard constraints) |
| `testing` | test targets only | `09-Testing.md` + `10-Recording.md` |

All reference paths are relative to `.claude/skills/coding-standards/references/` unless noted.

---

## Scope definitions

| Scope tag | Meaning |
|---|---|
| `non-macro production` | All `.swift` files except those in macro implementation targets (see `Package.swift` to identify them) |
| `macro targets only` | `.swift` files inside macro implementation targets only |
| `test targets only` | `.swift` files inside test targets only |
| `all targets` | Every `.swift` file regardless of target |

---

## Dimensions

### type-restrictions

**Scope:** non-macro production  
**References:**
- `.claude/skills/coding-standards/references/03-EmbeddedSwift/01-TypeRestrictions.md`

Key constructs:
- `Any`, `AnyObject` used as a type — use generic `<T>` instead
- `@escaping` closures — use `async/await` or `borrowing`
- Untyped `throws` — must be `throws(ErrorType)`
- Runtime class instantiation — use `struct` or `actor`

---

### runtime-restrictions

**Scope:** non-macro production  
**References:**
- `.claude/skills/coding-standards/references/03-EmbeddedSwift/02-RuntimeRestrictions.md`

Key constructs:
- `Mirror`, `type(of:)` — use compile-time generics
- `@objc`, `NSObject` — use pure Swift types
- `@dynamicMemberLookup` — use static `KeyPath`

---

### type-system

**Scope:** non-macro production  
**References:**
- `.claude/skills/coding-standards/references/03-EmbeddedSwift/03-TypeSystemRestrictions.md`
- `.claude/skills/coding-standards/references/06-TypeSafety.md`

Key constructs:
- `any Protocol` in stored properties — use `some Protocol` or a generic parameter
- Heap-allocated class types — prefer `struct` or `actor`
- Metatype parameters — prefer compile-time generic constraints

---

### concurrency

**Scope:** non-macro production  
**References:**
- `.claude/skills/coding-standards/references/03-EmbeddedSwift/04-AdvancedRestrictions.md`

Key constructs:
- `DispatchQueue` — use structured concurrency (`async`/`Task`)
- `NSString`, `NSArray`, and other Foundation bridged types — use Swift native types
- `Combine` framework — use `async`/`await`

---

### code-organization

**Scope:** non-macro production  
**References:**
- `.claude/skills/coding-standards/references/02-CodeOrganization.md`

Key constructs:
- Method body > 20 executable lines — refactor into smaller `init`s or computed properties
- No-arg `func foo() -> T` — must be `var foo: T` (computed property)
- Top-level free function — must be `init` on the return type
- Static builder function on another type — must be `init` on the return type

---

### memory-management

**Scope:** non-macro production  
**References:**
- `.claude/skills/coding-standards/references/07-MemoryManagement.md`

Key constructs:
- Missing `borrowing`/`consuming`/`inout` on value-type parameters (full effort only)
- `~Copyable` not applied to resource-managing types (full effort only)
- Missing `async` on functions that can suspend (full effort only)

---

### error-handling

**Scope:** non-macro production  
**References:**
- `.claude/skills/coding-standards/references/08-ErrorHandling.md`

Key constructs:
- Untyped `throws` — must be `throws(ErrorType)` or `Result<T, E>`
- `[Error]` or `[any Error]` collections — use generic `ErrorCollection<E>`

---

### macro-codegen

**Scope:** macro targets only  
**References:**
- `.claude/skills/coding-standards/references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md`
- `.claude/skills/coding-standards/references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md`
- `.claude/skills/coding-standards/references/04-MacroDevelopment/03-FormattingStandards.md`
- `.claude/skills/coding-standards/references/04-MacroDevelopment/04-InliningStandards.md`
- `.claude/skills/coding-standards/references/04-MacroDevelopment/02b-SwiftSyntaxBestPractices.md`

Key constructs:
- String interpolation for SwiftSyntax node construction — use node constructors
- `.tab` trivia — use `.spaces(n)`
- Static builder functions on SwiftSyntax nodes — use `init` on the return type
- Missing `@inlinable` on performance-critical paths
- Missing `@inline(__always)` on thin wrappers

---

### migration

**Scope:** all targets  
**References:**
- `Evolution.md` (repo root) — Plan 1 → Plan 2+ migration constraints

Key constructs (hard errors — flag and stop immediately):
- `deinit` in any type
- `weak self` captured in a stored closure
- Inheritance: `class Foo: Bar`

---

### testing

**Scope:** test targets only  
**References:**
- `.claude/skills/coding-standards/references/09-Testing.md`
- `.claude/skills/coding-standards/references/10-Recording.md`

Key constructs:
- `assertMacro` missing `diagnostics:` parameter when macro emits diagnostics
- Snapshot recording left on (`record: true`) in committed tests
- Test file exceeding line-length limit
- `RecordingConfiguration.current()` not used for configurable recording

---

## Violation report format

Each dimension agent must return findings in this format, or `"none"` if clean:

```
FILE: <path>:<line>
DIMENSION: <dimension-id>
RULE: <rule name>
CODE: <offending line>
FIX:  <suggested fix>
```
