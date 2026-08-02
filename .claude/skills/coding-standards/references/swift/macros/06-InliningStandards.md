# Inlining Standards

This chapter covers inlining annotation standards for performance-critical macro-generated code.

## 4.5.1 Inlining Annotation Standards for Macro-Generated Code

**CRITICAL:** All macro-generated code that implements performance-critical paths MUST use appropriate inlining
annotations to ensure zero-overhead abstractions.

### 4.10.1 When to Use Inlining Annotations

**Pattern:** Wrapper functions vs core logic functions

**Wrapper Functions (MUST be force-inlined):**

- `value` static properties in DependentTypes-conformant structs
- `callAsFunction` instance methods
- Any thin wrapper that forwards to core logic

**Core Logic Functions (should be inlinable, not forced):**

- `run` static functions containing actual computation
- Core algorithm implementations
- Functions where the compiler should decide inlining based on call site

#### 4.10.2 Annotation Patterns

**Pattern 1: Force-Inline Wrappers**

❌ **PROHIBITED:**

```swift
static var value: @Sendable (A) -> Product {
    return run
}
```

✅ **REQUIRED:**

```swift
@inlinable @inline(__always)
static var value: @Sendable (A) -> Product {
    run
}
```

**Rationale:** Wrapper functions like `value` and `callAsFunction` add no value at runtime - they simply forward to the
core logic. These MUST be force-inlined to eliminate wrapper overhead.

**Pattern 2: Optional Inline Core Logic**

❌ **PROHIBITED:**

```swift
@Sendable static func run(_ a: A) -> Product {
    .init(F_0.value(a), F_1.value(a))
}
```

❌ **ALSO PROHIBITED:**

```swift
@inlinable @inline(__always)
@Sendable static func run(_ a: A) -> Product {
    .init(F_0.value(a), F_1.value(a))
}
```

✅ **REQUIRED:**

```swift
@inlinable
@Sendable static func run(_ a: A) -> Product {
    .init(F_0.value(a), F_1.value(a))
}
```

**Rationale:** Core logic functions contain actual computation. Using `@inlinable` (without `@inline(__always)`) allows
the compiler to inline when beneficial while preserving flexibility for larger implementations.

#### 4.10.3 Visibility Requirements

**CRITICAL:** Inlinable functions and properties MUST match the visibility of their containing type's initializer.

**Rule:** If the struct has `public init`, then `value`, `run`, and `callAsFunction` must also be `public`. If the
struct has `internal init` (default), they must be `internal`.

**Implementation Pattern:**

- Extract visibility from struct declaration using `DeclGroupSyntax.visibilityModifiers`
- Apply the same `visibilityModifiers` to all members: `init`, `value`, `run`, `callAsFunction`
- Shared implementation in `InductiveKeyPathSyntax/DeclGroupSyntax.swift:29-41`

**Example:**

```swift
// Struct has public visibility
public struct Zip<F_0, F_1, A>: DependentTypes {
    public init() { }  // public

    @inlinable @inline(__always)
    public static var value: @Sendable (A) -> Product {  // public - matches init
        run
    }

    @inlinable
    @Sendable public static func run(_ a: A) -> Product {  // public - matches init
        .init(F_0.value(a), F_1.value(a))
    }
}
```

#### 4.10.4 Shared Utilities

**Location:** `Sources/InductiveKeyPathSyntax/AttributeListSyntax+Inlining.swift`

**Available Utilities:**

- `AttributeListSyntax.inlinableAlwaysInline` - For wrapper functions (`value`, `callAsFunction`)
- `AttributeListSyntax.sendableInlinable` - For core logic functions (`run`)

**Usage:**

```swift
// For wrapper functions
VariableDeclSyntax(
    attributes: .inlinableAlwaysInline,  // @inlinable @inline(__always)
    // ...
)

// For core logic functions
FunctionDeclSyntax(
    attributes: .sendableInlinable,  // @Sendable @inlinable
    // ...
)
```

**Requirement:** All macro-generated inlinable code MUST use these shared utilities to ensure consistency.

#### 4.10.5 Best Practices

1. **Always match visibility:** `value`, `run`, and `callAsFunction` must have the same visibility as the struct's
   `init`
2. **Use shared utilities:** Always use `AttributeListSyntax.inlinableAlwaysInline` and
   `AttributeListSyntax.sendableInlinable`
3. **Pattern consistency:** Apply the same pattern across all DependentTypes-conformant structs (Zip, ZipInout, Merge,
   etc.)
4. **Wrapper simplification:** Wrapper functions should use `run` directly (not `return run`) for cleaner code

**Example Pattern:**

```swift
// Pattern for all DependentTypes-conformant structs
struct MyStruct<F_0, F_1, A>: DependentTypes {
    init() { }

    // Wrapper: Force-inline
    @inlinable @inline(__always)
    static var value: @Sendable (A) -> Product {
        run
    }

    // Core logic: Optional inline
    @inlinable
    @Sendable static func run(_ a: A) -> Product {
        // Actual computation here
    }

    // Wrapper: Force-inline
    @inlinable @inline(__always)
    func callAsFunction(_ a: A) -> Product {
        Self.run(a)
    }
}
```

#### 4.10.6 Enforcement

**Code Review Checklist:**

- [ ] All `value` properties have `@inlinable @inline(__always)`
- [ ] All `run` functions have `@inlinable` (but NOT `@inline(__always)`)
- [ ] All `callAsFunction` methods have `@inlinable @inline(__always)`
- [ ] Visibility of `value`, `run`, and `callAsFunction` matches struct's `init` visibility
- [ ] Shared utilities from `AttributeListSyntax+Inlining.swift` are used
- [ ] Pattern is consistent across all DependentTypes-conformant structs

**Verification:**

- Snapshot tests verify inlining annotations are present
- Compilation succeeds with visibility matching tests
- All macro-generated DependentTypes structs follow the pattern

---
