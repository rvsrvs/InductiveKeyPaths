# SwiftSyntax Code Generation

This chapter covers SwiftSyntax-based code generation principles and top-level function restrictions.

## Table of Contents

- [4.2.1 SwiftSyntax-Based Code Generation](#421-swiftsyntax-based-code-generation)
- [4.2.2 No Top-Level Functions in Macro Code](#422-no-top-level-functions-in-macro-code)
  - [4.4.1 Single-Argument Function Conversion](./03-SwiftSyntaxCodeGeneration/4.4.1-SingleArgumentFunctionConversion.md)
  - [4.4.2 Multi-Argument Function Conversion](./03-SwiftSyntaxCodeGeneration/4.4.2-MultiArgumentFunctionConversion.md)
  - [4.4.3 Zero-Argument Function Conversion](./03-SwiftSyntaxCodeGeneration/4.4.3-ZeroArgumentFunctionConversion.md)
  - [4.4.4 Complex Multi-Argument Example](./03-SwiftSyntaxCodeGeneration/4.4.4-ComplexMultiArgumentExample.md)
  - [4.4.5 Naming Conventions](./03-SwiftSyntaxCodeGeneration/4.4.5-NamingConventions.md)
  - [4.4.6 Rationale](./03-SwiftSyntaxCodeGeneration/4.4.6-Rationale.md)
  - [4.4.7 Static Builder Functions Are Prohibited](./03-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md)
  - [4.4.8 Extension Placement Requirements](./03-SwiftSyntaxCodeGeneration/4.4.8-ExtensionPlacementRequirements.md)
- [4.3 SwiftSyntax Best Practices](./04-SwiftSyntaxBestPractices.md)

### 4.2.1 SwiftSyntax-Based Code Generation

All macro expansions MUST generate code using SwiftSyntax AST types. String interpolation for generating Swift code is
**PROHIBITED**.

**IMPORTANT CLARIFICATION:** This restriction applies to the OUTPUT generation (constructing the Swift code to be
emitted), NOT to internal implementation details. Using strings internally (e.g., extracting type names from syntax
nodes, string manipulation) is perfectly acceptable once the compiler has validated the input at the macro call site.

❌ **PROHIBITED:**

```swift
private static func expansion(
    of node: AttributeSyntax,
    providingMembersOf _: some DeclGroupSyntax
) throws -> [DeclSyntax] {
    let (count, elementType) = try dimensionAndType(
        type: "HomogeneousTupleStorage",
        fromAttributeArguments: node.arguments
    )
    let naturalHomogeneousType = naturalHomogeneous(count: count)

    // String interpolation is NOT ALLOWED
    return ["""
    public typealias Element = \(raw: elementType)
    public typealias Storage = \(naturalHomogeneousType)

    public var storage: Storage

    public init(_ storage: Storage) {
        self.storage = storage
    }
    """]
}
```

✅ **ALLOWED:**

```swift
private static func expansion(
    of node: AttributeSyntax,
    providingMembersOf _: some DeclGroupSyntax
) throws -> [DeclSyntax] {
    let (count, elementTypeSyntax) = try dimensionAndType(
        type: "HomogeneousTupleStorage",
        fromAttributeArguments: node.arguments
    )
    let naturalHomogeneousType = naturalHomogeneous(count: count)

    // Build using SwiftSyntax AST types
    let elementTypeAlias = TypeAliasDeclSyntax(
        name: .identifier("Element"),
        initializer: TypeInitializerClauseSyntax(
            value: elementTypeSyntax
        )
    )

    let storageTypeAlias = TypeAliasDeclSyntax(
        name: .identifier("Storage"),
        initializer: TypeInitializerClauseSyntax(
            value: naturalHomogeneousType
        )
    )

    let storageVar = VariableDeclSyntax(
        modifiers: [DeclModifierSyntax(name: .keyword(.public))],
        bindingSpecifier: .keyword(.var),
        bindings: PatternBindingListSyntax {
            PatternBindingSyntax(
                pattern: IdentifierPatternSyntax(identifier: .identifier("storage")),
                typeAnnotation: TypeAnnotationSyntax(
                    type: IdentifierTypeSyntax(name: .identifier("Storage"))
                )
            )
        }
    )

    let initDecl = InitializerDeclSyntax(
        modifiers: [DeclModifierSyntax(name: .keyword(.public))],
        signature: FunctionSignatureSyntax(
            parameterClause: FunctionParameterClauseSyntax(
                parameters: FunctionParameterListSyntax {
                    FunctionParameterSyntax(
                        firstName: .wildcardToken(),
                        secondName: .identifier("storage"),
                        type: IdentifierTypeSyntax(name: .identifier("Storage"))
                    )
                }
            )
        ),
        body: CodeBlockSyntax(
            statements: CodeBlockItemListSyntax {
                CodeBlockItemSyntax(
                    item: .expr(
                        ExprSyntax(
                            SequenceExprSyntax(
                                elements: ExprListSyntax {
                                    MemberAccessExprSyntax(
                                        base: DeclReferenceExprSyntax(baseName: .keyword(.self)),
                                        name: .identifier("storage")
                                    )
                                    AssignmentExprSyntax()
                                    DeclReferenceExprSyntax(baseName: .identifier("storage"))
                                }
                            )
                        )
                    )
                )
            }
        )
    )

    return [
        DeclSyntax(elementTypeAlias),
        DeclSyntax(storageTypeAlias),
        DeclSyntax(storageVar),
        DeclSyntax(initDecl)
    ]
}
```

✅ **ALSO ALLOWED (Internal String Usage):**

```swift
// Using strings internally for processing is fine
var optionalTypeParameter: TypeSyntax? {
    guard let unlabeledArg = first(where: { $0.label == nil })?.expression else {
        return nil
    }

    if let memberAccess = unlabeledArg.as(MemberAccessExprSyntax.self),
       memberAccess.declName.baseName.text == "self",
       let base = memberAccess.base
    {
        // Extract string representation for processing
        let typeString = base.trimmedDescription

        // Use string to create TypeSyntax (not generating code, just parsing input)
        return TypeSyntax(stringLiteral: typeString)
    }

    return nil
}
```

**Key Principle:** The compiler must validate types at the macro call site. Once validated, internal string processing
is acceptable. The prohibition is against using string interpolation to generate the OUTPUT code (the
declarations/expressions returned by the macro).

**Historical Note:** Early versions of the codebase violated this by using string interpolation to generate code (e.g.,
`return [""" public typealias Element = \(raw: elementType) """]`). This was successfully refactored in the Storage
Refactoring Plan. See Appendix B for details.

### 4.2.2 No Top-Level Functions in Macro Code

**CRITICAL:** Never generate top-level helper functions when working with SwiftSyntax in macro implementations. In
addition, static builder functions are strictly prohibited in all targets.

All helper functions MUST be converted to one of these patterns by argument count:

| Function Type | Required Pattern | Section |
|---|---|---|
| Single-argument | Computed property on argument type | §4.4.1 |
| Multi-argument | Initializer on return type | §4.4.2 |
| Zero-argument | Static computed property on return type | §4.4.3 |

**NEVER use builder structs or static methods** — always use initializers on return types for multi-argument functions.

#### 4.4.1 Single-Argument Function Conversion

Detailed guidance moved to
[Chapter 4.4.1 Single-Argument Function Conversion](./03-SwiftSyntaxCodeGeneration/4.4.1-SingleArgumentFunctionConversion.md).

#### 4.4.2 Multi-Argument Function Conversion

Detailed guidance moved to
[Chapter 4.4.2 Multi-Argument Function Conversion](./03-SwiftSyntaxCodeGeneration/4.4.2-MultiArgumentFunctionConversion.md).

#### 4.4.3 Zero-Argument Function Conversion

Detailed guidance moved to
[Chapter 4.4.3 Zero-Argument Function Conversion](./03-SwiftSyntaxCodeGeneration/4.4.3-ZeroArgumentFunctionConversion.md).

#### 4.4.4 Complex Multi-Argument Example

Detailed guidance moved to
[Chapter 4.4.4 Complex Multi-Argument Example](./03-SwiftSyntaxCodeGeneration/4.4.4-ComplexMultiArgumentExample.md).

#### 4.4.5 Naming Conventions

Detailed guidance moved to
[Chapter 4.4.5 Naming Conventions](./03-SwiftSyntaxCodeGeneration/4.4.5-NamingConventions.md).

#### 4.4.6 Rationale

Detailed guidance moved to [Chapter 4.4.6 Rationale](./03-SwiftSyntaxCodeGeneration/4.4.6-Rationale.md).

#### 4.4.7 Static Builder Functions Are Prohibited

Detailed guidance moved to
[Chapter 4.4.7 Static Builder Functions Are Prohibited](./03-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md).

#### 4.4.8 Extension Placement Requirements

Detailed guidance moved to
[Chapter 4.4.8 Extension Placement Requirements](./03-SwiftSyntaxCodeGeneration/4.4.8-ExtensionPlacementRequirements.md).

SwiftSyntax best practices continue in [04-SwiftSyntaxBestPractices.md](./04-SwiftSyntaxBestPractices.md).
