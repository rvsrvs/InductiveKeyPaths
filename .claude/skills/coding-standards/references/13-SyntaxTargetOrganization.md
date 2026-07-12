# Syntax Target Organization Standards

## Purpose

This document defines the organizational structure for SwiftSyntax extensions across macro-specific syntax targets and
the common `CainsSyntax` target. These standards ensure proper code organization, reduce coupling, and support future
growth.

## Table of Contents

1. [Target Structure Rules](#target-structure-rules)
2. [File Naming Conventions](#file-naming-conventions)
3. [Extension Placement Decisions](#extension-placement-decisions)
4. [Code Reuse Requirements](#code-reuse-requirements)
5. [Migration Guidelines](#migration-guidelines)

---

## 13. Target Structure Rules

### 13.1 Separate Syntax Targets Per Macro

**REQUIRED:** Each macro MUST have its own syntax target:

- `DependentTypeSyntax` - Extensions for `@DependentType` macro
- `StructuralProductSyntax` - Extensions for `@StructuralProduct` macro
- `StructuralSumSyntax` - Extensions for `@StructuralSum` macro (future)
- `HomogeneousTupleStorageSyntax` - Extensions for `@HomogeneousTupleStorage` macro (future)
- `SIMDVectorStorageSyntax` - Extensions for `@SIMDVectorStorage` macro (future)
- `VectorStorageSyntax` - Extensions for `@VectorStorage` macro (future)

**Rationale:**

- Clear separation of concerns
- Reduced coupling between macros
- Easier maintenance and testing
- Support for future macro-specific enhancements

### 13.2 Common Syntax Target

**REQUIRED:** `CainsSyntax` target contains ONLY shared infrastructure used by 2+ macros.

**Allowed in CainsSyntax:**

- Error handling utilities
- General SwiftSyntax extensions used by multiple macros
- Diagnostic utilities
- Common formatting utilities
- Type detection utilities used across macros

**Prohibited in CainsSyntax:**

- Macro-specific logic
- Extensions used by only one macro
- Implementation details specific to a single macro's behavior

### 13.3 No SwiftSyntax Extensions in CainsMacros

**CRITICAL:** NO extensions on SwiftSyntax types are allowed in `CainsMacros` target.

❌ **PROHIBITED:**

```swift
// In Sources/CainsMacros/
extension FunctionDeclSyntax {
    func someHelper() -> FunctionDeclSyntax { ... }
}
```text

✅ **REQUIRED:**

- Place in appropriate syntax target (`CainsSyntax` or macro-specific syntax target)
- `CainsMacros` orchestrates macro expansion using extensions from syntax targets

**Rationale:**

- Clear separation of concerns
- Syntax extensions are reusable across different contexts
- Proper dependency structure (macros depend on syntax targets, not vice versa)

---

## 13.2. File Naming Conventions

### 13.2.1 File Naming by Type

**REQUIRED:** Extensions on a type MUST be in a file named after that type.

**Primary Pattern:**

- `{TypeName}.swift` - Contains all extensions for that type within the target
- All extensions for the same type are generally consolidated in one file

**Exception: Feature-Based Organization with `+` Pattern**

✅ **ALLOWED:** The `+{Suffix}` naming pattern is acceptable when:

- Files form a coherent approach to a single feature or functionality
- Each `+{Suffix}` file represents a distinct, cohesive feature implementation
- The suffix clearly identifies the feature (e.g., `ExtensionDeclSyntax+Array.swift` for array-related functionality)
- Files are logically organized around features rather than types

❌ **PROHIBITED:**

```swift
// Multiple files for same type WITHOUT coherent feature organization
FunctionDeclSyntax+DependentZip.swift
FunctionDeclSyntax+DependentInoutZip.swift
FunctionDeclSyntax+DependentMutableSpanZip.swift
// These are just split by functionality but not forming a coherent feature
```text

✅ **ACCEPTABLE:**

```swift
// Feature-based organization with + pattern
ExtensionDeclSyntax+Array.swift       // Coherent feature: array operations
FunctionDeclSyntax+MultiLine.swift    // Coherent feature: multi-line formatting
GenericParameterClauseSyntax+WidthAware.swift  // Coherent feature: width-aware formatting
```text

**Decision Criteria for `+` Pattern:**

- Does the suffix represent a cohesive feature or functionality?
- Are the extensions in this file related by purpose, not just by type?
- Would consolidating into a single file make it harder to understand the feature?
- Is the feature substantial enough to warrant its own file?

**When to Use `{TypeName}.swift` (no `+` pattern):**

- Most common case: All extensions for a type in one file
- When extensions don't form distinct features
- When the file would remain manageable (\<400/600 lines) with all extensions

### 13.2.2 File Naming Examples

**Within a macro-specific syntax target:**

- `Sources/DependentTypeSyntax/FunctionDeclSyntax.swift` - All `FunctionDeclSyntax` extensions for DependentType
- `Sources/StructuralProductSyntax/ClosureExprSyntax.swift` - All `ClosureExprSyntax` extensions for StructuralProduct

**Within CainsSyntax:**

- `Sources/CainsSyntax/FunctionDeclSyntax.swift` - Shared `FunctionDeclSyntax` extensions used by 2+ macros
- `Sources/CainsSyntax/ExtensionDeclSyntax.swift` - Shared `ExtensionDeclSyntax` extensions used by all macros

---

## 13.3. Extension Placement Decisions

### 13.3.1 Decision Process for New Extensions

**REQUIRED:** Before creating a new extension, follow this decision tree:

```text
1. Review existing extensions in CainsSyntax
   ↓
   Can I reuse an existing extension?
   ├─ YES → Use existing extension
   └─ NO → Continue to step 2

2. Evaluate extension specificity
   ↓
   Is this extension used by only one macro?
   ├─ YES → Place in macro-specific syntax target
   └─ MAYBE/UNSURE → ASK (do not assume)

3. If macro-specific, determine target
   ↓
   Which macro uses this extension?
   ├─ DependentType → DependentTypeSyntax
   ├─ StructuralProduct → StructuralProductSyntax
   └─ Other → Appropriate macro syntax target

4. File placement within target
   ↓
   What type does this extend?
   ↓
   Add to {TypeName}.swift in the target
```text

### 13.3.2 Shared vs. Macro-Specific Criteria

**Shared (place in `CainsSyntax`):**

- Used by 2+ macros
- General utility that could be useful to multiple macros
- Common formatting or parsing logic
- Error handling or diagnostic utilities

**Macro-Specific (place in macro syntax target):**

- Used exclusively by one macro
- Implements macro-specific behavior (e.g., dependent zip operations)
- Depends on macro-specific configuration types
- Generated code patterns unique to one macro

**When in Doubt:**

- **ASK** before placing in `CainsSyntax`
- Better to start in macro-specific target and move later if needed
- Review usage patterns before making decision

### 13.3.3 Review Existing Extensions

**REQUIRED:** Before creating a new extension:

1. **Search CainsSyntax:** Check if similar functionality exists in shared extensions
2. **Search macro-specific targets:** Check if related macros have similar patterns
3. **Review naming patterns:** Ensure consistency with existing code
4. **Check dependencies:** Verify extension doesn't create circular dependencies

**Tools:**

- Use `grep` to search for similar method names
- Review type extensions in `CainsSyntax` for reusable patterns
- Check macro-specific targets for similar implementations

---

## 13.4. Code Reuse Requirements

### 13.4.1 Reuse Before Create

**CRITICAL:** Always attempt to reuse existing extensions before creating new ones.

**Required Process:**

1. Search `Sources/CainsSyntax/` for existing functionality
2. Search macro-specific syntax targets for similar patterns
3. Evaluate if existing extension can be adapted
4. If reuse is possible, extend existing extension rather than creating duplicate
5. Only create new extension if no suitable reuse option exists

**Examples:**

❌ **PROHIBITED - Duplicate functionality:**

```swift
// In StructuralProductSyntax
extension FunctionDeclSyntax {
    var multiLineParameters: FunctionParameterListSyntax { ... }
}

// In DependentTypeSyntax - DUPLICATE!
extension FunctionDeclSyntax {
    var multiLineParameters: FunctionParameterListSyntax { ... }
}
```text

✅ **REQUIRED - Reuse shared extension:**

```swift
// In CainsSyntax (shared)
extension FunctionDeclSyntax {
    var multiLineParameters: FunctionParameterListSyntax { ... }
}

// Both macros use the shared extension
```text

### 13.4.2 Shared Utility Extraction

**REQUIRED:** If similar functionality exists in multiple macro-specific targets, extract to `CainsSyntax`.

**Process:**

1. Identify duplicate or similar extensions across macro targets
2. Determine common interface
3. Create shared extension in `CainsSyntax`
4. Update macro-specific targets to use shared extension
5. Remove duplicates from macro-specific targets

---

## 13.5. Migration Guidelines

### 13.5.1 Moving Extensions Between Targets

**When to Move:**

- Extension is used by additional macros (move to `CainsSyntax`)
- Extension is no longer shared (move to macro-specific target)
- Organization requirements change

**Process:**

1. Verify all usages are updated
2. Move file to new target location
3. Update import statements in consuming code
4. Update `Package.swift` dependencies if needed
5. Verify compilation and tests pass
6. Commit with clear message describing move rationale

### 13.5.2 Consolidating Extension Files

**When Multiple Files Exist for Same Type:**

- Consolidate into single `{TypeName}.swift` file
- Preserve all functionality
- Maintain logical grouping within consolidated file
- Verify no functionality is lost

**Example Consolidation:**

```swift
// Before: Multiple files
ClosureExprSyntax+Extensions.swift
ClosureExprSyntax+InoutZip.swift
ClosureExprSyntax+StructuralZip.swift

// After: Single file
ClosureExprSyntax.swift
```text

---

## 13.6. Enforcement Checklist

**Before creating a new SwiftSyntax extension:**

- [ ] Searched `CainsSyntax` for existing similar functionality
- [ ] Searched macro-specific syntax targets for similar patterns
- [ ] Determined if extension is macro-specific or shared
- [ ] Confirmed placement target (CainsSyntax or macro-specific)
- [ ] Verified file naming follows `{TypeName}.swift` pattern (or `+{Feature}` pattern if forming coherent feature
  approach)
- [ ] Confirmed extension won't go in `CainsMacros` target
- [ ] Documented decision rationale if placement is non-obvious

**Before committing changes:**

- [ ] Verified extension is in correct target
- [ ] Verified file naming follows conventions
- [ ] Confirmed no duplicate functionality exists
- [ ] Updated any necessary imports
- [ ] Verified compilation succeeds
- [ ] Verified tests pass

---

## 13.7. Examples

### Example 1: Macro-Specific Extension

**Scenario:** Need a helper for generating dependent zip function declarations.

**Decision:**

- Used exclusively by `@DependentType` macro
- Place in `DependentTypeSyntax` target
- File: `FunctionDeclSyntax.swift` (consolidate with existing extensions)

**Implementation:**

```swift
// Sources/DependentTypeSyntax/FunctionDeclSyntax.swift
extension FunctionDeclSyntax {
    init(dependentZipFunction ...) { ... }
}
```text

### Example 2: Shared Extension

**Scenario:** Need a helper for multi-line parameter formatting.

**Decision:**

- Could be useful to multiple macros (StructuralProduct, DependentType, etc.)
- Place in `CainsSyntax` target
- File: `FunctionParameterListSyntax.swift` or add to existing file

**Implementation:**

```swift
// Sources/CainsSyntax/FunctionParameterListSyntax.swift
extension FunctionParameterListSyntax {
    var multiLineFormatted: FunctionParameterListSyntax { ... }
}
```text

### Example 3: Review Before Create

**Scenario:** Need a helper for extracting type information from generic arguments.

**Decision Process:**

1. Check `CainsSyntax` - find `GenericArgumentClauseSyntax+Extensions.swift`
2. Review existing methods - find similar functionality
3. Reuse existing extension rather than creating duplicate

**Implementation:**

```swift
// Reuse existing in CainsSyntax
let type = genericArgClause.extractedType()  // Existing method
```text

---

## 13.8 References

- `CodingStandards/04-MacroDevelopment.md` - Macro development standards
- `CodingStandards/02-CodeOrganization.md` - General code organization
- `NameAndTargetReorgPlan.md` - Original reorganization plan

---

## Revision History

- **2025-10-31**: Initial version based on NameAndTargetReorgPlan
