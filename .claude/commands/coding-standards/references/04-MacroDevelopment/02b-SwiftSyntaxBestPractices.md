# SwiftSyntax Best Practices

This chapter covers SwiftSyntax best practices and common patterns for macro code generation.

## 4.3.1 SwiftSyntax Best Practices and Common Patterns

This section documents practical patterns and techniques learned from converting string-based macro expansions to
SwiftSyntax AST construction. These patterns address common challenges and API quirks.

### 4.5.1 Type Wrapping Requirements

**CRITICAL:** SwiftSyntax type hierarchy requires explicit wrapping for type compatibility.

**Issue:**

```swift
// Compiler error: Type mismatch
let param = FunctionParameterSyntax(
    type: IdentifierTypeSyntax(name: .identifier("Int"))  // Wrong!
)
```

**Solution:**

```swift
// Correct: Wrap in TypeSyntax
let param = FunctionParameterSyntax(
    type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Int")))
)

// Also applies to ExprSyntax
let expr = CodeBlockItemSyntax(
    item: .expr(ExprSyntax(IntegerLiteralExprSyntax(literal: .integerLiteral("42"))))
)
```

**Pattern:** When assigning to properties expecting `TypeSyntax` or `ExprSyntax`, wrap concrete syntax types explicitly.

**Nil-Coalescing with Type Wrapping:**

```swift
// Correct: Both sides must have same type
let type: TypeSyntax = optionalType ?? TypeSyntax(IdentifierTypeSyntax(name: .identifier("Unknown")))

// Wrong: Type mismatch
let type = optionalType ?? IdentifierTypeSyntax(name: .identifier("Unknown"))  // Error!
```

#### 4.5.2 Extracting Types from Generic Arguments

`GenericArgumentSyntax.Argument` is an enum, not a direct type. Pattern matching is required.

❌ **WRONG:**

```swift
let genericType = genericArg.as(GenericArgumentSyntax.self)?.argument
// genericType is GenericArgumentSyntax.Argument? enum, not TypeSyntax!
```

✅ **CORRECT:**

```swift
let typeSyntax: TypeSyntax? = if case let .type(argType)? = genericArg.as(GenericArgumentSyntax.self)?.argument {
    argType
} else {
    nil
}

// Or traditional if-let:
let typeSyntax: TypeSyntax?
if case let .type(argType)? = genericArg.as(GenericArgumentSyntax.self)?.argument {
    typeSyntax = argType
} else {
    typeSyntax = nil
}
```

**Pattern:** Always pattern-match on `.type(TypeSyntax)` case when extracting types from
`GenericArgumentSyntax.Argument`.

#### 4.5.3 Common SwiftSyntax Patterns

**Function Call with `.init()` Pattern:**

```swift
let initCall = FunctionCallExprSyntax(
    calledExpression: MemberAccessExprSyntax(
        name: .identifier("init")
    ),
    leftParen: .leftParenToken(),
    arguments: LabeledExprListSyntax { /* arguments */ },
    rightParen: .rightParenToken()
)
// Generates: .init(...)
```

**Implicit Member Access (`.zero`, `.empty`, etc.):**

```swift
let zeroExpr = MemberAccessExprSyntax(
    name: .identifier("zero")
)
// Generates: .zero (no base expression needed)
```

**Binary Operators:**

```swift
let operatorFunc = FunctionDeclSyntax(
    name: .binaryOperator("⨁"),  // Custom operator
    signature: /* ... */
)
// Generates: func ⨁(_ lhs: ..., _ rhs: ...) -> ...
```

**@Sendable Function Type Attributes:**

```swift
let sendableFuncType = AttributedTypeSyntax(
    specifiers: TypeSpecifierListSyntax([]),  // Required, can be empty
    attributes: AttributeListSyntax {
        AttributeSyntax(
            atSign: .atSignToken(),
            attributeName: IdentifierTypeSyntax(name: .identifier("Sendable"))
        )
    },
    baseType: FunctionTypeSyntax(/* ... */)
)
// Generates: @Sendable (Args) -> ReturnType
```

#### 4.5.4 API Deprecation Awareness

Stay current with SwiftSyntax API changes to avoid deprecation warnings.

**Deprecated (Swift 5.10/6.0):**

```swift
❌ AttributedTypeSyntax(
    attributes: attributeList,
    baseType: functionType
)
```

**Current (Swift 6.0+):**

```swift
✅ AttributedTypeSyntax(
    specifiers: TypeSpecifierListSyntax([]),  // New required parameter
    attributes: attributeList,
    baseType: functionType
)
```

**Best Practice:** When SwiftSyntax updates generate deprecation warnings, update immediately. Deprecated APIs are
removed quickly.

#### 4.5.5 Custom Initializers for Protocol Conformance

When protocol requirements demand specific parameter names or structure, create custom initializers rather than using
helpers.

**Example:**

```swift
// Protocol requires init(simdStorage:) with explicit label
extension InitializerDeclSyntax {
    // Don't use generic helper - create protocol-specific initializer
    init(forSIMDProtocol storageType: TypeSyntax) {
        self.init(
            signature: FunctionSignatureSyntax(
                parameterClause: FunctionParameterClauseSyntax(
                    parameters: FunctionParameterListSyntax {
                        FunctionParameterSyntax(
                            firstName: .identifier("simdStorage"),  // Explicit label required
                            type: storageType
                        )
                    }
                )
            ),
            body: CodeBlockSyntax(/* ... */)
        )
    }
}
```

## 4.3.2 Testing and Quick Reference

### 4.5.6 Testing AST-Generated Code

AST-based generation produces different whitespace than string interpolation.

**Key Principles:**

1. **Test semantic correctness, not formatting:**

   ```swift
   // Good: Test functionality
   XCTAssertEqual(generatedStruct.name, "Vector3D")
   XCTAssertEqual(generatedStruct.members.count, 3)

   // Avoid: Exact whitespace matching
   // XCTAssertEqual(generatedCode, "struct Vector3D {\n    var x: Double\n}")
   ```

2. **Expect formatting differences:**

   - AST may add/remove blank lines
   - Indentation may differ
   - Trailing commas may be present/absent

3. **Use MacroTesting for macro expansion tests:**

   ```swift
   assertMacro(["MyMacro": MyMacro.self]) {
       "@MyMacro struct Foo { }"
   } expansion: {
       // Expected expansion - MacroTesting handles formatting
   }
   ```

4. **Update test expectations when refactoring:**

   - After converting to AST, re-run tests
   - Update expected outputs to match AST formatting
   - Document formatting differences in test comments

### 4.5.7 Quick Reference: Common Type Wrapping

| Context | Requires Wrapping | Example |
| ------------------------- | ----------------- | -------------------------------------------------------- |
| Function parameter types | Yes | `type: TypeSyntax(IdentifierTypeSyntax(...))` |
| Variable type annotations | Yes | `type: TypeSyntax(TupleTypeSyntax(...))` |
| Return clause types | Yes | `type: TypeSyntax(ArrayTypeSyntax(...))` |
| Generic argument types | Usually No\* | Direct from pattern matching |
| Expression items | Yes | `item: .expr(ExprSyntax(IntegerLiteralExprSyntax(...)))` |

\*Generic arguments extracted via pattern matching are already `TypeSyntax`.

### 4.6 Whitespace Standards for Macro-Generated Code
