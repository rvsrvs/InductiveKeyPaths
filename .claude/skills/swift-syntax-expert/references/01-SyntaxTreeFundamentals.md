# Syntax Tree Fundamentals

SwiftSyntax represents a Swift source file as an immutable, lossless, value-typed tree.
Every character of the original source — including whitespace and comments (trivia) — is
captured in the tree, so printing the root node reproduces the original file exactly.

---

## The `Syntax` protocol family

All syntax nodes conform to the `SyntaxProtocol` protocol. The two root branches are:

| Branch | Examples | Role |
|---|---|---|
| **Tokens** (`TokenSyntax`) | identifiers, keywords, punctuation | Leaf nodes; carry trivia |
| **Syntax nodes** | `FunctionDeclSyntax`, `ExprSyntax`, `TypeSyntax` | Interior nodes; hold children |

`Syntax` (the type-erased form) can hold any `SyntaxProtocol` value. Use `Syntax` when
working generically across node kinds; use the typed subclass when you need a specific API.

---

## Node naming convention

Generated node types follow a predictable naming pattern:

```text
<Concept><Role>Syntax
```

Examples:

- `FunctionDeclSyntax` — a `func` declaration
- `FunctionParameterSyntax` — one parameter in a function signature
- `FunctionCallExprSyntax` — a call-expression `f(x:)`
- `ThrowsClauseSyntax` — the `throws` / `throws(E)` clause on a function
- `CodeBlockSyntax` — a `{ ... }` block
- `ExprSyntax` — type-erased expression

---

## Collections: `*ListSyntax` types

Many nodes hold ordered children through a `*ListSyntax` collection. Collections conform
to `SyntaxCollection` and `BidirectionalCollection`:

```swift
// Iterating parameters of a function declaration:
for param in funcDecl.signature.parameterClause.parameters {
    // param: FunctionParameterSyntax
}
```

Common collections:

| Type | Elements |
|---|---|
| `FunctionParameterListSyntax` | `FunctionParameterSyntax` |
| `CodeBlockItemListSyntax` | `CodeBlockItemSyntax` (statements) |
| `MemberBlockItemListSyntax` | `MemberBlockItemSyntax` (type body members) |
| `AttributeListSyntax` | `AttributeSyntax` / `IfConfigDeclSyntax` |

---

## Accessing children

Each typed node exposes its children as named properties. The properties are
**value-typed and optional where the child is optional in the grammar**:

```swift
// Required child:
let name: TokenSyntax = funcDecl.name

// Optional child (nil when absent from source):
let throwsClause: ThrowsClauseSyntax? = funcDecl.signature.effectSpecifiers?.throwsClause
```

> **API stability note:** property names change between major swift-syntax releases.
> Always verify against `.build/checkouts/swift-syntax/` for the toolchain in use.
> Example: `ThrowsClauseSyntax.type` (603+) vs earlier spellings.

---

## The `SourceFileSyntax` root

A parsed file is always a `SourceFileSyntax`:

```swift
import SwiftSyntax
import SwiftParser

let source = """
func greet(_ name: String) -> String { "Hello, \\(name)" }
"""

let tree = Parser.parse(source: source)
// tree: SourceFileSyntax
// tree.statements: CodeBlockItemListSyntax
```

Use `Parser.parse(source:)` (from `SwiftParser`) to obtain the root. The parser
never throws; all errors are represented as `MissingTokenSyntax` / `UnexpectedNodesSyntax`
nodes in the tree.

---

## Parent / child navigation

Every node carries a reference to its parent (optional — root has no parent):

```swift
let parent: Syntax? = node.parent
let root: Syntax = node.root
```

Navigate up the tree with `.parent` or with typed casts:

```swift
if let funcDecl = node.parent?.as(FunctionDeclSyntax.self) { ... }
```

---

## Printing and source reconstruction

Any `SyntaxProtocol` node can be printed back to source:

```swift
// Exact source reproduction (with trivia):
print(tree.description)

// Structured debug dump (node kinds, trivia counts):
tree.debugDescription
```

Because trivia is stored per-token, `description` always reproduces the original source
character-for-character when called on the root.
