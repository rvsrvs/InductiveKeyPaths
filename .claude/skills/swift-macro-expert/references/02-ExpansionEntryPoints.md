# Expansion Entry Points and `MacroExpansionContext`

Every macro implementation provides a static `expansion(of:in:)` method (or a role-specific
variant). The method receives the macro syntax node and a `MacroExpansionContext` that
provides source-location information, unique-name generation, and diagnostics.

---

## `ExpressionMacro` entry point

```swift
import SwiftSyntax
import SwiftSyntaxMacros

public struct StringifyMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        guard let argument = node.arguments.first?.expression else {
            throw MacroExpansionError.message("stringify requires one argument")
        }
        return "(\(argument), \(literal: argument.description))"
    }
}
```

The return type is `ExprSyntax` — a type-erased expression node.

---

## `DeclarationMacro` entry point

```swift
public struct MakeAddFunctionMacro: DeclarationMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // Return an array of declaration nodes
        return [
            "func add(_ a: Int, _ b: Int) -> Int { a + b }"
        ]
    }
}
```

The return type is `[DeclSyntax]` — an array of top-level or member declarations.

---

## `MemberMacro` entry point

```swift
public struct AutoInitMacro: MemberMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // declaration is the type the attribute is attached to
        let storedProperties = declaration.memberBlock.members.compactMap { item in
            item.decl.as(VariableDeclSyntax.self)
        }
        // Build and return initializer declarations
        return []
    }
}
```

`DeclGroupSyntax` is the common protocol for `StructDeclSyntax`, `ClassDeclSyntax`,
`EnumDeclSyntax`, and `ActorDeclSyntax`.

---

## `AccessorMacro` entry point

```swift
public struct LoggedMacro: AccessorMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        return [
            """
            get { _storage }
            """,
            """
            set { _storage = newValue; print("set") }
            """
        ]
    }
}
```

---

## `ExtensionMacro` entry point

```swift
public struct AutoEquatableMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        let equatableConformance: DeclSyntax =
            "extension \(type): Equatable { static func == (lhs: Self, rhs: Self) -> Bool { true } }"
        return [equatableConformance.cast(ExtensionDeclSyntax.self)]
    }
}
```

---

## `MacroExpansionContext` API

`MacroExpansionContext` is passed to every expansion entry point. Key members:

### Source locations

```swift
// Get the source location of a syntax node (for diagnostics):
let location: AbstractSourceLocation? = context.location(of: node)
// location?.file, location?.line, location?.column
```

### Unique name generation

Use `makeUniqueName(_:)` to generate names that are unique across all macro expansions
in the same compilation unit:

```swift
let uniqueName = context.makeUniqueName("storage")
// Returns a `TokenSyntax` with a compiler-generated unique identifier
```

This prevents naming collisions when the same macro is applied multiple times in one
file or when a peer macro and a member macro both emit declarations.

### Diagnostics

```swift
// Emit a diagnostic (error, warning, or note):
context.diagnose(Diagnostic(
    node: node,
    message: MyDiagnosticMessage(id: "missingArgument", message: "Expected one argument", severity: .error)
))
```

See `references/03-DiagnosticsEmission.md` for the full diagnostics API.

---

## String literal expansion shorthand

`ExprSyntax`, `DeclSyntax`, and `StmtSyntax` support string literal interpolation with
syntax nodes:

```swift
let name: TokenSyntax = "myVariable"
let expr: ExprSyntax = "let \(name) = 42"
```

String literals produce a typed syntax node when the result type is declared.
Embedded interpolations must be `SyntaxProtocol` values; use `\(literal: stringValue)`
to embed a Swift string literal value safely (it escapes special characters).

---

## Accessing macro arguments

Arguments arrive in `node.arguments` as a `LabeledExprListSyntax`:

```swift
// First positional argument:
let first: ExprSyntax? = node.arguments.first?.expression

// Named argument "name:":
let named: ExprSyntax? = node.arguments.first(where: { $0.label?.text == "name" })?.expression
```

For `@attached` macros, the attribute itself is `node: AttributeSyntax` and
`node.arguments` is optional (nil when the attribute has no argument list).

---

## Error signalling

Throw from the expansion entry point to report an unrecoverable error that should
prevent expansion. The compiler converts the thrown error to a diagnostic:

```swift
enum MyMacroError: Error, CustomStringConvertible {
    case missingArgument(String)
    var description: String {
        switch self {
        case .missingArgument(let label): return "Missing argument '\(label)'"
        }
    }
}

// Inside expansion:
throw MyMacroError.missingArgument("name")
```

Prefer `context.diagnose()` when you can continue partial expansion after the error.
Use `throw` only for errors where no useful expansion is possible.
