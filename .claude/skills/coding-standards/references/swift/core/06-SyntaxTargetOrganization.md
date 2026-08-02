# Syntax Target Organization Standards

## Purpose

`06-SyntaxTargetOrganization.md` defines the organizational structure for SwiftSyntax extensions
across macro-specific syntax targets and the common `InductiveKeyPathSyntax` target. These
standards ensure proper code organization, reduce coupling, and support future growth.

## Table of Contents

1. [Target Structure Rules](#13-target-structure-rules)
2. [File Naming Conventions](#132-file-naming-conventions)
3. [Extension Placement Decisions](#133-extension-placement-decisions)
4. [Code Reuse Requirements](#134-code-reuse-requirements)
5. [Migration Guidelines](#135-migration-guidelines)

---

## 13. Target Structure Rules

### 13.1 Separate Syntax Targets Per Macro

**REQUIRED:** Shared SwiftSyntax helpers live in dedicated syntax targets (not in the macro
implementation target). In InductiveKeyPath:

- `InductiveKeyPathSyntax` — shared helpers for lens / key-path macros
- `InductiveCasePathSyntax` — helpers for case-path macros (depends on `InductiveKeyPathSyntax`)
- Additional macro-specific syntax targets only when a new macro family needs isolated helpers

**Rationale:**

- Clear separation of concerns
- Reduced coupling between macros
- Easier maintenance and testing
- Support for future macro-specific enhancements

### 13.2 Common Syntax Target

**REQUIRED:** `InductiveKeyPathSyntax` target contains ONLY shared infrastructure used by 2+ macros.

**Allowed in InductiveKeyPathSyntax:**

- Error handling utilities
- General SwiftSyntax extensions used by multiple macros
- Diagnostic utilities
- Common formatting utilities
- Type detection utilities used across macros

**Prohibited in InductiveKeyPathSyntax:**

- Macro-specific logic
- Extensions used by only one macro
- Implementation details specific to a single macro's behavior

### 13.3 No SwiftSyntax Extensions in OpticsMacros

**CRITICAL:** NO extensions on SwiftSyntax types are allowed in `OpticsMacros` target.

❌ **PROHIBITED:**

```swift
// In Sources/OpticsMacros/
extension FunctionDeclSyntax {
    func someHelper() -> FunctionDeclSyntax { ... }
}
```

✅ **REQUIRED:**

- Place in appropriate syntax target (`InductiveKeyPathSyntax` or macro-specific syntax target)
- `OpticsMacros` orchestrates macro expansion using extensions from syntax targets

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
- The suffix identifies the feature (e.g., `ExtensionDeclSyntax+Array.swift` for array-related functionality)
- Files are logically organized around features rather than types

❌ **PROHIBITED:**

```swift
// Multiple files for same type WITHOUT coherent feature organization
FunctionDeclSyntax+DependentZip.swift
FunctionDeclSyntax+DependentInoutZip.swift
FunctionDeclSyntax+DependentMutableSpanZip.swift
// These are just split by functionality but not forming a coherent feature
```

✅ **ACCEPTABLE:**

```swift
// Feature-based organization with + pattern
ExtensionDeclSyntax+Array.swift       // Coherent feature: array operations
FunctionDeclSyntax+MultiLine.swift    // Coherent feature: multi-line formatting
GenericParameterClauseSyntax+WidthAware.swift  // Coherent feature: width-aware formatting
```

**Decision Criteria for `+` Pattern:**

- Does the suffix represent a cohesive feature or functionality?
- Are the extensions in this source file related by purpose, not just by type?
- Would consolidating into a single file make it harder to understand the feature?
- Is the feature substantial enough to warrant its own file?

**When to Use `{TypeName}.swift` (no `+` pattern):**

- Most common case: All extensions for a type in one file
- When extensions don't form distinct features
- When the file would remain manageable (\<400/600 lines) with all extensions

### 13.2.2 File Naming Examples

**Within `InductiveCasePathSyntax` (macro-family-specific):**

- `Sources/InductiveCasePathSyntax/…` — case-path macro helpers only

**Within InductiveKeyPathSyntax (shared):**

- `Sources/InductiveKeyPathSyntax/FunctionDeclSyntax.swift` - Shared `FunctionDeclSyntax` extensions used by 2+ macros
- `Sources/InductiveKeyPathSyntax/ExtensionDeclSyntax.swift` - Shared `ExtensionDeclSyntax` extensions used by all macros

---

## 13.3. Extension Placement Decisions

### 13.3.1 Decision Process for New Extensions

**REQUIRED:** Before creating a new extension, follow this decision tree:

```text
1. Review existing extensions in InductiveKeyPathSyntax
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
   Which macro family uses this extension?
   ├─ Lens / key-path macros → prefer InductiveKeyPathSyntax if shared; else family syntax target
   ├─ Case-path macros → InductiveCasePathSyntax
   └─ Other → Appropriate macro syntax target

4. File placement within target
   ↓
   What type does this extend?
   ↓
   Add to {TypeName}.swift in the target
```

### 13.3.2 Shared vs. Macro-Specific Criteria

**Shared (place in `InductiveKeyPathSyntax`):**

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

- **ASK** before placing in `InductiveKeyPathSyntax`
- Better to start in macro-specific target and move later if needed
- Review usage patterns before making decision

### 13.3.3 Review Existing Extensions

**REQUIRED:** Before creating a new extension:

1. **Search InductiveKeyPathSyntax:** Check if similar functionality exists in shared extensions
2. **Search macro-specific targets:** Check if related macros have similar patterns
3. **Review naming patterns:** Ensure consistency with existing code
4. **Check dependencies:** Verify extension doesn't create circular dependencies

**Tools:**

- Use `grep` to search for similar method names
- Review type extensions in `InductiveKeyPathSyntax` for reusable patterns
- Check macro-specific targets for similar implementations

---

## 13.4. Code Reuse Requirements

### 13.4.1 Reuse Before Create

**CRITICAL:** Always attempt to reuse existing extensions before creating new ones.

**Required Process:**

1. Search `Sources/InductiveKeyPathSyntax/` for existing functionality
2. Search macro-specific syntax targets for similar patterns
3. Evaluate if existing extension can be adapted
4. If reuse is possible, extend existing extension rather than creating duplicate
5. Only create new extension if no suitable reuse option exists

**Examples:**

❌ **PROHIBITED - Duplicate functionality:**

```swift
// In InductiveCasePathSyntax
extension FunctionDeclSyntax {
    var multiLineParameters: FunctionParameterListSyntax { ... }
}

// In another family syntax target — DUPLICATE!
extension FunctionDeclSyntax {
    var multiLineParameters: FunctionParameterListSyntax { ... }
}
```

✅ **REQUIRED - Reuse shared extension:**

```swift
// In InductiveKeyPathSyntax (shared)
extension FunctionDeclSyntax {
    var multiLineParameters: FunctionParameterListSyntax { ... }
}

// Both macros use the shared extension
```

### 13.4.2 Shared Utility Extraction

**REQUIRED:** If similar functionality exists in multiple macro-specific targets, extract to `InductiveKeyPathSyntax`.

**Process:**

1. Identify duplicate or similar extensions across macro targets
2. Determine common interface
3. Create shared extension in `InductiveKeyPathSyntax`
4. Update macro-specific targets to use shared extension
5. Remove duplicates from macro-specific targets

---

## 13.5. Migration Guidelines

### 13.5.1 Moving Extensions Between Targets

**When to Move:**

- Extension is used by additional macros (move to `InductiveKeyPathSyntax`)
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
```

---

## 13.6. Enforcement Checklist

**Before creating a new SwiftSyntax extension:**

- [ ] Searched `InductiveKeyPathSyntax` for existing similar functionality
- [ ] Searched macro-specific syntax targets for similar patterns
- [ ] Determined if extension is macro-specific or shared
- [ ] Confirmed placement target (InductiveKeyPathSyntax or macro-specific)
- [ ] Verified file naming follows `{TypeName}.swift` pattern (or `+{Feature}` pattern if forming coherent feature
  approach)
- [ ] Confirmed extension won't go in `OpticsMacros` target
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

**Scenario:** Need a helper used only by case-path macros.

**Decision:**

- Used exclusively by `@Prism` / case-path macros
- Place in `InductiveCasePathSyntax`
- File: `FunctionDeclSyntax.swift` (consolidate with existing extensions)

**Implementation:**

```swift
// Sources/InductiveCasePathSyntax/FunctionDeclSyntax.swift
extension FunctionDeclSyntax {
    init(casePathHelper ...) { ... }
}
```

### Example 2: Shared Extension

**Scenario:** Need a helper for multi-line parameter formatting.

**Decision:**

- Useful to multiple macros (lens and case-path families)
- Place in `InductiveKeyPathSyntax` target
- File: `FunctionParameterListSyntax.swift` or add to existing file

**Implementation:**

```swift
// Sources/InductiveKeyPathSyntax/FunctionParameterListSyntax.swift
extension FunctionParameterListSyntax {
    var multiLineFormatted: FunctionParameterListSyntax { ... }
}
```

### Example 3: Review Before Create

**Scenario:** Need a helper for extracting type information from generic arguments.

**Decision Process:**

1. Check `InductiveKeyPathSyntax` - find `GenericArgumentClauseSyntax+Extensions.swift`
2. Review existing methods - find similar functionality
3. Reuse existing extension rather than creating duplicate

**Implementation:**

```swift
// Reuse existing in InductiveKeyPathSyntax
let type = genericArgClause.extractedType()  // Existing method
```

---

## 13.8 References

- `swift/macros/` — Macro development standards
- `swift/core/02-CodeOrganization.md` — General code organization
- `Package.swift` — Live target graph (`OpticsMacros`, syntax targets)

---

## Revision History

- **2025-10-31**: Initial version
- **2026-08-02**: Rehome to InductiveKeyPath targets (`OpticsMacros`, `InductiveKeyPathSyntax`)
