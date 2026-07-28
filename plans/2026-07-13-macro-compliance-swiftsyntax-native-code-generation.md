# Plan 2.1 — Macro Compliance: SwiftSyntax-Native Code Generation

> **Landed:** 0.2.1
> **Version target:** `0.2.1`
> **Depends on:** `0.2.0`

---

## Overview

All three macro implementation files (`InductiveMacro.swift`, `PrismAttachedMacro.swift`,
`InductiveAttachedMacro.swift`) build their output code as Swift source strings and inject
those strings into `ExprSyntax`, `DeclSyntax`, and `ExtensionDeclSyntax` via `\(raw:)`
interpolation, violating §4.2.1 (string-based output generation prohibited) and §4.4.7
(static builder functions prohibited). This plan remediates all three files by introducing
an `InductiveKeyPathSyntax` helper target — the equivalent of `CainsSyntax` in the
`compositional-ai/macros` project — and migrating all SwiftSyntax construction into
`init`-on-return-type extensions within that target. The macro implementation files are
reduced to pure orchestration: validation, extraction, and delegation to the syntax helpers.
The generated output must be byte-for-byte identical to the current output; all existing
snapshot tests must pass without modification.

### Compliance state

| File / Target | Plan 2 end state | Plan 2.1 end state |
|---|---|---|
| `InductiveMacro.swift` | `generate()→String`, `ExprSyntax(stringLiteral:)`, raw `DeclSyntax` injection | SwiftSyntax-native — orchestration only |
| `PrismAttachedMacro.swift` | `generateAllCasePathsProperty()→String`, `generatePrismsEnum()→String`, `\(raw:)` injection | SwiftSyntax-native — orchestration only |
| `InductiveAttachedMacro.swift` | `generateNestedStructs()→String`, raw `DeclSyntax` injection; `[ExtensionDeclSyntax].init` §4.4.7-clean but has `\(raw:)` | Fully compliant: §4.2.1 and §4.4.7 both satisfied |
| `InductiveKeyPathSyntax` target | Does not exist | New library target: all SwiftSyntax construction helpers |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- All output generation uses SwiftSyntax node constructors — no `\(raw: someString)` where `someString` is generated source code (§4.2.1)
- All SwiftSyntax construction helpers are `init`s on their return types in `InductiveKeyPathSyntax` (§4.4.7)
- No static builder functions in macro protocol methods or their helpers (§4.4.7)
- Generated code must be byte-for-byte identical to current output — all existing snapshot tests must pass unchanged

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | `InductiveKeyPathSyntax` Target | New library target; Package.swift; `String.upperCamelCased`; `CaseInfo`; `TypeSyntax(dottedName:)` |
| 2 | Freestanding Macro Syntax Helpers | `ExprSyntax(inductiveKeyPath:...)` family; `VariableDeclSyntax(inductiveDecl:...)`; `InductiveMacro.swift` fully remediated |
| 3 | Prism Macro Syntax Helpers | `VariableDeclSyntax(casePathProperty:in:)`; `EnumDeclSyntax(prisms:for:)`; `ExtensionDeclSyntax(casePathable:conformingTo:)`; `PrismAttachedMacro.swift` fully remediated |
| 4 | Inductive Attached Macro Syntax Helpers | `TypeAliasDeclSyntax(publicTypeAlias:to:)`; `StructDeclSyntax(inductiveNode:...)`; updated `[ExtensionDeclSyntax].init(dependentTypesConformance:...)`; `InductiveAttachedMacro.swift` fully remediated |
| 5 | Docs, Skills & CHANGELOG | DocC on public symbols; CHANGELOG entries for all phases |
| 6 | Commit & Tag | `0.2.1` annotated tag |

---

## Architectural Notes

### A — `InductiveKeyPathSyntax` mirrors `CainsSyntax`

In `compositional-ai/macros`, `CainsSyntax` is a standalone library target containing all
SwiftSyntax construction helpers as `init` extensions on return types. The macro
implementation target (`CainsMacros`) depends on `CainsSyntax` and contains only protocol
conformance methods. This plan creates `InductiveKeyPathSyntax` in the same role.

The dependency graph after Phase 1:

