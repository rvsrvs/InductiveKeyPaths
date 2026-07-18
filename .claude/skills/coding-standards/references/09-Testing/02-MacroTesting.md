# Testing Requirements — Macro Development

> **Conditional:** Load this document only when `Package.swift` contains macro targets
> (`.macro(name:…)`) or `README.md` explicitly declares macro development.

## 9.1 Macro Testing Requirements

**CRITICAL:** All macro implementations MUST have comprehensive test coverage including:

### 9.1.1 Happy Path Tests

Test successful macro expansions with various inputs:

- Basic cases matching the specification
- Edge cases (minimum inputs, maximum reasonable inputs)
- Complex type parameters

#### 9.1.2 Type Parameter Testing

**REQUIRED:** When macros accept type parameters, tests MUST verify that the following type categories work correctly:

✅ **REQUIRED Type Categories to Test:**

1. **Nominal types**: `Int.self`, `String.self`, `Double.self`
2. **Tuple types**: `(Int, String).self`, `(Double, Bool, Float).self`
3. **Function types**: `((Int) -> String).self`, `((Double, Bool) -> Float).self`
4. **Generic types**: `Array<Int>.self`, `Optional<String>.self`, `Result<T, E>.self`
5. **Nested types**: `Outer.Inner.self`, `Module.Type.self`
6. **Nested tuple structures**: `Int.self, (String, Double).self, Int.self` — tuples mixed with other types

**Rationale:** Type parameters can accept any type expression. Macros must handle the full range of Swift's type system,
not just simple nominal types. Tuple and function types are particularly important as they exercise different code paths
in type extraction and generation. Nested tuple structures test that the macro correctly preserves complex type
structures within larger type lists.

**Example Test Coverage:**

```swift
@Test("Tuple types work correctly")
func tupleTypes() {
    assertMacro(["MyMacro": MyMacro.self]) {
        """
        @MyMacro(types: (Int, String).self, (Double, Bool).self)
        struct Example {}
        """
    } expansion: {
        // Verify tuple types are correctly handled
    }
}

@Test("Function types work correctly")
func functionTypes() {
    assertMacro(["MyMacro": MyMacro.self]) {
        """
        @MyMacro(types: ((Int) -> String).self, ((Double) -> Bool).self)
        struct Example {}
        """
    } expansion: {
        // Verify function types are correctly handled
    }
}

@Test("Nested tuple structures work correctly")
func nestedTuples() {
    assertMacro(["MyMacro": MyMacro.self]) {
        """
        @MyMacro(types: Int.self, (String, Double).self, Int.self)
        struct Example {}
        """
    } expansion: {
        // Verify nested tuple structures are correctly handled
    }
}
```

#### 9.1.3 Input Validation Tests

**CRITICAL:** All macros MUST validate their inputs and throw clear errors for invalid usage.

✅ **REQUIRED Validation Tests:**

1. **Attached to wrong declaration type** (if macro requires specific type)
2. **Missing required parameters**
3. **Invalid parameter values**
4. **Empty or malformed inputs**

**Example:**

```swift
@Test("Attached to enum produces clear error")
func attachedToEnum() {
    assertMacro(["MyMacro": MyMacro.self]) {
        """
        @MyMacro
        enum WrongType {}
        """
    } diagnostics: {
        """
        @MyMacro
        enum WrongType {}
             ┬────────
             ╰─ 🛑 @MyMacro can only be declared on struct types, not enums
        """
    }
}
```

#### 9.1.4 Diagnostic Message Testing

**CRITICAL:** All macro error paths MUST have diagnostic tests using the `diagnostics:` argument on `assertMacro`.

✅ **REQUIRED for ALL thrown errors:**

```swift
@Test("Missing required parameter produces clear error")
func missingParameter() {
    assertMacro(["MyMacro": MyMacro.self]) {
        """
        @MyMacro  // Missing required parameter
        struct Example {}
        """
    } diagnostics: {
        """
        @MyMacro
        ┬───────
        ╰─ 🛑 @MyMacro expected to receive a `parameter:` argument
        struct Example {}
        """
    }
}
```

**Diagnostic Message Requirements:**

- Clear, actionable error messages
- Indicate what was wrong
- Indicate what is expected
- Point to the correct source location
- Use consistent wording across macros

## 9.1.5 Unit Tests for Utilities

**RECOMMENDED:** In addition to integration tests (full macro expansion), add unit tests for:

- Parser utilities (argument extraction, type parsing)
- Builder utilities (AST node construction)
- Helper functions/extensions in shared syntax targets

This enables faster debugging when issues occur.

## 9.1.6 Test Organization

**Pattern:**

- `*MacroTests.swift`: Integration tests (full macro expansion, happy path + edge cases)
- `*ParserTests.swift`: Unit tests for parser utilities (optional but recommended)
- `*BuilderTests.swift`: Unit tests for builder utilities (optional but recommended)
- `*DiagnosticTests.swift`: Error validation tests (REQUIRED)

