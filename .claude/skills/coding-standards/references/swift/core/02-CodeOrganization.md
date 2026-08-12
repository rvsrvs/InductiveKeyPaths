# Code Organization and Structure

**ALL** Swift code MUST meet certain constraints for quality and consistency.

## 2.1 Method Length Limit

**CRITICAL:** Methods longer than 20 lines constitute a violation and MUST be refactored.

A native SwiftLint backstop now exists at `function_body_length` warning 20 / error 25. Stock
SwiftLint counts total body lines (not §2.2's executable-only definition), so the 25-line
error is coarser than the written rule but catches the same class of violation in practice.

❌ **PROHIBITED:**

```swift
func processData(_ input: [Int]) -> Result {
    // Line 1
    let filtered = input.filter { $0 > 0 }
    // Line 2
    let mapped = filtered.map { $0 * 2 }
    // Line 3
    let sorted = mapped.sorted()
    // ... continues for more than 20 lines
    // Line 21
    // Line 22
    return Result(data: processed)
}
```

**Recursive Application:**

If the refactored initializer/property is still >20 lines, apply the pattern recursively:

```swift
extension Result {
    init(processingData input: [Int]) {
        // Decompose into multiple initializers
        let filtered = FilteredData(from: input)      // <20 lines
        let mapped = MappedData(from: filtered)       // <20 lines
        let sorted = SortedData(from: mapped)         // <20 lines
        self.init(from: sorted)                       // <20 lines
    }
}

// Each helper type's initializer is <20 lines
extension FilteredData {
    init(from input: [Int]) {
        // ... filtering logic <20 lines ...
    }
}
```

**Rationale:**

1. **Discoverability:** Logic appears on the type it creates/transforms
2. **Testability:** Each type's initialization can be tested independently
3. **Maintainability:** Forces decomposition into logical, single-responsibility components
4. **Consistency:** Same pattern used throughout codebase (macros and runtime code)
5. **Type Safety:** Initialization patterns leverage Swift's type system

### 2.2 Counting Lines for Method Length

**What counts as a line:**

- Executable statements
- Variable declarations
- Control flow statements (if, guard, switch, for, while)
- Comments are NOT counted
- Blank lines are NOT counted
- Opening/closing braces are NOT counted

**Example:**

```swift
func process(_ data: [Int]) -> Result {        // Line 0 (signature, doesn't count)
    // This is a comment                       // Not counted
                                               // Not counted (blank)
    let filtered = data.filter { $0 > 0 }      // Line 1
    let mapped = filtered.map { $0 * 2 }       // Line 2

    guard !mapped.isEmpty else {               // Line 3
        return .empty                          // Line 4
    }                                          // Not counted (closing brace)

    return Result(data: mapped)                // Line 5
}                                              // Not counted (closing brace)
// Total: 5 executable lines (well under 20)
```

## 2.3 No-Parameter Functions Must Be Computed Properties

**CRITICAL:** Functions with no parameters MUST be implemented as computed properties (instance or static), not as
functions.

This rule applies to ALL code in the project, both macro code and runtime code.

❌ **PROHIBITED:**

```swift
// Instance method with no parameters
extension LabeledExprListSyntax {
    func optionalTypeParameter() -> TypeSyntax? {
        guard let unlabeledArg = first(where: { $0.label == nil })?.expression else {
            return nil
        }
        // ... processing ...
        return result
    }
}

// Static method with no parameters
extension Configuration {
    static func getDefault() -> Configuration {
        return Configuration(/* ... */)
    }
}
```

✅ **REQUIRED:**

```swift
// Instance computed property
extension LabeledExprListSyntax {
    var optionalTypeParameter: TypeSyntax? {
        guard let unlabeledArg = first(where: { $0.label == nil })?.expression else {
            return nil
        }
        // ... processing ...
        return result
    }
}

// Static computed property
extension Configuration {
    static var `default`: Configuration {
        return Configuration(/* ... */)
    }
}
```

### 2.3.1 Determining Instance vs. Static

**When to use instance computed property (var):**

- The implementation references `self` (implicitly or explicitly)
- The result depends on the instance's state
- Common in extensions on types you're processing

**When to use static computed property (static var):**

- The implementation does NOT reference `self`
- The result is independent of any instance
- Typically used for factory methods or default values

**Examples:**

```swift
// Instance property - references self implicitly
extension Array where Element == Int {
    var doubled: [Int] {
        map { $0 * 2 }  // Implicitly: self.map
    }
}

// Static property - no instance needed
extension Color {
    static var defaultBackground: Color {
        Color(red: 1.0, green: 1.0, blue: 1.0)
    }
}
```

### 2.3.2 Rationale

1. **Syntactic Clarity:** Properties don't need `()`, making code cleaner
2. **Semantic Accuracy:** No-parameter functions are conceptually properties
3. **Swift Convention:** Standard library uses properties for no-parameter accessors
4. **Consistency:** Aligns with Swift API Design Guidelines
5. **Type Safety:** Properties better express that no parameters are needed

### 2.3.3 Call Site Migration

When converting functions to properties, remember to update all call sites:

```swift
// Before
let type = arguments.optionalTypeParameter()
let config = Configuration.getDefault()

// After
let type = arguments.optionalTypeParameter
let config = Configuration.default
```

---

## 2.4 Top-Level Functions Prohibited

✅ **REQUIRED - Refactor using Init/Computed Var Equivalence:**

The init/computed var equivalence pattern from §4.4 applies to ALL code, not just macro helpers:

**For top-level single-argument functions:**

```swift
// Original (if >20 lines)
func processData(_ input: [Int]) -> Result {
    // ... 25 lines of processing ...
}

// Refactor to: Initializer on return type
extension Result {
    init(processingData input: [Int]) {
        // ... same 25 lines ...
        // Each logical step should itself be <20 lines
    }
}

// Or if Result can't be extended, use a computed property:
extension Array where Element == Int {
    var processedResult: Result {
        // ... processing steps ...
    }
}
```

**For multi-argument methods:**

```swift
// Original (if >20 lines)
func transform(_ data: [Int], with config: Config) -> Output {
    // ... 30 lines of transformation ...
}

// Refactor to: Initializer on return type
extension Output {
    init(transforming data: [Int], with config: Config) {
        // ... same 30 lines ...
        // Break into smaller helper initializers if still >20 lines
    }
}
```

**For zero-argument methods:**

```swift
// Original (if >20 lines)
func generateDefault() -> Configuration {
    // ... 25 lines of setup ...
}

// Refactor to: Static computed property on return type
extension Configuration {
    static var `default`: Configuration {
        // ... same 25 lines ...
        // Break into smaller static properties if still >20 lines
    }
}
```
