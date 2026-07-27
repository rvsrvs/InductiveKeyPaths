---
name: coding-standards
description: This skill should be used when the user asks for Swift coding style rules, naming conventions, comment policy, or the exception process for any convention in this project.
---

# Coding Standards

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
| Embedded declared in Package.swift or README.md | `03-EmbeddedSwift`: **mandatory** — all non-Embedded constructs are errors |
| No Embedded declaration | `03-EmbeddedSwift`: **preferred practice** — choose Embedded-compatible constructs when a choice exists; do not flag non-Embedded constructs as errors |
| Macro targets in Package.swift or README.md declares macro development | Load `04-MacroDevelopment` and `09-Testing/02-MacroTesting.md` |
| No macro targets | Skip `04-MacroDevelopment` and `09-Testing/02-MacroTesting.md` |

---

## Step 2 — Quick reference

**Rule markers:** No marker = always enforced · **[E]** = error when project targets Embedded Swift, prefer-avoid otherwise · **[M]** = enforced only in projects with macro targets

### Always-enforced violations

| Violation | Fix | Full rule |
|---|---|---|
| `throws` (untyped) | `throws(MyError)` or `Result<T, E>` | [08-ErrorHandling.md](references/08-ErrorHandling.md) |
| No-arg `func foo() -> T` | Computed property `var foo: T` | [02-CodeOrganization.md](references/02-CodeOrganization.md) |
| Method body >20 executable lines | Refactor | [02-CodeOrganization.md](references/02-CodeOrganization.md) |
| Top-level free function | `init` on return type | [02-CodeOrganization.md](references/02-CodeOrganization.md) |

### Embedded Swift restrictions **[E]**

| Violation | Fix | Full rule |
|---|---|---|
| `Any`, `AnyObject` as type | Generic `<T>` constraint | [03-EmbeddedSwift/01-TypeRestrictions.md](references/03-EmbeddedSwift/01-TypeRestrictions.md) |
| `@escaping` closure | `async/await` or `borrowing` | [03-EmbeddedSwift/01-TypeRestrictions.md](references/03-EmbeddedSwift/01-TypeRestrictions.md) |
| `class Foo` in production source | `struct` or `actor` | [03-EmbeddedSwift/03-TypeSystemRestrictions.md](references/03-EmbeddedSwift/03-TypeSystemRestrictions.md) |
| `Mirror` / `type(of:)` | Compile-time generics | [03-EmbeddedSwift/02-RuntimeRestrictions.md](references/03-EmbeddedSwift/02-RuntimeRestrictions.md) |
| `@objc` / `NSObject` | Pure Swift only | [03-EmbeddedSwift/02-RuntimeRestrictions.md](references/03-EmbeddedSwift/02-RuntimeRestrictions.md) |
| `any Protocol` in stored property | `some Protocol` or generic parameter | [03-EmbeddedSwift/03-TypeSystemRestrictions.md](references/03-EmbeddedSwift/03-TypeSystemRestrictions.md) |
| `DispatchQueue` | `async`/`Task` | [03-EmbeddedSwift/04-AdvancedRestrictions.md](references/03-EmbeddedSwift/04-AdvancedRestrictions.md) |
| `NSString`, `NSArray`, etc. | Swift native types | [03-EmbeddedSwift/04-AdvancedRestrictions.md](references/03-EmbeddedSwift/04-AdvancedRestrictions.md) |

### Macro development rules **[M]**

| Violation | Fix | Full rule |
|---|---|---|
| Static builder on another type | `init` on return type | [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md) |
| String interpolation for SwiftSyntax | Node constructors | [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md) |
| `.tab` in macro code | `.spaces(n)` | [04-MacroDevelopment/03-FormattingStandards.md](references/04-MacroDevelopment/03-FormattingStandards.md) |

### `@GADT` and `@BorrowedWitness` conventions **[M]**

`@GADT` (redesigned 0.2.13) is an attached peer macro on a readable ADT `Signature` enum. Apply
it only when the enum has at least one non-system protocol (the *domain* protocol) in its
inheritance clause, and always pass the required `@GADT(namespace: <NamespaceEnum>)` argument — a
peer macro cannot read its enclosing type's name. Mark recursive slots with the library
`Inductive<each Index>` carrier (never `any P`); the macro lifts each to a constrained generic
tail. An `Inductive` in a function-argument (negative) position is a strict-positivity error.
Keep the three roles distinct: `Inductive` (the slot *marker*), `Induction` (the generated
*family-bound* protocol), and the *namespace* enum the peers are emitted into.

**Confined-existential exception (approved, Plan 2.13 D1).** The `Inductive` carrier stores its
child as `any InductiveElement` so a `Signature` value is a runtime-walkable erased tree. This is
a deliberate, documented exception to the Embedded-compatibility preference: the existential is
confined to the ADT/marker erased-view path and must **not** appear in the generated case structs,
which stay stack-allocated and existential-free.

`~Escapable` witness types: `@BorrowedWitness`-generated `BorrowedP` and `MutableBorrowedP`
are `~Copyable, ~Escapable`. Do not store them in properties, return them from functions, or
capture them in `@escaping` closures. Use them only within the scoped entry-point closure.

---

## Step 3 — Scope

**Always applies:**

- All production Swift code
- Code organization rules (§2)
- Type safety and memory management (§6, §7)
- Error handling (§8)
- General testing (§9-General)

**Conditionally applies:**

- **Embedded Swift restrictions (§3):** mandatory when Package.swift or README.md declares Embedded Swift; preferred practice otherwise
- **Macro standards (§4, §9-Macro):** only when Package.swift has macro targets or README.md declares macro development

