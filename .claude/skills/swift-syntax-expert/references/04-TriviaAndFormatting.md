# Trivia and Formatting

SwiftSyntax is a **lossless** representation: every whitespace character and comment in the
original source is stored as *trivia* attached to tokens. Understanding trivia is essential
for writing transformations that preserve formatting.

---

## What is trivia?

Trivia is the non-semantic content surrounding a token: spaces, newlines, tabs, line
comments (`// ...`), block comments (`/* ... */`), and documentation comments (`/// ...`).

Every `TokenSyntax` carries:

- **Leading trivia:** the whitespace and comments that appear *before* the token.
- **Trailing trivia:** the whitespace that appears *after* the token (typically a single space
  or nothing; longer comments usually appear as the next token's leading trivia).

```text
Source:  "    func greet() { }\n"
         ↑                     ↑
Token:   `func`                `}`
Leading: 4 spaces              space
Trailing: space                newline
```

---

## `Trivia` type

`Trivia` is a value type containing an array of `TriviaPiece`:

```swift
public enum TriviaPiece {
    case spaces(Int)
    case tabs(Int)
    case newlines(Int)
    case lineComment(String)       // "// text"
    case blockComment(String)      // "/* text */"
    case docLineComment(String)    // "/// text"
    case docBlockComment(String)   // "/** text */"
    case backslashes(Int)
    case formfeeds(Int)
}
```

Combine pieces with `+`:

```swift
let indented: Trivia = .newlines(1) + .spaces(4)
let withComment: Trivia = .lineComment("// generated") + .newlines(1) + .spaces(4)
```

---

## Reading trivia from tokens

```swift
let token: TokenSyntax = funcDecl.funcKeyword
let leading: Trivia = token.leadingTrivia
let trailing: Trivia = token.trailingTrivia

// Check indentation depth:
let indentDepth = leading.reduce(0) { acc, piece in
    if case .spaces(let n) = piece { return acc + n }
    return acc
}
```

---

## Writing trivia on new tokens

Specify trivia in the factory method or with `with(\.leadingTrivia, ...)`:

```swift
// A keyword with leading newline + 4-space indent:
let asyncToken = TokenSyntax.keyword(.async,
    leadingTrivia: .newlines(1) + .spaces(4),
    trailingTrivia: .space)

// Or mutate an existing token:
let adjusted = token.with(\.leadingTrivia, .spaces(2))
```

---

## Preserving trivia in rewrites

The most common formatting regression: replacing a node without carrying its trivia.

**Wrong — trivia lost:**

```swift
let replacement = NewNodeSyntax(/* ... */)
// replacement has default (empty) trivia — original indentation gone
```

**Correct — trivia carried:**

```swift
let replacement = NewNodeSyntax(/* ... */)
    .with(\.leadingTrivia, original.leadingTrivia)
    .with(\.trailingTrivia, original.trailingTrivia)
```

For token replacements inside a node, also propagate the token-level trivia:

```swift
let newName = TokenSyntax.identifier("renamed",
    leadingTrivia: original.name.leadingTrivia,
    trailingTrivia: original.name.trailingTrivia)
let newNode = original.with(\.name, newName)
```

---

## Comments and documentation

Doc-line comments (`/// ...`) live as `TriviaPiece.docLineComment(_:)` in the **leading
trivia** of the declaration's first token. When synthesising a new declaration with a doc
comment, prepend the comment pieces to the leading trivia:

```swift
let docComment: Trivia = [
    .docLineComment("/// Returns the count of elements."),
    .newlines(1),
    .spaces(4),
]
let funcWithDoc = funcDecl.with(
    \.funcKeyword,
    funcDecl.funcKeyword.with(\.leadingTrivia, docComment + funcDecl.funcKeyword.leadingTrivia)
)
```

---

## `SwiftFormat` integration

For large-scale transformations where manually preserving every trivia piece is impractical,
run the output through `SwiftFormat` after rewriting:

```bash
swiftformat --swiftversion 6.0 path/to/output.swift
```

This is the recommended approach for macro-generated code, where the exact trivia of the
generated output does not need to match the caller's style. For source-to-source refactors
(where the user's comments must be preserved), always carry trivia manually.

---

## Trivia and `description`

`node.description` reproduces source exactly, including all trivia. Use it to round-trip
check a rewrite:

```swift
let rewritten = rewriter.visit(original)
// If trivia was correctly preserved, the only differences between
// original.description and rewritten.description are intentional.
```

A quick diff of `original.description` vs `rewritten.description` after a rewrite is the
fastest way to confirm that trivia handling is correct.