```text
InductiveKeyPathMacros  (.macro target)
  ├── InductiveKeyPathSyntax   (new .target — SwiftSyntax helpers)
  ├── SwiftSyntax
  ├── SwiftSyntaxMacros
  ├── SwiftSyntaxBuilder
  └── SwiftDiagnostics / SwiftCompilerPlugin
```

`InductiveKeyPathSyntax` is a library target and is NOT added to the package's `.library`
products — it is an internal build dependency of `InductiveKeyPathMacros` only. All its
declarations are `public` so they are accessible from the macro plugin.

One file per extended type, named `TypeName+Purpose.swift`:

```swift
// Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift
import SwiftSyntax
import SwiftSyntaxBuilder

public extension ExprSyntax {
    init(inductiveKeyPath root: String?, components: [String]) { ... }
}
```

### B — Static builder → init on return type

§4.4.7 requires that code-generation helpers be `init`s on the returned type, not static
functions on the caller or on an unrelated type.

```swift
// Before (§4.4.7 violation):
extension InductiveMacro {
    static func generate(root: String?, components: [String]) -> String { ... }
}
// called as:
return ExprSyntax(stringLiteral: InductiveMacro.generate(root: r, components: c))

// After (compliant):
extension ExprSyntax {
    init(inductiveKeyPath root: String?, components: [String]) { ... }
}
// called as:
return ExprSyntax(inductiveKeyPath: r, components: c)
```

The same pattern applies to every `→ String` builder across the three macro files.

### C — `\(raw:)` String injection → SwiftSyntax node constructors

§4.2.1 requires that output code be constructed as SwiftSyntax AST nodes, not raw strings.
Interpolating a `TypeSyntaxProtocol` node (e.g. `\(type.trimmed)`) is allowed; injecting a
generated `String` via `\(raw: someString)` is not.

```swift
// Before (§4.2.1 violation):
let aliasDecl: DeclSyntax = "public typealias Root = \(raw: rootType)"

// After (compliant):
let aliasDecl = DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Root", to: rootType))
```

The helper `TypeAliasDeclSyntax(publicTypeAlias:to:)` lives in `InductiveKeyPathSyntax`.

### D — `TypeSyntax(dottedName:)` for multi-segment type names

SwiftSyntax does not parse nested type chains (e.g. `\D.Next.Next.region`) into the root
field; it emits only the first identifier as root and leaves the rest as components.
`generate()` addresses this by consuming consecutive uppercase-leading components into an
`effectiveRoot` string like `"D.Next.Next"`. The new SwiftSyntax implementation needs to
convert such strings back to a `TypeSyntax` node:

```swift
// Sources/InductiveKeyPathSyntax/TypeSyntax+DottedName.swift

public extension TypeSyntax {
    init(dottedName name: String) {
        let parts = name.split(separator: ".").map(String.init)
        precondition(!parts.isEmpty)
        var result = TypeSyntax(IdentifierTypeSyntax(name: .identifier(parts[0])))
        for part in parts.dropFirst() {
            result = TypeSyntax(MemberTypeSyntax(baseType: result, name: .identifier(part)))
        }
        self = result
    }
}
```

---

## Phase 1 — `InductiveKeyPathSyntax` Target

### Goal

Scaffold the `InductiveKeyPathSyntax` library target, add the Package.swift change, and
migrate pure-Swift utility code out of the macro implementation files.

### Interfaces

- **Consumes:** Nothing (new target)
- **Produces:** `InductiveKeyPathSyntax` library; `String.upperCamelCased`; `CaseInfo`;
  `TypeSyntax(dottedName:)`

### Prerequisites

Plan 2 Phase 9 (Commit & Tag) complete `[x]`.

### Steps

> **Before Step 1:** Package.swift changes require explicit user approval. Confirm before
> making any edit.

1. In `Package.swift`, add the `InductiveKeyPathSyntax` target immediately before the
   `InductiveKeyPathMacros` target:

   ```swift
   .target(
       name: "InductiveKeyPathSyntax",
       dependencies: [
           .product(name: "SwiftSyntax", package: "swift-syntax"),
           .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
       ],
       swiftSettings: strict
   ),
   ```

   Then add `"InductiveKeyPathSyntax"` to the `InductiveKeyPathMacros` dependencies array:

   ```swift
   .macro(
       name: "InductiveKeyPathMacros",
       dependencies: [
           "InductiveKeyPathSyntax",    // ← add this line
           .product(name: "SwiftSyntax", package: "swift-syntax"),
           // ... existing entries unchanged ...
       ],
       ...
   )
   ```