**Macro implementation targets** (the targets that run at compile time, not the call sites) are exempt from production code rules. Identify them from Package.swift.

---

## Step 4 — Full reference documents

Start with [01-QuickReference.md](references/01-QuickReference.md) for a complete prohibited-constructs list.

### Always-load documents

| Document | Covers |
|---|---|
| [01-QuickReference.md](references/01-QuickReference.md) | All prohibited constructs, one-line summary |
| [02-CodeOrganization.md](references/02-CodeOrganization.md) | Method length, computed properties, file structure |
| [05-ScriptDevelopment.md](references/05-ScriptDevelopment.md) | Shell script organization and standards |
| [06-TypeSafety.md](references/06-TypeSafety.md) | Generics, opaque types, protocol constraints |
| [07-MemoryManagement.md](references/07-MemoryManagement.md) | `~Copyable`, `borrowing`/`consuming`/`inout`, `async` defaults |
| [08-ErrorHandling.md](references/08-ErrorHandling.md) | Typed throws, `Result<T, E>`, `reportIssue` for programmer errors (§8.3) |
| [09-Testing/01-General.md](references/09-Testing/01-General.md) | Swift Testing framework requirements, CustomDump assertion rules (§9.1), transitive dependency linking (§9.2) |
| [12-ExceptionProcess.md](references/12-ExceptionProcess.md) | How to request a standards exception |

### Conditional — Embedded Swift **[E]**

| Document | Covers |
|---|---|
| [03-EmbeddedSwift.md](references/03-EmbeddedSwift.md) | Embedded Swift scope and chapter index |
| [03-EmbeddedSwift/01-TypeRestrictions.md](references/03-EmbeddedSwift/01-TypeRestrictions.md) | `Any`, `@escaping`, untyped `throws`, class instantiation |
| [03-EmbeddedSwift/02-RuntimeRestrictions.md](references/03-EmbeddedSwift/02-RuntimeRestrictions.md) | `Mirror`, `@objc`, `@dynamicMemberLookup` |
| [03-EmbeddedSwift/03-TypeSystemRestrictions.md](references/03-EmbeddedSwift/03-TypeSystemRestrictions.md) | Existentials, heap types, metatypes |
| [03-EmbeddedSwift/04-AdvancedRestrictions.md](references/03-EmbeddedSwift/04-AdvancedRestrictions.md) | Concurrency, `DispatchQueue`, Foundation types |

### Conditional — Macro development **[M]**

| Document | Covers |
|---|---|
| [04-MacroDevelopment.md](references/04-MacroDevelopment.md) | Macro chapter index |
| [04-MacroDevelopment/01-MacroBasics.md](references/04-MacroDevelopment/01-MacroBasics.md) | Macro patterns, exemption scope |
| [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md) | SwiftSyntax code generation rules |
| [04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md](references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md) | Why static builders are prohibited |
| [04-MacroDevelopment/03-FormattingStandards.md](references/04-MacroDevelopment/03-FormattingStandards.md) | `.spaces(n)` trivia, trivia rules |
| [04-MacroDevelopment/04-InliningStandards.md](references/04-MacroDevelopment/04-InliningStandards.md) | `@inlinable`, `@inline(__always)` |
| [09-Testing/02-MacroTesting.md](references/09-Testing/02-MacroTesting.md) | Macro-specific test requirements |
| [09-Testing/02-MacroTesting/10-Recording.md](references/09-Testing/02-MacroTesting/10-Recording.md) | Snapshot recording configuration |
| [13-SyntaxTargetOrganization.md](references/13-SyntaxTargetOrganization.md) | Syntax target structure (project-specific) |

---

## Migration constraints

Read `Evolution.md` (if present) for the current plan-to-plan migration constraints. All listed constructs are hard errors — flag and fix immediately.

---

## Exception process

If a standard must be violated, follow [12-ExceptionProcess.md](references/12-ExceptionProcess.md):

1. **Request permission** — do not simply make the exception
2. Document the reason in a code comment at the violation site
3. Reference the exception in the phase CHANGELOG entry

---

## Additional References

### Swift Syntax Code Generation (subsections of §4.4)

- `references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.1-SingleArgumentFunctionConversion.md`
- `references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.2-MultiArgumentFunctionConversion.md`
- `references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.3-ZeroArgumentFunctionConversion.md`
- `references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.4-ComplexMultiArgumentExample.md`
- `references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.5-NamingConventions.md`
- `references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.6-Rationale.md`
- `references/04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.8-ExtensionPlacementRequirements.md`

### Additional Macro Development References

- `references/04-MacroDevelopment/02b-SwiftSyntaxBestPractices.md`
- `references/04-MacroDevelopment/05-MacroLimitations.md`
- `references/04-MacroDevelopment/06-FunctionParameterFormatting.md`

### Topic references

Process/tooling topic references, listed in order (`19-VerificationLoops` is the final topic
reference, immediately before the trailers):

- [17-WorkflowRouteDiscipline.md](references/17-WorkflowRouteDiscipline.md) — deterministic branching in code, judgment in agents; route/state-transition discipline
- [18-ContextEngineering.md](references/18-ContextEngineering.md) — rightsizing (rules→judgment, interface-over-examples, rich references) within the protected invariants
- [19-VerificationLoops.md](references/19-VerificationLoops.md) — where a verification loop fires (standalone / embedded / chained / PR-wide); escalation signal; verification-trigger reliability

### Appendices

Trailer references, listed last:

- `references/97-References.md`
- `references/98-Appendices.md`
- `references/99-RevisionHistory.md`
