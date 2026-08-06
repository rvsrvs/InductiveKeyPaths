# Rewriters and Mutating Visitors

`SyntaxRewriter` provides a **depth-first tree transformation**. It walks the tree exactly
like `SyntaxVisitor` but returns a (possibly modified) node from each visit method, building
a new tree as it goes. Use it when replacing, inserting, or deleting nodes.

---

## `SyntaxRewriter` overview

`SyntaxRewriter` is an open class. Override the `visit(_:)` method for any node type you
want to transform. The base implementation recurses into children and returns the node
unchanged.

```swift
import SwiftSyntax

final class AsyncMarker: SyntaxRewriter {
    /// Adds `async` to every function that already has `throws`.
    override func visit(_ node: FunctionDeclSyntax) -> DeclSyntax {
        guard node.signature.effectSpecifiers?.throwsClause != nil else {
            return DeclSyntax(node)  // no throws → no change; must still call super logic
        }
        let newSpecifiers = node.signature.effectSpecifiers.map { specs in
            specs.with(\.asyncSpecifier, .keyword(.async))
        }
        let newNode = node.with(\.signature,
            node.signature.with(\.effectSpecifiers, newSpecifiers))
        return DeclSyntax(newNode)
    }
}

let rewriter = AsyncMarker()
let newTree = rewriter.visit(tree)
print(newTree.description)
```

---

## Key difference from `SyntaxVisitor`

| Aspect | `SyntaxVisitor` | `SyntaxRewriter` |
|---|---|---|
| Purpose | Read-only analysis | Tree transformation |
| Return type | `.visitChildren` / `.skipChildren` | Modified (or original) node |
| Builds new tree | No | Yes — always returns a copy |
| Mutates original | Never | Never — creates a new tree |
| `super` call needed | Not usually | **Yes** — `super.visit(node)` recurses into children |

---

## Calling `super.visit` (mandatory for non-leaf nodes)

To also visit children when transforming a parent node, call super
to recurse:

```swift
override func visit(_ node: StructDeclSyntax) -> DeclSyntax {
    // First let super recurse into children (transforms nested structs, funcs, etc.):
    let transformed = super.visit(node)

    // Now apply the struct-level transformation to the already-recursed result:
    let result = transformed.as(StructDeclSyntax.self)!
        .with(\.name, TokenSyntax.identifier("Renamed_\(node.name.text)"))
    return DeclSyntax(result)
}
```

Omitting `super.visit` silently **prunes** the subtree — child nodes are returned
unmodified and no nested visit hooks fire.

---

## Building replacement nodes

SwiftSyntax generates a `with(\.keyPath, newValue)` mutating method on every node type.
Use these to produce modified copies:

```swift
// Replace the return type of a function:
let newReturnClause = ReturnClauseSyntax(
    arrow: .arrowToken(trailingTrivia: .space),
    type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Void")))
)
let newSignature = funcDecl.signature.with(\.returnClause, newReturnClause)
let newDecl = funcDecl.with(\.signature, newSignature)
```

---

## Node construction factories

Prefer the named static factories and keyword constructors over raw memberwise inits:

```swift
// Tokens:
TokenSyntax.keyword(.async)
TokenSyntax.identifier("MyType", trailingTrivia: .space)
TokenSyntax.leftBraceToken(leadingTrivia: .space)

// Nodes:
let voidType = IdentifierTypeSyntax(name: .identifier("Void"))
let typeAnnotation = TypeAnnotationSyntax(
    colon: .colonToken(trailingTrivia: .space),
    type: TypeSyntax(voidType)
)
```

> **API stability note:** factory method signatures change between major swift-syntax
> releases. Verify against `.build/checkouts/swift-syntax/Sources/SwiftSyntax/` before
> writing node constructors.

---

## Inserting and deleting list elements

`SyntaxCollection` types expose `appending(_:)`, `prepending(_:)`, and index-based
insertion:

```swift
// Append a new parameter to a parameter list:
let newParam = FunctionParameterSyntax(
    firstName: .identifier("extra"),
    colon: .colonToken(trailingTrivia: .space),
    type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Int")))
)
let newParams = funcDecl.signature.parameterClause.parameters.appending(newParam)
```

Remove an element by rebuilding the collection without it:

```swift
let filtered = FunctionParameterListSyntax(
    funcDecl.signature.parameterClause.parameters.filter { param in
        param.firstName.text != "deprecated"
    }
)
```

---

## Trivia on replacement nodes

When replacing a node, the replacement **does not automatically inherit the original's
trivia**. Transfer it manually:

```swift
let replacement = newNode
    .with(\.leadingTrivia, original.leadingTrivia)
    .with(\.trailingTrivia, original.trailingTrivia)
```

Failing to carry trivia is the most common cause of formatting regressions in rewritten
source — the output loses indentation and inter-token whitespace.

See [04-TriviaAndFormatting.md](04-TriviaAndFormatting.md) for full trivia handling guidance.