2. Create `Sources/InductiveKeyPathSyntax/StringUtilities.swift` — canonical source of
   `String.upperCamelCased` and `String.tupleVar(at:)`:

   ```swift
   public extension String {
       var upperCamelCased: String {
           guard !isEmpty else { return self }
           if contains("_") {
               return split(separator: "_")
                   .map { $0.prefix(1).uppercased() + $0.dropFirst() }
                   .joined()
           }
           return prefix(1).uppercased() + dropFirst()
       }

       static func tupleVar(at index: Int) -> String {
           let letters = ["a", "b", "c", "d", "e", "f", "g", "h"]
           return index < letters.count ? letters[index] : "_v\(index)"
       }
   }
   ```

3. In `InductiveMacro.swift`: remove the `extension String { var upperCamelCased }` block
   (lines 258–273) — now provided by `InductiveKeyPathSyntax`.

4. In `PrismAttachedMacro.swift`: update call sites of the private `tupleVar(_:)` function
   to use `String.tupleVar(at:)`. Remove the private `tupleVar(_:)` helper after all call
   sites are updated.

5. Create `Sources/InductiveKeyPathSyntax/CaseInfo.swift`:

   ```swift
   public struct CaseInfo: Sendable {
       public let name: String
       public let valueType: String
       public let paramCount: Int

       public init(name: String, valueType: String, paramCount: Int) {
           self.name = name
           self.valueType = valueType
           self.paramCount = paramCount
       }
   }
   ```

6. In `PrismAttachedMacro.swift`:
   - Replace `private struct PrismCaseInfo` with `import` of `CaseInfo` from
     `InductiveKeyPathSyntax` by updating the `collectCases(from:)` return type from
     `[PrismCaseInfo]` to `[CaseInfo]`.
   - Update all call sites that reference `PrismCaseInfo` to use `CaseInfo`.
   - Remove the `PrismCaseInfo` struct declaration.

7. Create `Sources/InductiveKeyPathSyntax/TypeSyntax+DottedName.swift` (canonical code in
   Architectural Note D above).

### Checklist

- [x] Package.swift change approved by user before edit
- [x] `InductiveKeyPathSyntax` target builds (appears in `BuildProject` with no errors)
- [x] `InductiveKeyPathMacros` imports `InductiveKeyPathSyntax` successfully
- [x] `String.upperCamelCased` available from `InductiveKeyPathSyntax`; removed from `InductiveMacro.swift`
- [x] `String.tupleVar(at:)` available from `InductiveKeyPathSyntax`; private `tupleVar(_:)` removed from `PrismAttachedMacro.swift`
- [x] `CaseInfo` defined in `InductiveKeyPathSyntax`; `PrismCaseInfo` replaced throughout `PrismAttachedMacro.swift`
- [x] `TypeSyntax(dottedName:)` defined in `InductiveKeyPathSyntax`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Freestanding Macro Syntax Helpers

### Goal

Replace all string-based code generation in `InductiveMacro.swift` (both `InductiveMacro`
and `InductiveDeclMacro`) with SwiftSyntax node constructors in `InductiveKeyPathSyntax`.

### Interfaces