Split test files when they exceed 400 lines.

### 9.2 Test Coverage Checklist

When implementing a new macro, verify:

**Happy Path Coverage:**

- [ ] Basic example from specification tested
- [ ] Minimum input case tested (e.g., 1-2 parameters)
- [ ] Larger scale tested (e.g., 5-7 parameters)
- [ ] Nominal types tested
- [ ] Tuple types tested (if macro accepts types)
- [ ] Function types tested (if macro accepts types)
- [ ] Generic types tested (Array, Optional, Result, etc.)
- [ ] Nested types tested (Outer.Inner)
- [ ] Nested tuple structures tested (Int, (String, Double), Int)

**Error Path Coverage:**

- [ ] Wrong declaration type tested (enum, class, actor when struct required)
- [ ] Missing required parameters tested
- [ ] Empty/invalid inputs tested
- [ ] All error messages have diagnostic tests using `diagnostics:` argument
- [ ] Error messages are clear and actionable

**Utility Coverage (Recommended):**

- [ ] Parser utilities have unit tests
- [ ] Builder utilities have unit tests
- [ ] Type order preservation tested
- [ ] Complex type handling tested

### 9.3 Syntax Target Unit Testing Requirements

**CRITICAL:** Unit tests for Syntax targets MUST follow these requirements.

#### 9.3.1 Test Scope and Strategy

**REQUIRED:** Unit tests MUST focus on methods with complex logic:

- ✅ **PREFER:** Complex algorithms, transformations, decision logic, width-aware formatting, multi-line packing
- ❌ **AVOID:** Simple data-bearing initializers (e.g., "init with data, verify data exists")

**Test Categories to Cover:**

1. **Width-aware formatting methods** — Parameter/argument packing algorithms
2. **Multi-line formatting methods** — Line breaking and indentation logic
3. **AST construction methods** — Complex SwiftSyntax node generation
4. **Packing algorithms** — Optimal item-per-line selection (16, 8, 4, 2, 1)
5. **Width calculation methods** — Character width estimation for types/parameters

#### 9.3.2 Edge Case Coverage Requirements

**REQUIRED:** All unit tests MUST cover these edge case categories:

1. **Empty**: Empty collections/arrays (0 elements)
2. **Single**: Single element collections (1 element)
3. **Few**: Small collections (2-7 elements)
4. **Many**: Large collections (8-64+ elements)
5. **Overflow**: Elements exceeding rightMargin boundaries
6. **Unicode**: Unicode characters in identifiers/type names
7. **Special Characters**: Special characters (@, &, ~, !, etc.)
8. **Nested Generics**: Deeply nested generic types (3+ levels)
9. **Long Names**: Extremely long type/parameter names (200+ characters)
10. **Boundary Conditions**: Exact fits, one-over margin, zero/maximum indentation

#### 9.3.3 Test Organization Structure

**REQUIRED:** Test organization MUST follow this pattern:

- **One test suite per target**
- **Group tests by functionality**: Create separate files for different functionality areas
  - `WidthAwareFormattingTests.swift` — Width-aware parameter/argument formatting
  - `MultiLineFormattingTests.swift` — Multi-line formatting logic
  - `PackingAlgorithmTests.swift` — Packing algorithm tests
  - `BuilderTests.swift` — Builder method tests
  - `EdgeCaseTests.swift` — Comprehensive edge case coverage
- **Use Swift Testing @Suite** for organization within test files

#### 9.3.4 Snapshot Testing Requirements

**CRITICAL:** All SwiftSyntax AST comparisons MUST use SnapshotTesting with RecordingConfiguration.
See [10-Recording.md](02-MacroTesting/10-Recording.md) for full recording standards.

**Snapshot Generation Requirements:**

1. Use `debugDescription` for SwiftSyntax AST nodes (these are stable)
2. **AVOID** using `debugDescription` for custom types/nested structs that may include memory addresses
3. **PREFER** using `CustomStringConvertible` with deterministic `description` properties for custom test types
4. **ALTERNATIVE**: Map to strings explicitly before snapshotting to ensure deterministic output

**Non-Determinism Prevention:**

- Never snapshot nested structs/types with `debugDescription` if they include memory addresses
- Always verify snapshots are deterministic and don't contain non-deterministic values
- Use deterministic string representations for all custom types used in snapshots

#### 9.3.5 Test Mode: TestCreation

**REQUIRED:** When creating unit tests in plans:

- **Mode**: TestCreation
- **Allowed Modifications**: ONLY code in Tests/ may be modified
- **Prohibited**: NO modifications to code in Sources/
- **Use @testable import** for internal functions (not marked `public`)

#### 9.3.6 Compilation Verification

**REQUIRED:** Compilation verification MUST treat warnings as errors:

- Build with `-warnings-as-errors` flag or equivalent
- Both Sources/ and Tests/ must compile with ZERO warnings
- ZERO errors required for both targets
