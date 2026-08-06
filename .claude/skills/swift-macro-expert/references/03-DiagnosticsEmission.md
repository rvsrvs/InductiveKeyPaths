# Diagnostics Emission

Swift macros emit errors, warnings, and notes through the `MacroExpansionContext`
passed to every expansion entry point. This is the only correct mechanism for
macro-originated diagnostics — never `fatalError`, never `preconditionFailure`,
never `print` to stderr.

---

## Core API

### `context.diagnose(_:)`

```swift
context.diagnose(Diagnostic(
    node: node,          // The syntax node to attach the diagnostic to
    message: myMessage   // A value conforming to DiagnosticMessage
))
```

`Diagnostic` is defined in `SwiftDiagnostics`. `MacroExpansionContext.diagnose(_:)` is
the bridge that routes it to the Swift compiler's diagnostic engine.

---

## `DiagnosticMessage` protocol

Implement `DiagnosticMessage` to define a reusable diagnostic:

```swift
import SwiftDiagnostics

struct MyMacroDiagnostic: DiagnosticMessage {
    let message: String
    let diagnosticID: MessageID
    let severity: DiagnosticSeverity

    // Convenience factory:
    static func missingArgument(_ label: String) -> Self {
        Self(
            message: "Macro requires argument '\(label)'",
            diagnosticID: MessageID(domain: "MyMacro", id: "missingArgument"),
            severity: .error
        )
    }

    static func deprecatedUsage(_ detail: String) -> Self {
        Self(
            message: "Deprecated: \(detail)",
            diagnosticID: MessageID(domain: "MyMacro", id: "deprecatedUsage"),
            severity: .warning
        )
    }
}
```

### Severity levels

| `DiagnosticSeverity` | Compiler effect |
|---|---|
| `.error` | Prevents compilation; macro expansion fails |
| `.warning` | Compilation succeeds; diagnostic shown in Xcode |
| `.note` | Informational; attached to a prior error or warning |

---

## Attaching diagnostics to specific nodes

Pass the most specific syntax node that the diagnostic applies to — this places the
red underline in Xcode precisely where the problem is:

```swift
// Diagnose on the full macro call:
context.diagnose(Diagnostic(node: node, message: message))

// Diagnose on a specific argument:
if let arg = node.arguments.first?.expression {
    context.diagnose(Diagnostic(node: arg, message: argumentMessage))
}

// Diagnose on the attribute node (for attached macros):
context.diagnose(Diagnostic(node: attributeNode, message: attachedMessage))
```

---

## Fix-its

A `FixIt` proposes an edit the user can apply in Xcode with one click.

```swift
import SwiftDiagnostics

let fixit = FixIt(
    message: SimpleFixItMessage("Add missing argument"),
    changes: [
        .replace(
            oldNode: Syntax(existingArg),
            newNode: Syntax(correctedArg)
        )
    ]
)

context.diagnose(Diagnostic(
    node: node,
    message: MyMacroDiagnostic.missingArgument("name"),
    fixIts: [fixit]
))
```

`FixIt.Change.replace(oldNode:newNode:)` replaces one syntax node with another. Use
`SwiftSyntax` node factories or string-literal initialisation to construct `newNode`.

---

## Notes attached to a primary diagnostic

A `note` (`DiagnosticSeverity.note`) carries additional context for a prior error or
warning. Attach notes through the `notes` parameter of `Diagnostic`:

```swift
context.diagnose(Diagnostic(
    node: node,
    message: MyMacroDiagnostic.wrongType("Int"),
    notes: [
        Note(node: Syntax(declarationNode), message: NoteMessage("Declared here"))
    ]
))
```

`Note` wraps a node and a `NoteMessage` (a `DiagnosticMessage` with `.note` severity).

---

## Throwing vs. diagnosing

| Approach | When to use |
|---|---|
| `context.diagnose()` + return partial expansion | The macro can still emit something useful despite the problem |
| `throw` from `expansion(of:in:)` | The error is so severe that no useful expansion is possible |

Prefer `context.diagnose()` for user-facing input validation errors. Reserve `throw`
for internal invariant violations that indicate a bug in the macro itself.

When you `throw`, the compiler wraps the thrown error's `description` in a compiler
error diagnostic. The node placement of this auto-generated diagnostic is less
precise than a manually constructed `Diagnostic` — one more reason to prefer
`context.diagnose()` for predictable output.

---

## `MacroExpansionContext` relationship

`MacroExpansionContext` is the context object passed to every expansion entry point.
Its `diagnose(_:)` method is the primary API used in this reference. The context also
provides:

- `makeUniqueName(_:)` — generate unique identifier tokens (see
  `references/02-ExpansionEntryPoints.md`)
- `location(of:)` — source location for a node (useful for injecting `#file`/`#line`
  equivalents into generated code)

---

## Testing diagnostics with MacroTesting

Use `assertMacroExpansion(...)` from the MacroTesting library to verify both the
expanded source and any emitted diagnostics:

```swift
assertMacroExpansion(
    """
    #stringify()
    """,
    expandedSource: "",
    diagnostics: [
        DiagnosticSpec(message: "Macro requires argument 'name'", line: 1, column: 1)
    ],
    macros: testMacros
)
```

`DiagnosticSpec` matches on message text, line, and column. Include diagnostic
assertions for every error and warning path in the macro — not just the happy path.