- **Consumes:** Phase 1 — `InductiveKeyPathSyntax` target, `TypeSyntax(dottedName:)`
- **Produces:** `ExprSyntax(inductiveKeyPath:root:components:)` family;
  `VariableDeclSyntax(inductiveDecl:name:root:components:access:isStatic:)`;
  `InductiveMacro.swift` containing zero `String`-returning builders and zero
  `ExprSyntax(stringLiteral:)` / `\(raw:)` calls

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Create `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`.

   This file must provide all helpers needed to replace `InductiveMacro.generate()`.
   The helper family mirrors the recursive structure of the original string builder:

   ```swift
   import SwiftSyntax
   import SwiftSyntaxBuilder

   public extension ExprSyntax {
       // Primary entry point — mirrors InductiveMacro.generate(root:components:).
       init(inductiveKeyPath root: String?, components: [String]) {
           precondition(!components.isEmpty)
           // Drain consecutive uppercase-leading components into the effective root
           // (SwiftSyntax emits them as components, not as the root type).
           var effectiveRoot = root
           var props = components
           if root != nil {
               var idx = 0
               while idx < props.count, props[idx].first?.isUppercase == true {
                   effectiveRoot = effectiveRoot.map { "\($0).\(props[idx])" }
                   idx += 1
               }
               props = Array(props[idx...])
           }
           if effectiveRoot != root {
               // Consumed a type prefix: use identity-branch form.
               let anchor = ExprSyntax(identityKeyPath: effectiveRoot!)
               if props.isEmpty {
                   self = ExprSyntax(inductiveKeyPathLeaf: anchor); return
               }
               let tail = props.count == 1
                   ? ExprSyntax(inductiveKeyPathLeaf: ExprSyntax(relativeKeyPath: props[0]))
                   : ExprSyntax(inductiveKeyPath: nil, components: props)
               self = ExprSyntax(inductiveKeyPathBranch: anchor, tail: tail); return
           }
           switch components.count {
           case 1:
               self = ExprSyntax(inductiveKeyPathLeaf: ExprSyntax(absoluteKeyPath: effectiveRoot!, component: components[0]))
           case 2:
               let head = ExprSyntax(absoluteKeyPath: effectiveRoot!, component: components[0])
               let tail = ExprSyntax(inductiveKeyPathLeaf: ExprSyntax(relativeKeyPath: components[1]))
               self = ExprSyntax(inductiveKeyPathBranch: head, tail: tail)
           default:
               let head = ExprSyntax(absoluteKeyPath: effectiveRoot!, component: components[0])
               let tail = ExprSyntax(inductiveKeyPath: nil, components: Array(components.dropFirst()))
               self = ExprSyntax(inductiveKeyPathBranch: head, tail: tail)
           }
       }
   }

   extension ExprSyntax {
       // InductiveKeyPath(keyPath: <anchorExpr>)
       init(inductiveKeyPathLeaf anchor: ExprSyntax) {
           self = ExprSyntax(FunctionCallExprSyntax(
               calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                   baseName: .identifier("InductiveKeyPath")
               )),
               leftParen: .leftParenToken(),
               arguments: LabeledExprListSyntax([
                   LabeledExprSyntax(
                       label: .identifier("keyPath"),
                       colon: .colonToken(trailingTrivia: .space),
                       expression: anchor
                   )
               ]),
               rightParen: .rightParenToken()
           ))
       }

       // InductiveKeyPath(<head>, <tail>)
       init(inductiveKeyPathBranch head: ExprSyntax, tail: ExprSyntax) {
           self = ExprSyntax(FunctionCallExprSyntax(
               calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                   baseName: .identifier("InductiveKeyPath")
               )),
               leftParen: .leftParenToken(),
               arguments: LabeledExprListSyntax([
                   LabeledExprSyntax(
                       expression: head,
                       trailingComma: .commaToken(trailingTrivia: .space)
                   ),
                   LabeledExprSyntax(expression: tail)
               ]),
               rightParen: .rightParenToken()
           ))
       }

       // \Root.prop
       init(absoluteKeyPath root: String, component: String) {
           self = ExprSyntax(KeyPathExprSyntax(
               root: TypeSyntax(dottedName: root),
               components: KeyPathComponentListSyntax([
                   KeyPathComponentSyntax(
                       period: .periodToken(),
                       component: .property(KeyPathPropertyComponentSyntax(
                           declName: DeclReferenceExprSyntax(baseName: .identifier(component))
                       ))
                   )
               ])
           ))
       }

       // \.prop
       init(relativeKeyPath component: String) {
           self = ExprSyntax(KeyPathExprSyntax(
               components: KeyPathComponentListSyntax([
                   KeyPathComponentSyntax(
                       period: .periodToken(),
                       component: .property(KeyPathPropertyComponentSyntax(
                           declName: DeclReferenceExprSyntax(baseName: .identifier(component))
                       ))
                   )
               ])
           ))
       }

       // \Root.self  (identity path for type-prefix-consumed form)
       init(identityKeyPath root: String) {
           self = ExprSyntax(KeyPathExprSyntax(
               root: TypeSyntax(dottedName: root),
               components: KeyPathComponentListSyntax([
                   KeyPathComponentSyntax(
                       period: .periodToken(),
                       component: .property(KeyPathPropertyComponentSyntax(
                           declName: DeclReferenceExprSyntax(baseName: .identifier("self"))
                       ))
                   )
               ])
           ))
       }

       // fatalError()  — replaces ExprSyntax(stringLiteral: "fatalError()")
       static var fatalErrorPlaceholder: ExprSyntax {
           ExprSyntax(FunctionCallExprSyntax(
               calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                   baseName: .identifier("fatalError")
               )),
               leftParen: .leftParenToken(),
               arguments: LabeledExprListSyntax([]),
               rightParen: .rightParenToken()
           ))
       }
   }
   ```

