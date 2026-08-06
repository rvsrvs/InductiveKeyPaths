# SwiftSyntax Expert — References

Topic files covering the SwiftSyntax public API. Read the file that matches your task.

## Files in this directory

| File | Contents |
|---|---|
| [01-SyntaxTreeFundamentals.md](01-SyntaxTreeFundamentals.md) | Node type hierarchy, `Syntax` protocol, tokens vs nodes, collection types |
| [02-VisitorsAndWalkers.md](02-VisitorsAndWalkers.md) | `SyntaxVisitor`, `walk(_:)`, visit entry/exit hooks, collection traversal |
| [03-RewritersAndMutatingVisitors.md](03-RewritersAndMutatingVisitors.md) | `SyntaxRewriter`, node replacement, building replacement subtrees |
| [04-TriviaAndFormatting.md](04-TriviaAndFormatting.md) | Leading/trailing trivia, preserving whitespace and comments, `SwiftFormat` integration |

## Choosing the right reference

- **Exploring the AST** (what nodes exist, how they relate) → `01-SyntaxTreeFundamentals.md`
- **Collecting information** from a source file without modifying it → `02-VisitorsAndWalkers.md`
- **Transforming** a source file (rename, insert, delete, wrap) → `03-RewritersAndMutatingVisitors.md`
- **Whitespace or comment concerns** (formatting, preserving indentation) → `04-TriviaAndFormatting.md`

## API verification reminder

SwiftSyntax property names change between major releases. Always verify against the
checked-out source in `.build/checkouts/swift-syntax/` rather than relying on
training data.
