---
name: swift-macro-expert
description: This skill should be used when writing or reviewing code that declares a Swift macro role, implements a macro expansion entry point, emits diagnostics from a macro body, or sets up the multi-target @CompilerPlugin module layout for a macro package.
metadata:
  type: reference
  role: advisory language-expertise (not enforcement)
  tier: pack
  pack: swift
  invocation: discovered
---

# Swift Macro Expert

Advisory reference for Swift macros: macro roles, expansion entry points, diagnostics
emission, and the multi-target `@CompilerPlugin` module layout. This skill supplies
**semantics and patterns** — the *why* and the *how* for authoring correct macro
implementations. It is the companion to `standards:coding-standards` (enforced rules) and
`swift:swift-syntax-expert` (AST traversal and node construction).

It does not police or rewrite code; it explains, routes, and shows correct patterns.

Sibling to `swift:swift-syntax-expert` and `swift:swift-ownership-expert`: language-expertise, not a
lint gate.

---

## Scope and boundaries

This skill covers the Swift macro system: `@freestanding`, `@attached`, protocol conformances
(`ExpressionMacro`, `DeclarationMacro`, etc.), `MacroExpansionContext`, and diagnostics
emission via `context.diagnose()`. It does **not** cover:

- SwiftSyntax AST traversal and node construction → see `swift:swift-syntax-expert`.
- Module layout (folder tree, `Package.swift` target structure) → see
  `project-create/references/canonical-layouts.md` § macro.
- Xcode build commands, schemes, and archiving → use the Xcode MCP build tools.
- Ownership / non-escapable types → see `swift:swift-ownership-expert`.

---

## Quick routing table

See [references/README.md](references/README.md) for a navigation guide to all topic files.

| Task | Reference |
|---|---|
| Macro role attributes and protocol conformances | [references/01-MacroRolesAndConformances.md](references/01-MacroRolesAndConformances.md) |
| Expansion entry points and `MacroExpansionContext` | [references/02-ExpansionEntryPoints.md](references/02-ExpansionEntryPoints.md) |
| Diagnosing errors and warnings from macro body | [references/03-DiagnosticsEmission.md](references/03-DiagnosticsEmission.md) |
| `@CompilerPlugin` module setup and coding-standards exemption | [references/04-CompilerPluginModuleSetup.md](references/04-CompilerPluginModuleSetup.md) |

---

## Module layout pointer

The canonical folder tree for a macro package (`MyMacro/`, `MyMacroImpl/`, `MyMacroClient/`,
`MyMacroTests/`) is defined and maintained in
`project-create/references/canonical-layouts.md` § macro.

Do **not** re-derive or paraphrase the folder tree here. Read that section directly.

---

## Key distinctions

### `@freestanding` vs `@attached`

| Role family | Syntax | Attached to |
|---|---|---|
| `@freestanding(expression)` | `#foo(...)` | Nothing — produces an expression |
| `@freestanding(declaration)` | `#foo(...)` | Nothing — produces one or more declarations |
| `@attached(accessor)` | `@Foo` | Stored property — adds get/set/init/willSet/didSet |
| `@attached(memberAttribute)` | `@Foo` | Type — adds attributes to members |
| `@attached(member)` | `@Foo` | Type — adds new member declarations |
| `@attached(peer)` | `@Foo` | Declaration — emits a peer declaration alongside it |
| `@attached(extension)` | `@Foo` | Type — emits an extension |
| `@attached(body)` | `@Foo` | Function — replaces / generates the body |

### Freestanding overloading pitfall

**Do not overload a `@freestanding(expression)` macro name with labeled variants.**
Swift performs type-directed re-expansion: the compiler selects the macro overload based
on the expected return type at the call site. If two overloads share a name, the
disambiguation depends on type inference resolving before expansion begins — this is
fragile and breaks in practice.

**Use distinct names instead.** Example from InductiveKeyPath:

```text
#inductive(...)        — declares AnyInductiveKeyPath<Root,Value>
#inductiveWritable(...)— declares AnyInductiveCasePath<Root,Value>
```

Do **not** use `#inductive(writable:...)` as a labeled overload of `#inductive`.

### `some Protocol` return type prohibition

Swift prohibits `some Protocol` in freestanding macro declarations. The macro must declare
a **concrete** return type. For InductiveKeyPath macros this means:

```swift
// WRONG — compile error:
public macro inductive<Root, Value>(...) -> some InductiveKeyPath<Root, Value> = ...

// CORRECT:
public macro inductive<Root, Value>(...) -> AnyInductiveKeyPath<Root, Value> = ...
```

---

## Key rules (summary)

- **Use distinct macro names, not labeled overloads,** for `@freestanding(expression)`
  macros with different return types. Labeled overloads defeat type-directed re-expansion.
- **Declare concrete return types** in freestanding macros. `some Protocol` is not permitted
  in macro declarations.
- **Emit diagnostics via `context.diagnose()`** inside the macro body — do not `fatalError`
  or `throw`. See `references/03-DiagnosticsEmission.md`.
- **Keep `MyMacroImpl` exempt from coding-standards.** The `@CompilerPlugin` module imports
  `SwiftSyntaxMacros` and generates code that violates several coding-standards rules by design.
  See `references/04-CompilerPluginModuleSetup.md` for the exemption record.
- **Record macro expansion snapshots with MacroTesting.** Do not write manual assertion
  strings; use `assertMacroExpansion(...)` from the MacroTesting library.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