2. Create `Sources/InductiveKeyPathSyntax/VariableDeclSyntax+InductiveDecl.swift`:

   ```swift
   import SwiftSyntax

   public extension VariableDeclSyntax {
       /// Builds `[access] [static] let name = InductiveKeyPath(...)`.
       init(inductiveDecl name: String, root: String, components: [String], access: String, isStatic: Bool) {
           var modifiers = DeclModifierListSyntax([])
           if !access.isEmpty && access != "internal" {
               modifiers = modifiers.appending(
                   DeclModifierSyntax(name: .identifier(access, trailingTrivia: .space))
               )
           }
           if isStatic {
               modifiers = modifiers.appending(
                   DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space))
               )
           }
           self.init(
               modifiers: modifiers,
               bindingSpecifier: .keyword(.let, trailingTrivia: .space),
               bindings: PatternBindingListSyntax([
                   PatternBindingSyntax(
                       pattern: IdentifierPatternSyntax(identifier: .identifier(name)),
                       initializer: InitializerClauseSyntax(
                           equals: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                           value: ExprSyntax(inductiveKeyPath: root, components: components)
                       )
                   )
               ])
           )
       }
   }
   ```

3. In `InductiveMacro.swift`, `InductiveMacro.expansion(of:in:)`:
   - Replace every `ExprSyntax(stringLiteral: "fatalError()")` with `.fatalErrorPlaceholder`
   - Replace `return ExprSyntax(stringLiteral: generate(root: rootType, components: components))` with:

     ```swift
     return ExprSyntax(inductiveKeyPath: rootType, components: components)
     ```

4. In `InductiveMacro.swift`, `InductiveDeclMacro.expansion(of:in:)`:
   - Replace the call to `InductiveMacro.generate(...)` and the raw `DeclSyntax` injection at line 251 with:

     ```swift
     let decl = VariableDeclSyntax(
         inductiveDecl: name, root: rootType, components: components,
         access: accessPrefix.trimmingCharacters(in: .whitespaces),
         isStatic: isStatic
     )
     return [DeclSyntax(decl)]
     ```

   - Remove `let bindingKeyword` — no longer needed.

5. Remove the `// MARK: - Code generation` extension block (the `static func generate(...)` method)
   from `InductiveMacro.swift`. The file should contain no `→ String` builders after this step.

### Checklist

- [x] `ExprSyntax+InductiveKeyPath.swift` created in `InductiveKeyPathSyntax`
- [x] `VariableDeclSyntax+InductiveDecl.swift` created in `InductiveKeyPathSyntax`
- [x] `static func generate(root:components:)` removed from `InductiveMacro.swift`
- [x] All `ExprSyntax(stringLiteral:)` calls removed from `InductiveMacro.swift`
- [x] `DeclSyntax("\(raw: ...)...")` injection removed from `InductiveDeclMacro`
- [x] All existing snapshot tests in `InductiveMacroTests` pass without modification
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Prism Macro Syntax Helpers

### Goal

Replace all string-based code generation in `PrismAttachedMacro.swift` with SwiftSyntax
node constructors in `InductiveKeyPathSyntax`.

### Interfaces

