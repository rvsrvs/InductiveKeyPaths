# Macro Basics

This chapter covers fundamental macro concepts including runtime exemptions and macro parameter requirements.

## 4. Macro Development Standards

Macro code has special requirements and exemptions from the Embedded Swift restrictions.

### 4.1.1 Runtime Exemptions

Macro code (in the `OpticsMacros` target) is **EXEMPT** from Embedded Swift restrictions because macros execute only at
compile-time. However, macros MUST generate code that complies with those restrictions.

### 4.1.2 Macro Parameter Requirements

**PROHIBITED:** String, Int, or other primitive literals as macro parameters

❌ **PROHIBITED:**

```swift
public macro SomeMacro(
    dimension: Int,
    type: String,
    genericType: String
) = #externalMacro(module: "SomeMacros", type: "SomeMacro")
```

✅ **ALLOWED:**

```swift
public macro SomeMacro(
    dimension: Count,        // User-defined type
    type: Name,             // User-defined type
    genericType: SomeType.Type  // Metatype reference
) = #externalMacro(module: "SomeMacros", type: "SomeMacro")

// Usage
@SomeMacro(dimension: .three, type: .vector, genericType: Double.self)
struct MyStorage { }
```

**ALLOWED parameter types:**

- Type metatypes (`.Type`, `.self`)
- KeyPath expressions
- User-defined types from a controlled vocabulary (enums, structs)
- Protocol types (for compile-time constraints)

### 4.1.2.1 Macro Declaration Names Requirement

**CRITICAL:** When a macro generates declarations in extensions (structs, functions, types, etc.), those declaration
names MUST be explicitly declared in the `@attached(extension, names: ...)` parameter of the macro declaration.

Swift 6's macro validation requires all generated declaration names to be declared upfront to prevent name collisions
and ensure macro contracts are explicit.

❌ **PROHIBITED:**

```swift
@attached(
    extension,
    conformances: StructuralSum,
    names:
    named(Sum)
    // Missing: named(Merge), named(merge)
)
public macro StructuralSum<Structure>(
    options: StructuralSumOptions = [],
    structure: Structure.Type
) = #externalMacro(module: "OpticsMacros", type: "StructuralSumMacro")

// If the macro generates Merge struct and merge() function, they MUST be declared:
// - named(Merge) for the Merge struct
// - named(merge) for the merge() function
```

✅ **REQUIRED:**

```swift
@attached(
    extension,
    conformances: StructuralSum,
    names:
    named(Sum),
    named(Merge),  // Required if generating Merge struct
    named(merge)   // Required if generating merge() function
)
public macro StructuralSum<Structure>(
    options: StructuralSumOptions = [],
    structure: Structure.Type
) = #externalMacro(module: "OpticsMacros", type: "StructuralSumMacro")
```

**Example Pattern from StructuralProduct:**

```swift
@attached(
    extension,
    conformances: StructuralProduct,
    names:
    named(Product),
    named(zip),
    named(Zip),
    named(ZipInout),
    named(zipInout)
)
```

**Requirements:**

- ALL generated declaration names in extensions MUST be declared in `names:` parameter
- This applies to structs, functions, types, and any other declarations generated in extensions
- Type names (structs, enums, classes) use `named(TypeName)` (capitalized)
- Function names use `named(functionName)` (camelCase)
- Both forms of the macro (if multiple overloads) must declare all names
- Conditional generation (based on options) still requires declaring all possible names

**Enforcement:**

- Build will fail with: `error: declaration name 'X' is not covered by macro 'Y'` if names are missing
- This is a compile-time validation error, not a runtime error
- Must be fixed before code will compile

**Reference:**

- See live macro declarations under `Sources/` (e.g. `@Lens` / `@Prism` / `@GADT` attachment sites and
  `OpticsMacros`) for name-declaration patterns
