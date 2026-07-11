# Function Parameter Formatting

This chapter covers specialized formatting standards for function and generic parameter clauses.

## Table of Contents

- [4.7.1 Function and Generic Parameter Formatting Standards](#471-function-and-generic-parameter-formatting-standards)
  - [11.1 Parameter Clause Formatting](#111-parameter-clause-formatting)
  - [11.2 Generic Parameter Formatting](#112-generic-parameter-formatting)
  - [11.3 Function Parameter Indentation and Trailing Commas](#113-function-parameter-indentation-and-trailing-commas)
  - [11.4 Trivia Usage Standards for Function Formatting](#114-trivia-usage-standards-for-function-formatting)
  - [11.5 Conditional Formatting](#115-conditional-formatting)
  - [11.6 Formatting Decision Matrix](#116-formatting-decision-matrix)
  - [Code Examples](#code-examples)
    - [11.7 Code Examples](#117-code-examples)
  - [Helper Initializers](#helper-initializers)
    - [11.8 Helper Initializers](#118-helper-initializers)
  - [Migration and Best Practices](#migration-and-best-practices)
    - [11.9 Migration Checklist](#119-migration-checklist)
    - [11.10 Notes and Best Practices](#1110-notes-and-best-practices)

## 4.7.1 Function and Generic Parameter Formatting Standards

This section establishes unified formatting standards for function and generic parameter construction across all
`FunctionDeclSyntax` and `InitializerDeclSyntax` extensions in `CainsSyntax`. These standards eliminate cut-and-paste
variations and ensure consistency in generated code.

## Formatting Standards

### 11.1 Parameter Clause Formatting

#### Standard Pattern: Multi-line Parameter Clauses

**CRITICAL:** All multi-line parameter clauses MUST use this exact pattern:

```swift
leftParen: .leftParenToken(leadingTrivia: [], trailingTrivia: .newline),
// ... parameters ...
rightParen: .rightParenToken(leadingTrivia: .newline)
```

**Requirements:**

- `leftParen`: MUST have `leadingTrivia: []` (explicit empty) and `trailingTrivia: .newline`
- `rightParen`: MUST have `leadingTrivia: .newline`
- This ensures consistent line breaks and indentation

**Current Status:**

- ✅ `FunctionDeclSyntax+DependentZip.swift` - compliant
- ✅ `FunctionDeclSyntax+InoutZip.swift` - compliant
- ❌ `FunctionDeclSyntax+Extensions.swift` - missing explicit `leadingTrivia: []`
- ❌ `InitializerDeclSyntax+Basic.swift` - missing all trivia

---

### 11.2 Generic Parameter Formatting

#### Standard Pattern: Multi-line Generic Parameter Clauses

**CRITICAL:** All multi-line generic parameter clauses MUST use this exact pattern:

```swift
leftAngle: .leftAngleToken(trailingTrivia: .newline),
// ... generic parameters ...
rightAngle: .rightAngleToken(leadingTrivia: .newline)
```

**Requirements:**

- `leftAngle`: MUST have `trailingTrivia: .newline`
- `rightAngle`: MUST have `leadingTrivia: .newline`
- Each generic parameter on separate line with `.spaces(4)` leadingTrivia

**Current Status:**

- ✅ `FunctionDeclSyntax+DependentZip.swift` - compliant

---

### 11.3 Function Parameter Indentation and Trailing Commas

#### Standard Pattern: Function Parameters with Trailing Comma

**CRITICAL:** All function parameters in multi-line lists MUST use this pattern:

```swift
FunctionParameterSyntax(
    firstName: .wildcardToken(leadingTrivia: .spaces(4)),
    secondName: .identifier("_\(index)"),
    type: someType,
    trailingComma: isLast ? nil : .commaToken(trailingTrivia: .newline)
)
```

**Requirements:**

- First parameter: `.spaces(4)` leadingTrivia
- Subsequent parameters: `.spaces(4)` leadingTrivia (no newline, handled by comma)
- Trailing comma: MUST have `trailingTrivia: .newline` for all except last parameter
- Exception: When parameters appear on same line (see Conditional Formatting below)

**Current Status:**

- ✅ `FunctionDeclSyntax+DependentZip.swift` - compliant
- ❌ `FunctionDeclSyntax+InoutZip.swift` - missing `trailingTrivia: .newline`
- ❌ `FunctionDeclSyntax+Extensions.swift` - missing `trailingTrivia: .newline`
- ❌ `InitializerDeclSyntax+Basic.swift` - missing `trailingTrivia: .newline`

---

### 11.4 Trivia Usage Standards for Function Formatting

#### Standard Trivia Constants

Define these common trivia patterns as constants or computed properties:

| Purpose | Trivia | Usage | | ----------------------- | ------------------------ | -------------------------------- | |
Four-space indentation | `.spaces(4)` | Standard parameter indentation | | Eight-space indentation | `.spaces(8)` |
Deeply nested elements | | Leading newline | `.newline` | After opening tokens (`(`, `<`) | | Trailing newline |
`.newline` | Before closing tokens (`)`, `>`) | | Comma space | `.space` or `.spaces(4)` | For parameters on same line |

#### When to Use Each Trivia

**Leading Trivia:**

- `.spaces(4)`: Standard parameter indentation (most common)
- `.newline + .spaces(4)`: When moving to new line with indentation (rare, typically handled by comma)
- `[]`: When parameter should appear immediately after preceding element

**Trailing Trivia:**

- `.newline`: When element should have a line break after it (most common for commas in multi-line lists)
- `.spaces(4)`: When next element should appear on same line with spacing
- `[]`: Default, no trailing trivia

---

### 11.5 Conditional Formatting

#### Special Case: R Parameters on Same Line

When R_N parameters should appear on the same line (e.g., when there are gaps in indices), use:

```swift
let leadingTrivia: Trivia = onSameLine && !isFirst ? .spaces(4) : .spaces(4)
let trailingTrivia: Trivia = onSameLine ? .spaces(4) : .newline
```

**Simplified Pattern:**

- When `onSameLine = false`: Standard multi-line format (`.spaces(4)` leadingTrivia, `.newline` trailing comma)
- When `onSameLine = true`: Same-line format (`.spaces(4)` leadingTrivia, `.spaces(4)` trailing comma)

**Location:** `FunctionDeclSyntax+DependentZip.swift` lines 203-208

**Recommendation:** Extract this to a helper initializer to simplify call sites.

---

### 11.6 Formatting Decision Matrix

#### When to Use Multi-line vs Single-line Formatting

| Condition | Format | Trivia Pattern | | -------------------------------------- | ----------- |
--------------------------------------------------------- | | Generic parameters with 3+ types | Multi-line | Each
parameter on separate line with `.spaces(4)` | | Function parameters with 2+ parameters | Multi-line | First parameter
`.spaces(4)`, subsequent handled by comma | | R_N parameters with gaps in indices | Same-line | `.spaces(4)` between
parameters | | R_N parameters without gaps | Multi-line | Each on separate line | | Generic arguments in return types |
Multi-line | Each argument on separate line with `.spaces(4)` | | Simple binary operators | Single-line | Standard
formatting |

#### When to Add Trailing Trivia to Commas

| Context | Trailing Trivia | Example | | ---------------------------- | ---------------- |
------------------------------------------------------ | | Multi-line parameter list | `.newline` |
`trailingComma: .commaToken(trailingTrivia: .newline)` | | Single-line parameter list | `.space` or none |
`trailingComma: .commaToken()` | | Generic parameter list | `.newline` | Always use `.newline` | | Conditional
(same-line flag) | `.spaces(4)` | When `onSameLine = true` |

---

## Code Examples

### 11.7 Code Examples

#### Example 1: Standard Multi-line Function Parameters

✅ **CORRECT:**

```swift
FunctionParameterClauseSyntax(
    leftParen: .leftParenToken(leadingTrivia: [], trailingTrivia: .newline),
    parameters: FunctionParameterListSyntax {
        FunctionParameterSyntax(
            firstName: .wildcardToken(leadingTrivia: .spaces(4)),
            secondName: .identifier("_0"),
            type: someType,
            trailingComma: .commaToken(trailingTrivia: .newline)
        )
        FunctionParameterSyntax(
            firstName: .wildcardToken(leadingTrivia: .spaces(4)),
            secondName: .identifier("_1"),
            type: someType,
            trailingComma: nil  // Last parameter
        )
    },
    rightParen: .rightParenToken(leadingTrivia: .newline)
)
```

Generated output:

```swift
(
    _ _0: SomeType,
    _ _1: SomeType
)
```

❌ **INCORRECT:**

```swift
FunctionParameterClauseSyntax(
    leftParen: .leftParenToken(trailingTrivia: .newline),  // Missing leadingTrivia: []
    parameters: FunctionParameterListSyntax {
        // ...
    },
    rightParen: .rightParenToken()  // Missing leadingTrivia: .newline
)
```

#### Example 2: Standard Multi-line Generic Parameters

✅ **CORRECT:**

```swift
GenericParameterClauseSyntax(
    leftAngle: .leftAngleToken(trailingTrivia: .newline),
    parameters: GenericParameterListSyntax {
        GenericParameterSyntax(
            name: .identifier("A", leadingTrivia: .spaces(4)),
            colon: .colonToken(),
            inheritedType: constraintType,
            trailingComma: .commaToken(trailingTrivia: .newline)
        )
        GenericParameterSyntax(
            name: .identifier("B", leadingTrivia: .spaces(4)),
            trailingComma: nil  // Last parameter
        )
    },
    rightAngle: .rightAngleToken(leadingTrivia: .newline)
)
```

Generated output:

```swift
<
    A: Constraint,
    B
>
```

#### Example 3: Conditional R Parameters (Same Line)

✅ **CORRECT:**

```swift
GenericParameterSyntax(
    name: .identifier("R_\(index)", leadingTrivia: .spaces(4)),
    trailingComma: isLast ? nil : .commaToken(trailingTrivia: .spaces(4))  // Same line: use .spaces(4)
)
```

Generated output:

```swift
<
    R_0, R_1, R_2,  // On same line
    A
>
```

#### Example 4: Conditional R Parameters (Multi-line)

✅ **CORRECT:**

```swift
GenericParameterSyntax(
    name: .identifier("R_\(index)", leadingTrivia: .spaces(4)),
    trailingComma: isLast ? nil : .commaToken(trailingTrivia: .newline)  // Multi-line: use .newline
)
```

Generated output:

```swift
<
    R_0,
    R_1,
    R_2,
    A
>
```

---

## Helper Initializers

### 11.8 Helper Initializers

Implementation requirements for helper initializers:

To enforce these standards, create the following helper initializers:

#### FunctionParameterClauseSyntax Helper

```swift
extension FunctionParameterClauseSyntax {
    /// Creates a multi-line function parameter clause with standard formatting
    init(standardMultiLine parameters: FunctionParameterListSyntax) {
        self.init(
            leftParen: .leftParenToken(leadingTrivia: [], trailingTrivia: .newline),
            parameters: parameters,
            rightParen: .rightParenToken(leadingTrivia: .newline)
        )
    }
}
```

#### FunctionParameterListSyntax Helper

```swift
extension FunctionParameterListSyntax {
    /// Creates a function parameter list with standard formatting for multi-line parameters
    init(
        standardParameters types: [TypeSyntax],
        baseName: String = "_",
        numberedStart: Int = 0
    ) {
        self.init {
            for (index, type) in types.enumerated() {
                let isLast = index == types.count - 1
                FunctionParameterSyntax(
                    firstName: .wildcardToken(leadingTrivia: .spaces(4)),
                    secondName: .identifier("\(baseName)\(index + numberedStart)"),
                    type: type,
                    trailingComma: isLast ? nil : .commaToken(trailingTrivia: .newline)
                )
            }
        }
    }
}
```

#### GenericParameterClauseSyntax Helper

```swift
extension GenericParameterClauseSyntax {
    /// Creates a multi-line generic parameter clause with standard formatting
    init(standardMultiLine parameters: GenericParameterListSyntax) {
        self.init(
            leftAngle: .leftAngleToken(trailingTrivia: .newline),
            parameters: parameters,
            rightAngle: .rightAngleToken(leadingTrivia: .newline)
        )
    }
}
```

---

## Migration and Best Practices

### 11.9 Migration Checklist

When refactoring code to use these standards:

- [ ] Replace inline `leftParen` construction with standard pattern
- [ ] Replace inline `rightParen` construction with standard pattern
- [ ] Add `trailingTrivia: .newline` to all `.commaToken()` calls in multi-line lists
- [ ] Use `.spaces(4)` consistently for parameter leadingTrivia
- [ ] Extract conditional trivia logic to helper initializers
- [ ] Verify all instances use standard patterns
- [ ] Run all tests to ensure no behavior changes

---

### 11.10 Notes and Best Practices

- All changes must preserve test behavior (no test modifications allowed per plan)
- The DependentZip file has the most consistent formatting and should be the reference implementation
- Conditional logic for "same line" parameters is the most complex case and should be extracted to helpers
- These standards apply to both `FunctionDeclSyntax` and `InitializerDeclSyntax` extensions