- **Consumes:** Phase 2 — `ExprSyntax` helpers; `CaseInfo`
- **Produces:** `VariableDeclSyntax(casePathProperty:in:)`;
  `EnumDeclSyntax(prisms:for:)`;
  `ExtensionDeclSyntax(casePathable:conformingTo:)`;
  `PrismAttachedMacro.swift` containing zero `→ String` builders and zero `\(raw:)` injection

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Create `Sources/InductiveKeyPathSyntax/VariableDeclSyntax+CasePath.swift`.

   The `generateAllCasePathsProperty(typeName:caseInfo:)` method currently builds a
   `public var caseName: AnyCasePath<TypeName, ValueType> { AnyCasePath(embed:extract:) }`
   property as a String. Replace with:

   ```swift
   public extension VariableDeclSyntax {
       /// Builds `public var caseName: AnyCasePath<TypeName, ValueType> { ... }`.
       init(casePathProperty info: CaseInfo, typeName: String) throws {
           // Build embed and extract closures as ClosureExprSyntax nodes.
           // Build AnyCasePath(embed:extract:) call as FunctionCallExprSyntax.
           // Build the property as a computed var with the getter returning that call.
           // All nodes constructed via SwiftSyntax API — no \(raw:) injection.
           // Reference §4.2.1 and CainsSyntax ClosureExprSyntax patterns during implementation.
           ...
       }
   }
   ```

2. Create `Sources/InductiveKeyPathSyntax/EnumDeclSyntax+Prisms.swift`.

   The `generatePrismsEnum(typeName:cases:)` method builds the `Prisms` enum. Replace with:

   ```swift
   public extension EnumDeclSyntax {
       /// Builds `public enum Prisms { ... }` containing static InductiveCasePath leaves
       /// and PrismTypes node structs for all cases.
       init(prisms cases: [CaseInfo], for typeName: String) throws {
           // Build each enum member as a DeclSyntax node.
           // Build the EnumDeclSyntax with a MemberBlockSyntax.
           // All nodes constructed via SwiftSyntax API — no \(raw:) injection.
           ...
       }
   }
   ```

3. Create `Sources/InductiveKeyPathSyntax/ExtensionDeclSyntax+CasePathable.swift`.

   The `ExtensionDeclSyntax("""extension \(type.trimmed): CasePathable { \(raw: allCasePathsBody) }""")`
   block in `PrismAttachedMacro` injects a raw String for the `AllCasePaths` body.
   Replace with:

   ```swift
   public extension ExtensionDeclSyntax {
       /// Builds `extension TypeName: CasePathable { public struct AllCasePaths { ... } ... }`.
       init(casePathable cases: [CaseInfo], conformingTo type: some TypeSyntaxProtocol) throws {
           // Build AllCasePaths members via VariableDeclSyntax(casePathProperty:in:).
           // Build AllCasePaths struct as StructDeclSyntax with a MemberBlockSyntax.
           // Build extension body with allCasePaths static property.
           // Build ExtensionDeclSyntax(extendedType:inheritanceClause:memberBlock:).
           // All nodes constructed via SwiftSyntax API — no \(raw:) injection.
           ...
       }
   }
   ```

4. In `PrismAttachedMacro.swift`, `ExtensionMacro.expansion(...)`:
   - Replace the `allCasePathsBody` string-building and `ExtensionDeclSyntax("""...\(raw:)...""")`
     block with:

     ```swift
     return try [ExtensionDeclSyntax(casePathable: cases, conformingTo: type)]
     ```

   - Remove `generateAllCasePathsProperty(typeName:caseInfo:)`.
   - Remove `collectAllCasePathsBody(cases:typeName:)` if present.

5. In `PrismAttachedMacro.swift`, `MemberMacro.expansion(...)`:
   - Replace the `generatePrismsEnum(...)` call and `DeclSyntax("\(raw: prismsSource)")` with:

     ```swift
     let prismsDecl = try DeclSyntax(EnumDeclSyntax(prisms: cases, for: typeName))
     return [prismsDecl]
     ```

   - Remove `generatePrismsEnum(typeName:cases:)`.

### Checklist

- [x] `VariableDeclSyntax+CasePath.swift` created in `InductiveKeyPathSyntax`
- [x] `EnumDeclSyntax+Prisms.swift` created in `InductiveKeyPathSyntax`
- [x] `ExtensionDeclSyntax+CasePathable.swift` created in `InductiveKeyPathSyntax`
- [x] `generateAllCasePathsProperty(typeName:caseInfo:)` removed from `PrismAttachedMacro.swift`
- [x] `generatePrismsEnum(typeName:cases:)` removed from `PrismAttachedMacro.swift`
- [x] `\(raw: allCasePathsBody)` injection removed from `PrismAttachedMacro.swift`
- [x] `DeclSyntax("\(raw: prismsSource)")` injection removed from `PrismAttachedMacro.swift`
- [x] All existing snapshot tests in `InductiveMacroTests` pass without modification
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Inductive Attached Macro Syntax Helpers

