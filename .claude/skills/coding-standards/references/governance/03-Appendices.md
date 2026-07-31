# Appendices

## Appendix A: Current Known Violations

Track known violations for remediation:

1. **@escaping usage** in:

   - `Sources/CompositionalAI/Vectors/Vector.swift:68`
   - `Sources/CainsSyntax/Monads/Func.swift` (multiple locations)
   - `Sources/CainsSyntax/Monads/Continuation.swift` (multiple locations)
   - `Sources/CompositionalAI/ProbabilitySpaces/ProbabilitySpace.swift:15`
   - `Sources/CompositionalAI/Funcs/Operator.swift:15`

2. **To be audited:**

   - All uses of `throws` for typed error compliance
   - All class instantiations for static-only compliance

## Appendix B: Recently Resolved Violations

These violations have been successfully remediated:

### ✅ String-Based Macro Expansion (Resolved 2025-10-08)

**Previous Violations:**

- `Sources/StorageMacros/HomogeneousTupleStorageMacro.swift` (formerly `HomogeneousStorageMacro.swift`) - ✅ Refactored
  to SwiftSyntax AST
- `Sources/StorageMacros/VectorStorageMacro.swift` - ✅ Refactored to SwiftSyntax AST
- `Sources/StorageMacros/SIMDVectorStorageMacro.swift` - ✅ Refactored to SwiftSyntax AST
- `Sources/StorageMacros/DirectSumMacro.swift` - ✅ Refactored to SwiftSyntax AST

**Resolution:** All macro expansions now use SwiftSyntax AST construction exclusively. No string interpolation remains
in any macro expansion code. See MacroUpdatePlan.md for detailed refactoring documentation.

### ✅ Top-Level Functions in Macro Code (Resolved 2025-10-08)

**Previous Violations:**

- `Sources/CainsSyntax/CainsSyntax.swift` - ✅ All top-level functions eliminated
- All macro files - ✅ Now use extension-based helpers

**Resolution:** All top-level helper functions have been converted to extension-based APIs following §2.4 patterns:

- Single-argument functions → Computed properties on argument types
- Multi-argument functions → Initializers on return types
- Zero-argument functions → Static properties on return types

See MacroUpdatePlan.md Phase 0 for complete conversion details.

### ✅ Long Methods in Storage Macros (Resolved 2025-10-09)

**Previous Violations:**

- `Sources/StorageMacros/HomogeneousTupleStorageMacro.swift` (formerly `HomogeneousStorageMacro.swift`) - ✅ 130-line
  expansion method refactored
- `Sources/StorageMacros/VectorStorageMacro.swift` - ✅ 51-line expansion method refactored
- `Sources/StorageMacros/SIMDVectorStorageMacro.swift` - ✅ 248-line expansion method refactored
- `Sources/StorageMacros/SIMDVectorStorageMacro.swift` - ✅ 79-line member expansion method refactored
- `Sources/StorageMacros/DirectSumMacro.swift` - ✅ 71-line expansion method refactored
- All smaller expansion methods - ✅ Refactored for consistency

**Resolution:** All macro expansion methods have been refactored following §2.4 patterns. Long methods were broken down
into:

1. Initializers on return types (`[ExtensionDeclSyntax]`, `[DeclSyntax]`, etc.)
2. Supporting initializers on individual declaration types
3. Shared patterns identified and coalesced (empty conformances, dimension structs, zero initializers)

The monolithic `CainsSyntax.swift` file was split into 24 type-specific extension files, organized by the type being
extended. All expansion methods in StorageMacros are now 1-6 lines long, simply calling those type-specific initializers.

See `StorageRefactoringPlan.md` for detailed refactoring documentation and `Sources/CainsSyntax/README.md` for file
organization guide.

### ✅ Static Builder Functions (Resolved 2025-01-23)

**Previous Violations:**

- `Sources/CainsSyntax/FunctionDeclSyntax+DependentZip.swift` - ✅ 4 static builder functions converted to initializers
- `Sources/CainsSyntax/FunctionDeclSyntax+InoutZip.swift` - ✅ 3 static builder functions converted to initializers
- `Sources/CainsSyntax/FunctionDeclSyntax+Extensions.swift` - ✅ 3 static builder functions converted to initializers
- `Sources/CainsSyntax/InitializerDeclSyntax+MutableProductSpans.swift` - ✅ 2 static builder functions converted to
  initializers

**Resolution:** All static builder functions have been converted to initializers on their return types following §2.4.7
patterns:

- Multi-argument builders → Initializers on return type with descriptive parameter names
- Zero-argument builders → Static computed properties on return type
- All call sites updated to use new initializer syntax

**Impact:**

- Improved code discoverability through code completion
- Enhanced type safety through proper type construction
- Eliminated namespace pollution from builder functions
- Maintained consistency with established extension patterns

See `CodeCompliancePlan.md` Phase 1 for detailed conversion documentation.

### ✅ Zero-Parameter Function (Resolved 2025-01-23)

**Previous Violations:**

- `Sources/CainsSyntax/FunctionTypeDetection.swift` - ✅ `collectFunctionTypes()` function converted to computed property

**Resolution:** The zero-parameter function `collectFunctionTypes()` has been converted to a computed property
`collectFunctionTypes` following §6.3 patterns:

- Function call syntax `type.collectFunctionTypes()` → Property access `type.collectFunctionTypes`
- Maintains identical functionality while improving syntactic clarity
- Aligns with Swift API Design Guidelines

**Impact:**

- Cleaner syntax without unnecessary `()` calls
- Better semantic accuracy (no-parameter accessors are conceptually properties)
- Consistent with Swift standard library patterns

See `CodeCompliancePlan.md` Phase 2 for detailed conversion documentation.

### ✅ Method Length Violations (Resolved 2025-01-23)

**Previous Violations:**

- `Sources/CainsSyntax/FunctionDeclSyntax+DependentZip.swift` - ✅ Main initializer method refactored from >20 lines to
  \<20 lines

**Resolution:** The long initializer method has been refactored using the init/computed var equivalence pattern from
§6.1:

- Extracted type processing logic into separate initializer
- Extracted parameter building logic into separate initializer
- Extracted return type building logic into separate initializer
- Extracted function body building logic into separate initializer
- Composed main initializer from smaller \<20-line methods

**Impact:**

- Improved maintainability through logical decomposition
- Enhanced testability of individual components
- Better adherence to single responsibility principle
- Consistent with codebase-wide method length standards

See `CodeCompliancePlan.md` Phase 3 for detailed refactoring documentation.

---
