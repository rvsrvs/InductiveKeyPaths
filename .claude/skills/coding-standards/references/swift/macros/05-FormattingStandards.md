# Formatting Standards

This chapter covers formatting standards for macro-generated code including whitespace, generated code formatting, and
trivia parameters.

## Table of Contents

- [4.4.1 Whitespace Standards for Macro-Generated Code](#441-whitespace-standards-for-macro-generated-code)
  - [4.6.1 Indentation Requirements](#461-indentation-requirements)
  - [4.6.2 Consistent Indentation Levels](#462-consistent-indentation-levels)
  - [4.6.3 Line Break and Spacing Patterns](#463-line-break-and-spacing-patterns)
  - [4.6.4 Migration from .tab to .spaces(n)](#464-migration-from-tab-to-spacesn)
  - [4.6.5 Rationale](#465-rationale)
  - [4.6.6 Enforcement](#466-enforcement)
- [4.7 Macro Limitations](#47-macro-limitations)
- [4.4.2 Generated Code Formatting Standards](#442-generated-code-formatting-standards)
  - [4.8.1 Function Declaration Formatting](#481-function-declaration-formatting)
  - [4.8.2 Static Property Formatting](#482-static-property-formatting)
  - [4.8.3 Initializer Formatting](#483-initializer-formatting)
  - [4.8.4 Generic Type Formatting](#484-generic-type-formatting)
  - [4.8.5 Trivia Usage Patterns](#485-trivia-usage-patterns)
  - [4.8.6 Conditional Formatting](#486-conditional-formatting)
  - [4.8.7 Enforcement](#487-enforcement)
  - [4.8.8 Rationale](#488-rationale)
  - [4.8.9 Migration Requirements](#489-migration-requirements)
- [4.4.3 Trivia Parameter Standards](#443-trivia-parameter-standards)
  - [4.4.3.1 Initializer Parameter Pattern](#4431-initializer-parameter-pattern)
  - [4.4.3.2 Discouraging .with() Usage](#4432-discouraging-with-usage)
  - [4.4.3.3 Default Value Guidelines](#4433-default-value-guidelines)
  - [4.4.3.4 Implementation Pattern](#4434-implementation-pattern)
  - [4.4.3.5 Scope of Application](#4435-scope-of-application)

### 4.4.1 Whitespace Standards for Macro-Generated Code

**CRITICAL:** All macro-generated code MUST use spaces for indentation and whitespace. The use of tabs (`.tab`) is
**PROHIBITED**.

#### 4.6.1 Indentation Requirements

**PROHIBITED:**

```swift
// Using .tab for indentation
GenericParameterSyntax(
    name: .identifier("F_\(index)", leadingTrivia: .tab),
    // ...
)

FunctionParameterSyntax(
    firstName: .wildcardToken(leadingTrivia: .tab),
    // ...
)
```

**REQUIRED:**

```swift
// Using .spaces(n) for indentation
GenericParameterSyntax(
    name: .identifier("F_\(index)", leadingTrivia: .spaces(4)),
    // ...
)

FunctionParameterSyntax(
    firstName: .wildcardToken(leadingTrivia: .spaces(4)),
    // ...
)
```

#### 4.6.2 Consistent Indentation Levels

Use consistent indentation levels throughout macro-generated code:

- **Level 1 (4 spaces):** Basic indentation for parameters, properties, and simple elements
- **Level 2 (8 spaces):** Nested elements within parameters or complex structures
- **Level 3 (12 spaces):** Deeply nested elements within complex generic structures

**Examples:**

```swift
// Level 1 indentation (4 spaces)
GenericParameterSyntax(
    name: .identifier("F_\(index)", leadingTrivia: .spaces(4)),
    colon: .colonToken(),
    inheritedType: TypeSyntax(/* ... */)
)

// Level 2 indentation (8 spaces)
FunctionParameterListSyntax {
    for (index, _) in nonVoidTypes {
        FunctionParameterSyntax(
            firstName: .wildcardToken(leadingTrivia: .spaces(8)),
            secondName: .identifier("F_\(index)"),
            type: TypeSyntax(/* ... */)
        )
    }
}

// Level 3 indentation (12 spaces)
GenericArgumentListSyntax {
    for (index, typeName) in genericArguments.enumerated() {
        GenericArgumentSyntax(
            argument: .type(TypeSyntax(IdentifierTypeSyntax(name: .identifier(
                typeName,
                leadingTrivia: .spaces(12)
            )))),
            trailingComma: /* ... */
        )
    }
}
```

#### 4.6.3 Line Break and Spacing Patterns

**REQUIRED patterns for consistent formatting:**

```swift
// Generic parameters with proper line breaks
GenericParameterClauseSyntax(
    leftAngle: .leftAngleToken(trailingTrivia: .newline),
    parameters: GenericParameterListSyntax {
        GenericParameterSyntax(
            name: .identifier("F_\(index)", leadingTrivia: .spaces(4)),
            // ...
            trailingComma: index < count - 1 ? .commaToken(trailingTrivia: .newline) : nil
        )
    },
    rightAngle: .rightAngleToken(leadingTrivia: .newline)
)

// Function parameters with proper spacing
FunctionParameterClauseSyntax(
    leftParen: .leftParenToken(leadingTrivia: [], trailingTrivia: .newline),
    parameters: FunctionParameterListSyntax {
        FunctionParameterSyntax(
            firstName: .wildcardToken(leadingTrivia: .spaces(4)),
            secondName: .identifier("param"),
            type: TypeSyntax(/* ... */),
            trailingComma: .commaToken(trailingTrivia: .newline)
        )
    },
    rightParen: .rightParenToken(leadingTrivia: .newline)
)
```

#### 4.6.4 Migration from .tab to .spaces(n)

**When refactoring existing code:**

1. **Replace all `.tab` usage** with appropriate `.spaces(n)` calls
2. **Maintain consistent indentation levels** based on nesting depth
3. **Preserve existing line break patterns** while updating indentation
4. **Test generated code formatting** to ensure readability

**Migration Example:**

```swift
// Before (PROHIBITED)
name: .identifier("F_\(index)", leadingTrivia: .tab)

// After (REQUIRED)
name: .identifier("F_\(index)", leadingTrivia: .spaces(4))
```

#### 4.6.5 Rationale

1. **Consistency:** Spaces provide consistent indentation across all editors and platforms
2. **Accessibility:** Spaces are more accessible for screen readers and assistive technologies
3. **Version Control:** Spaces avoid tab/space conflicts in version control systems
4. **Cross-Platform:** Spaces render identically across different operating systems and editors
5. **Industry Standard:** Most Swift codebases use spaces for indentation

#### 4.6.6 Enforcement

**Code Review Checklist:**

- [ ] No `.tab` usage in macro-generated code
- [ ] Consistent `.spaces(n)` usage with appropriate indentation levels
- [ ] Proper line break patterns maintained
- [ ] Generated code is readable and well-formatted

**Automated Checks:**

- SwiftLint rules can be configured to detect `.tab` usage
- CI/CD pipelines should verify whitespace compliance
- Macro expansion tests should validate output formatting

### 4.7 Macro Limitations

---

### 4.4.2 Generated Code Formatting Standards

**CRITICAL:** All macro-generated code MUST use consistent formatting patterns that enhance readability and
maintainability. This section defines specific formatting requirements for generated functions, initializers, and static
properties.

#### 4.8.1 Function Declaration Formatting

Generated functions MUST follow these formatting patterns:

**REQUIRED patterns for function declarations:**

```swift
// Generic parameters with proper line breaks and indentation
public func zip<
    F_0: DependentTypes<@Sendable (A) -> R_0>,
    F_1: DependentTypes<@Sendable (A) -> R_1>,
    F_2: DependentTypes<@Sendable (A) -> R_2>,
    A: Sendable,
    R_0,
    R_1,
    R_2
>(
    _ F_0: F_0,
    _ F_1: F_1,
    _ F_2: F_2
) -> Zip<F_0, F_1, F_2, A, R_0, R_1, R_2> {
    return .init()
}
```

**Implementation Requirements:**

- Generic parameters MUST be on separate lines with 4-space indentation
- Function parameters MUST be on separate lines with 4-space indentation
- Return type MUST be on separate lines when using generic types
- Function body MUST use simple `.init()` return pattern
- All tokens MUST use appropriate `leadingTrivia` and `trailingTrivia` for proper spacing

#### 4.8.2 Static Property Formatting

Generated static properties MUST follow these patterns:

**REQUIRED patterns for static properties:**

```swift
public static var value: @Sendable (A) -> (
    R_0,
    R_1,
    R_2
) {
    return run
}
```

**Implementation Requirements:**

- Return type tuples MUST be formatted with each type on separate lines
- Opening parenthesis MUST have `trailingTrivia: .newline`
- Each tuple element MUST have `leadingTrivia: .spaces(4)`
- Closing parenthesis MUST have `leadingTrivia: .newline`
- Function body MUST use simple `return` statement

#### 4.8.3 Initializer Formatting

Generated initializers MUST follow these patterns:

**REQUIRED patterns for initializers:**

```swift
public init(
    _ _0: F_0.Type = F_0.self,
    _ _1: F_1.Type = F_1.self,
    _ _2: F_2.Type = F_2.self
) {
}
```

**Implementation Requirements:**

- Parameters MUST be on separate lines with 4-space indentation
- Opening parenthesis MUST have `trailingTrivia: .newline`
- Each parameter MUST have `leadingTrivia: .spaces(4)`
- Closing parenthesis MUST have `leadingTrivia: .newline`
- Empty body MUST be on separate line

#### 4.8.4 Generic Type Formatting

Generated generic types MUST follow these patterns:

**REQUIRED patterns for generic types:**

```swift
public struct Zip<
    F_0: DependentTypes<@Sendable (A) -> R_0>,
    F_1: DependentTypes<@Sendable (A) -> R_1>,
    F_2: DependentTypes<@Sendable (A) -> R_2>,
    A: Sendable,
    R_0,
    R_1,
    R_2
>: DependentTypes, Sendable
```

**Implementation Requirements:**

- Generic parameters MUST be on separate lines with 4-space indentation
- Opening angle bracket MUST have `trailingTrivia: .newline`
- Each parameter MUST have `leadingTrivia: .spaces(4)`
- Closing angle bracket MUST have `leadingTrivia: .newline`
- Protocol conformances MUST be on separate line after closing angle bracket

#### 4.8.5 Trivia Usage Patterns

**CRITICAL:** All generated code MUST use consistent trivia patterns:

**Required Trivia Patterns:**

```swift
// Generic parameter clause formatting
leftAngle: .leftAngleToken(trailingTrivia: .newline)
rightAngle: .rightAngleToken(leadingTrivia: .newline)

// Function parameter clause formatting
leftParen: .leftParenToken(leadingTrivia: [], trailingTrivia: .newline)
rightParen: .rightParenToken(leadingTrivia: .newline)

// Parameter indentation
name: .identifier("F_\(index)", leadingTrivia: .spaces(4))
firstName: .wildcardToken(leadingTrivia: .spaces(4))

// Comma formatting
trailingComma: .commaToken(trailingTrivia: .newline)
trailingComma: .commaToken(trailingTrivia: .spaces(4))  // For inline parameters

// Generic argument formatting
leftAngle: .leftAngleToken(trailingTrivia: .newline)
rightAngle: .rightAngleToken(leadingTrivia: .newline)
```

#### 4.8.6 Conditional Formatting

**REQUIRED:** Generated code MUST adapt formatting based on content:

**For parameters with gaps in indices:**

```swift
// R_N parameters on same line when there are gaps
R_0, R_1, R_2  // Same line with spaces
```

**For parameters without gaps:**

```swift
// R_N parameters on separate lines
R_0,
R_1,
R_2
```

**Implementation Requirements:**

- Detect gaps in parameter indices using `hasGapsInIndices` logic
- Use `rParametersOnSameLine` parameter to control formatting
- Apply appropriate `trailingTrivia` based on formatting mode

#### 4.8.7 Enforcement

**Code Review Checklist:**

- [ ] All generated functions follow multi-line formatting patterns
- [ ] Generic parameters are properly indented and line-broken
- [ ] Function parameters use consistent 4-space indentation
- [ ] Return types are properly formatted for complex types
- [ ] Static properties use proper tuple formatting
- [ ] Initializers follow multi-line parameter patterns
- [ ] Trivia usage is consistent throughout generated code
- [ ] Conditional formatting adapts to content appropriately

**Implementation Verification:**

- Generated code should be readable and well-formatted
- Consistent indentation levels (4 spaces) throughout
- Proper line breaks for complex type signatures
- No excessive horizontal scrolling required
- Clear visual hierarchy in generated code structure

#### 4.8.8 Rationale

These formatting standards ensure:

1. **Readability:** Multi-line formatting makes complex generated code easier to read
2. **Consistency:** Uniform formatting patterns across all generated code
3. **Maintainability:** Well-formatted code is easier to debug and modify
4. **Professional Quality:** Generated code meets professional Swift formatting standards
5. **Tool Compatibility:** Proper formatting works well with IDEs and code analysis tools
6. **Version Control:** Consistent formatting reduces diff noise in version control

#### 4.8.9 Migration Requirements

**When updating existing macro code:**

1. **Audit all generated code** for formatting compliance
2. **Update SwiftSyntax construction** to use proper trivia patterns
3. **Test generated output** to ensure readability
4. **Update test expectations** to match new formatting
5. **Document formatting changes** in commit messages

**Pattern Migration:**

```swift
// Before (PROHIBITED)
name: .identifier("F_\(index)")

// After (REQUIRED)
name: .identifier("F_\(index)", leadingTrivia: .spaces(4))
```

This ensures all generated code follows consistent, professional formatting standards that enhance code quality and
maintainability.

### 4.4.3 Trivia Parameter Standards

**CRITICAL:** All custom initializers for SwiftSyntax types MUST accept optional `leadingTrivia` and `trailingTrivia`
parameters to eliminate the need for `.with()` chaining at call sites.

#### 4.4.3.1 Initializer Parameter Pattern

**REQUIRED:** All custom initializers for syntax types MUST include trivia parameters:

```swift
extension StructDeclSyntax {
    init(
        structName: String,
        structMembers: [DeclSyntax],
        declModifiers: DeclModifierListSyntax = [DeclModifierSyntax(name: .keyword(.public))],
        leadingTrivia: Trivia? = nil,
        trailingTrivia: Trivia? = nil
    ) {
        // ... implementation ...
    }
}
```

**Key Requirements:**

- Include both `leadingTrivia` and `trailingTrivia` as optional parameters
- Provide sensible default values (typically `nil`)
- Apply trivia during construction, not after with `.with()` chaining

#### 4.4.3.2 Discouraging .with() Usage

❌ **PROHIBITED at call sites:**

```swift
// Chaining .with() at the call site
let structDecl = StructDeclSyntax(
    structName: "MyStruct",
    structMembers: members
).with(\.trailingTrivia, .newlines(2))
```

✅ **REQUIRED:**

```swift
// Pass trivia through initializer parameters
let structDecl = StructDeclSyntax(
    structName: "MyStruct",
    structMembers: members,
    trailingTrivia: .newlines(2)
)
```

**Rationale:**

1. **API Consistency:** All formatting applied through init parameters
2. **Readability:** Intent is clear from the initializer call
3. **Type Safety:** Trivia is explicitly part of the type construction
4. **Maintainability:** No hidden formatting logic at call sites
5. **Discoverability:** Trivia handling appears in code completion

#### 4.4.3.3 Default Value Guidelines

**When to provide defaults:**

- Use `nil` as default when multiple values are used
- When a single value is used at all call sites → make that the default
- When one value dominates (>75% usage) → make that the default

**Example:**

```swift
// Single value used everywhere → make it the default
init(homogeneousProjection count: Int) {
    // This is called with .newlines(2) at all call sites
    self.init(/* ... */, trailingTrivia: .newlines(2))  // Hardcode default
}

// Multiple values → nil default
init(dimensionStruct name: String, trailingTrivia: Trivia? = nil) {
    // Some call sites use nil, some use .newlines(2)
    // Default to nil and require explicit specification
}
```

#### 4.4.3.4 Implementation Pattern

**CRITICAL:** Internal use of `.with()` within initializers is acceptable when SwiftSyntax API requires it:

```swift
extension StructDeclSyntax {
    init(/* ... */, trailingTrivia: Trivia? = nil) {
        let structDecl = StructDeclSyntax(/* ... */)

        // Internal .with() usage is acceptable for SwiftSyntax API requirements
        var result = structDecl
        if let trailing = trailingTrivia {
            result = result.with(\.trailingTrivia, trailing)
        }
        self = result
    }
}
```

**Distinction:**

- ✅ **ALLOWED:** `.with()` used internally within initializer implementation
- ❌ **PROHIBITED:** `.with()` chaining at macro call sites

#### 4.4.3.5 Scope of Application

This standard applies to:

- All custom initializers in `InductiveKeyPathSyntax` extensions
- Initializers for `StructDeclSyntax`, `EnumDeclSyntax`, `FunctionDeclSyntax`, etc.
- Any syntax types that accept trivia parameters

**Exceptions:**

- SwiftSyntax library types (no modification possible)
- Cases where SwiftSyntax API limitations prevent initializer parameter approach
- Internal implementation details that require `.with()` for technical reasons

---