### Goal

Replace all remaining string-based code generation in `InductiveAttachedMacro.swift` with
SwiftSyntax node constructors in `InductiveKeyPathSyntax`. This includes both the two raw
`DeclSyntax` injections in the `MemberMacro` expansion and the `\(raw:)` injections inside
the existing (§4.4.7-compliant) `[ExtensionDeclSyntax].init(dependentTypesConformance:...)`.

### Interfaces

- **Consumes:** Phases 2–3 helpers
- **Produces:** `TypeAliasDeclSyntax(publicTypeAlias:to:)`;
  `StructDeclSyntax(inductiveNode:...)`;
  updated `[ExtensionDeclSyntax].init(dependentTypesConformance:...)` with zero `\(raw:)`;
  `InductiveAttachedMacro.swift` fully §4.2.1- and §4.4.7-compliant

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Create `Sources/InductiveKeyPathSyntax/TypeAliasDeclSyntax+InductiveTypes.swift`:

   ```swift
   import SwiftSyntax

   public extension TypeAliasDeclSyntax {
       /// `public typealias Name = TypeName`
       init(publicTypeAlias name: String, to typeName: String) {
           self.init(
               modifiers: DeclModifierListSyntax([
                   DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space))
               ]),
               name: .identifier(name),
               initializer: TypeInitializerClauseSyntax(
                   equals: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                   value: TypeSyntax(dottedName: typeName)
               )
           )
       }
   }
   ```

2. In `InductiveAttachedMacro.swift`, `MemberMacro.expansion(...)`:
   - Replace `let aliasDecl: DeclSyntax = "public typealias Root = \(raw: rootType)"` with:

     ```swift
     let aliasDecl = DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Root", to: rootType))
     ```

3. Create `Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift`.

   The `generateNestedStructs(root:allComponents:structNames:depth:...)` method builds
   the nested `DependentTypes, InductiveTypes, OpticPathTypes, LensTypes`-conforming struct
   hierarchy as a String. Replace with a recursive `StructDeclSyntax` init that builds
   every member as a SwiftSyntax node:

   ```swift
   import SwiftSyntax
   import SwiftSyntaxBuilder

   public extension StructDeclSyntax {
       /// Recursively builds the nested struct at `depth`, along with all descendants.
       ///
       /// Mirrors `InductiveAttachedMacro.generateNestedStructs(...)` exactly;
       /// the generated source must be identical.
       init(
           inductiveNode structNames: [String],
           depth: Int,
           root: String,
           allComponents: [String],
           parentNavStructName: String,
           accumulatedStepExprs: [ExprSyntax]
       ) throws {
           let name = structNames[depth]
           let isLeaf = depth == structNames.count - 1
           // Build typealiases, step, value, components, optional child struct
           // as individual DeclSyntax nodes, then assemble into MemberBlockSyntax.
           // Recursive call for depth + 1 produces the nested child StructDeclSyntax.
           // All nodes constructed via SwiftSyntax API — no \(raw:) injection.
           // Reference §4.2.1 and the descriptive comment block above
           // `generateNestedStructs` in InductiveAttachedMacro.swift for the exact
           // member layout at each depth.
           ...
       }
   }
   ```

4. In `InductiveAttachedMacro.swift`, `MemberMacro.expansion(...)`:
   - Replace the `generateNestedStructs(...)` call and `DeclSyntax("\(raw: structSource)")` with:

     ```swift
     let structDecl = try DeclSyntax(StructDeclSyntax(
         inductiveNode: structNames,
         depth: 0,
         root: rootType,
         allComponents: components,
         parentNavStructName: outerStructName,
         accumulatedStepExprs: []
     ))
     return [aliasDecl, structDecl]
     ```

   - Remove `generateNestedStructs(...)` from the file.
   - Remove the `// swiftlint:disable:next function_parameter_count` comment — the static
     builder being silenced is gone.

