# Visitors and Walkers

`SyntaxVisitor` provides a **read-only depth-first traversal** of the syntax tree. Use it
when collecting information from a source file without modifying it.

---

## `SyntaxVisitor` overview

`SyntaxVisitor` is an open class. Subclass it and override the `visit(_:)` / `visitPost(_:)`
methods for the node types you care about. The base class handles recursion automatically.

```swift
import SwiftSyntax

final class FunctionNameCollector: SyntaxVisitor {
    var names: [String] = []

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        names.append(node.name.text)
        return .visitChildren  // recurse into the function body
    }
}

let collector = FunctionNameCollector(viewMode: .sourceAccurate)
collector.walk(tree)
print(collector.names)
```

---

## `viewMode` parameter

The `viewMode` argument passed to `SyntaxVisitor(viewMode:)` controls which nodes the
visitor sees:

| `viewMode` | Sees |
|---|---|
| `.sourceAccurate` | Only nodes present in the original source |
| `.fixedUp` | Also includes synthesized / missing nodes inserted by the parser |

Use `.sourceAccurate` (the default for most analysis tasks) unless you are working with
error-recovery or need to handle `MissingTokenSyntax` nodes.

---

## Visit entry and exit hooks

For every concrete node type `FooSyntax`, the visitor provides two hooks:

| Method | Called | Return value |
|---|---|---|
| `visit(_: FooSyntax)` | When the walker **enters** the node | `.visitChildren` or `.skipChildren` |
| `visitPost(_: FooSyntax)` | After all children have been visited | `void` |

Return `.skipChildren` to prune the subtree — the visitor will not descend into that node's
children. This is the primary performance lever for large source files.

---

## Walking a tree

Call `walk(_:)` with any `SyntaxProtocol` value to start the traversal:

```swift
// Walk the full file:
collector.walk(tree)

// Walk only a subtree (e.g. a single function body):
collector.walk(funcDecl.body)
```

`walk(_:)` is a mutating method on `SyntaxVisitor` — stored properties accumulate results
across calls, so a single visitor instance can walk multiple subtrees and merge results.

---

## Collecting across siblings

`SyntaxVisitor` visits siblings in source order. To correlate a parent and its
children, override `visit(_:)` on the **parent** node and read children from `node`:

```swift
override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
    // Access all stored properties without a nested visitor:
    for member in node.memberBlock.members {
        if let varDecl = member.decl.as(VariableDeclSyntax.self) {
            // process varDecl
        }
    }
    return .skipChildren  // already handled children manually
}
```

---

## Common pitfalls

- **Returning `.visitChildren` from `visitPost`:** `visitPost` has a `void` return type.
  Recursion is already complete by the time `visitPost` fires — use `visitPost` for cleanup
  and post-processing only.
- **Forgetting the `super` call on subclasses of subclasses:** if you have a visitor
  subclass that itself is subclassed, the intermediate class must forward unhandled visits
  to its parent, or the root recursion path breaks.
- **State mutation between files:** a single `SyntaxVisitor` instance retains all stored
  properties between `walk(_:)` calls. Reset or copy state before walking a second file if
  per-file isolation is required.

---

## Typed traversal helpers

SwiftSyntax provides `SyntaxSequence` (via `children(viewMode:)`) for lightweight
iteration without subclassing:

```swift
// Collect all identifiers in a node without a visitor subclass:
for token in tree.tokens(viewMode: .sourceAccurate) {
    if token.tokenKind == .identifier {
        print(token.text)
    }
}
```

`tokens(viewMode:)` returns a lazy sequence of all `TokenSyntax` leaves in source order —
useful for simple token-level searches.