5. In `InductiveAttachedMacro.swift`, `[ExtensionDeclSyntax].init(dependentTypesConformance:...)`:

   This init is §4.4.7-compliant (init on return type) but still has §4.2.1 violations:
   - `\(raw: rootAlias).self\(raw: keyPathLine)` in the `value` property
   - `\(raw: rootAlias)` in the `Predecessor` typealias
   - `\(raw: nextTypeName)` in the `Next` typealias
   - `\\(raw: rootAlias).self` in the `step` property

   Replace the multiline string body with individual node-constructed members assembled
   into a `MemberBlockSyntax`. Key nodes:

   ```swift
   // public static let value = \Root.self
   DeclSyntax(VariableDeclSyntax(
       modifiers: [.public, .static],
       bindingSpecifier: .keyword(.let),
       bindings: [PatternBindingSyntax(
           pattern: IdentifierPatternSyntax(identifier: .identifier("value")),
           initializer: InitializerClauseSyntax(
               value: ExprSyntax(identityKeyPath: rootAlias)
           )
       )]
   ))

   // public static let keyPath = \RootAlias.a.b  (conditional — only when compParts non-empty)
   // Omit from MemberBlockSyntax when compParts.isEmpty.

   // public typealias Predecessor = rootAlias
   DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Predecessor", to: rootAlias))

   // public typealias Next = nextTypeName
   DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Next", to: nextTypeName))

   // public typealias Value = D.Value
   DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Value", to: "D.Value"))
   ```

   Build the `keyPath` member and the `step` / `components` members analogously.
   Assemble into `ExtensionDeclSyntax(extendedType:inheritanceClause:memberBlock:)`.

### Checklist

- [x] `TypeAliasDeclSyntax+InductiveTypes.swift` created in `InductiveKeyPathSyntax`
- [x] `StructDeclSyntax+InductiveNode.swift` created in `InductiveKeyPathSyntax`
- [x] `generateNestedStructs(...)` removed from `InductiveAttachedMacro.swift`
- [x] `DeclSyntax("\(raw: structSource)")` injection removed
- [x] `DeclSyntax("public typealias Root = \(raw: rootType)")` injection removed
- [x] All `\(raw: ...)` injections removed from `[ExtensionDeclSyntax].init(dependentTypesConformance:...)`
- [x] `[ExtensionDeclSyntax].init(dependentTypesConformance:...)` uses `ExtensionDeclSyntax(extendedType:inheritanceClause:memberBlock:)`
- [x] All existing snapshot tests in `InductiveMacroTests` pass without modification
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Docs, Skills & CHANGELOG

### Goal

Add DocC comments to all new public symbols in `InductiveKeyPathSyntax`, confirm no
Vision.md corrections are needed, and add CHANGELOG entries for all phases.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Audit `Sources/InductiveKeyPathSyntax/` — every `public` declaration must have a
   one-line DocC comment explaining what output it generates. The init in
   `VariableDeclSyntax+CasePath.swift` and `StructDeclSyntax+InductiveNode.swift` are
   the most complex and warrant slightly fuller comments explaining the output form.

2. Confirm no Vision.md corrections needed — this plan changes macro internals only,
   not the public optics API.

3. Confirm no new skills are required — no new plan patterns are introduced.

4. Add a CHANGELOG entry for each phase (Phases 1–5) below `## [Unreleased]`.

5. Update the Evolution series progress table at the bottom of CHANGELOG.md.

### Checklist

- [x] All `public` symbols in `InductiveKeyPathSyntax` have DocC comments
- [x] Vision.md verified: no stale type names introduced by this plan
- [x] CHANGELOG entries added for Phases 1–5
- [x] Evolution table updated
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Commit & Tag

### Goal

Create the `0.2.1` release commit and annotated tag.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Invoke the `git-commit` skill with:
   - Files: all files changed by Phase 5 (CHANGELOG.md, Plan2.1.md)
   - Title: `Plan 2.1 · Phase 6 — Commit & Tag`
   - Body: 2–4 sentences summarising what Plan 2.1 delivered

4. Tag:

   ```bash
   git tag -a 0.2.1 -m "Plan 2.1 complete — macro compliance: SwiftSyntax-native code generation"
   git log --oneline -1
   ```

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Tag `0.2.1` on HEAD
- [x] `git describe --tags HEAD` == `0.2.1`
