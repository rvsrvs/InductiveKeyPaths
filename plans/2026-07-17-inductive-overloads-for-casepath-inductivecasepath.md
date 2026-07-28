# Plan 2.4 — `#inductive` Overloads for CasePath → InductiveCasePath

> **Landed:** 0.2.4
> **Version target:** `0.2.4`
> **Depends on:** `0.2.3`

---

## Overview

Plan 2.4 adds `#inductive` macro overloads that construct `InductiveCasePath` and
`AnyInductiveCasePath` values from CasePath literals (e.g. `\Root.Cases.caseName`),
mirroring the lens-side `#inductive(\Root.property)` added in Plan 2.3. Swift's type
checker disambiguates the overloads because `CasePath<Root, Value>` =
`KeyPath<Case<Root>, Case<Value>>` is type-distinct from `KeyPath<Root, Value>`.
The plan also introduces `AnyInductiveCasePath<Root, Value>`, the Next-erased prism-side
wrapper parallel to `AnyInductiveKeyPath`.

### Delivered vs. deferred

| | Plan 2.3 end state | Plan 2.4 end state |
|---|---|---|
| Lenses | `#inductive(KeyPath)` → `InductiveKeyPath` or `AnyInductiveKeyPath` | unchanged |
| Prisms | Manual `InductiveCasePath(...)` constructors only | `#inductive(CasePath)` → `InductiveCasePath` or `AnyInductiveCasePath` |
| Traversals | deferred | deferred |
| Mixed algebra | deferred | deferred (with intent to support; see Non-Goals) |

### Unchanged behaviors

All existing `InductiveCasePath` runtime types, `@Prism` macro, `#inductive(KeyPath)` call-sites,
`AnyInductiveKeyPath` usage, and all passing tests remain byte-for-byte identical after this plan.
No manual `InductiveCasePath` initializers are deprecated or removed.
`Package.swift` external dependencies are unchanged.

---

## Non-Goals

- **Mixed-optic `#inductive`** spanning both KeyPath and CasePath in one expression — deferred to a
  future plan; architectural intent is to support this eventually (both are KeyPaths under the hood,
  so the mechanism is clear, but the expansion logic is independent for now).
- `#inductive` support for non-`CasePathable` intermediate types — documented as a known limitation;
  multi-hop paths require every intermediate enum to carry a `@Prism` or manual `CasePathable`
  conformance so that `\IntermediateType.Cases.caseName` resolves.
- Traversal or Affine optic macro variants.
- Deprecation or removal of any existing public symbol.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Overload ambiguity when `Root == Case<Something>` (both macro overloads match) | Low | Expansion tests with `Case<X>` as an explicit root; add a named parameter `casePath:` to break the tie if ambiguity surfaces |
| `AnyInductiveCasePath` Sendable violation under strict concurrency (stored closures) | Med | `@unchecked Sendable` with a `// swiftlint:disable:next no_unchecked_sendable` comment — same pattern as `InductiveCasePath` and `AnyInductiveKeyPath`; plan documents the exception in Phase 1 |
| `Cases` prefix heuristic misfires for unusual SwiftSyntax parse-tree shapes | Low | Expansion tests cover: 1-hop, 2-hop, 3-hop, and a path with no `Cases` prefix (error case) |
| `TestFixtures` needs `InductiveCasePath` dependency added to `Package.swift` | Low | Phase 5 requires explicit user approval before any `Package.swift` edit |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No `@escaping` closures outside macro targets (see `coding-standards`); `AnyInductiveCasePath._preview`/`_review` are an approved exception — see Decision Log D3 for rationale
- No force unwraps in new production code (existing `InductiveCasePath.review` force casts are
  grandfathered — do not touch them)
- `@unchecked Sendable` requires `// swiftlint:disable:next no_unchecked_sendable` and an inline
  comment documenting why it is safe
- `#inductive` macro name is immutable — no `#prism`, `#casePath`, or `#lens` alternatives

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Omitted — working tree was clean at `0.2.3` tag |
| 1 | `AnyInductiveCasePath` Runtime Type | New `AnyInductiveCasePath<Root, Value>` struct in `InductiveCasePath` target |
| 2 | `ExprSyntax+InductiveCasePath` Code-Gen Helpers | New file in `InductiveCasePathSyntax` with leaf / two-hop / branch init helpers |
| 3 | Macro Types and Declarations | `InductiveCasePathMacro` + `AnyInductiveCasePathMacro` in `OpticsMacros`; two new `#inductive` overloads in `InductiveCasePath/Macros.swift`; registered in `Plugin.swift` |
| 4 | Macro Expansion Tests | `CasePathExpansionTests.swift` in `InductiveMacroTests` |
| 5 | Runtime + Law Tests | Enum fixtures added to `TestFixtures`; `InductiveCasePathMacroTests.swift` added to `InductiveCasePathTests` |
| 6 | `InductiveCasePathExamples` Update | All examples rewritten to use `#inductive`; mirrors `InductiveKeyPathExamples` structure |
| 7 | Exports, Docs, CHANGELOG | Public API audit, DocC, Vision.md macro narrative, CHANGELOG |
| 8 | Commit & Tag | `0.2.4` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Reuse `#inductive` name | Avoids jargon; emphasises the lifting mechanism, not the optic type | `#prism`, `#casePath`, overloaded `#inductive` | Overloaded `#inductive`; Swift type checker disambiguates via parameter type |
| D2 | Code-gen helpers in `InductiveCasePathSyntax` | Mirrors the `InductiveKeyPathSyntax` / `InductiveCasePathSyntax` split already in `Package.swift` | Single helpers module, helpers in `OpticsMacros` directly | Separate module; each syntax module owns the helpers for its optic family |
| D3 | `AnyInductiveCasePath` stores closures, not existential | `InductiveCasePath` is an enum; there is no single `casePath` property to extract | Store `any InductiveCasePathElement` existential, store raw closures, store a single CasePath | Raw closures (`(Root) -> Value?` and `(Value) -> Root`) captured at init; `@unchecked Sendable` |
| D4 | `Cases` prefix drain produces the CasePath anchor | SwiftSyntax emits `\Root.Cases.caseName` as root=`Root`, components=[`Cases`, `caseName`]; draining `Cases` yields effectiveRoot=`Root.Cases` = `Case<Root>` | Parse type annotations at call site, require typed annotation, drain uppercase prefix | Drain uppercase prefix (reuses logic already in `ExprSyntax(inductiveKeyPath:components:)`); absolute head key path `\Root.Cases.caseName`, relative tail `\.caseName` |

### D1 — Overloaded `#inductive` name

Both the existing `InductiveKeyPath/Macros.swift` and the new `InductiveCasePath/Macros.swift`
declare overloads of the same free macro `inductive`. Swift selects the correct overload based on
the argument type:

```swift
// Resolves to InductiveMacro (KeyPath overload)
let lens: InductiveKeyPath<_, Parent1, _> = #inductive(\GrandParent.parent1.base1)

// Resolves to InductiveCasePathMacro (CasePath overload)
// CasePath<Root, Value> = KeyPath<Case<Root>, Case<Value>>; Root ≠ Case<Root>
let prism: InductiveCasePath<_, Branch1, _> = #inductive(\Root1.Cases.branch.left)

// Next-erased variants use the return-type annotation to select the overload
let anyLens  = #inductive(\GrandParent.parent1)   // AnyInductiveKeyPath
let anyPrism = #inductive(\Root1.Cases.branch)    // AnyInductiveCasePath
```

### D2 — Code-gen helpers in `InductiveCasePathSyntax`

`ExprSyntax+InductiveCasePath.swift` lives in `InductiveCasePathSyntax` (parallel to
`ExprSyntax+InductiveKeyPath.swift` in `InductiveKeyPathSyntax`). `OpticsMacros` already depends
on `InductiveCasePathSyntax`; no `Package.swift` changes needed.

```swift
// Leaf: InductiveCasePath(casePath: \Root.Cases.x, name: "x")
init(inductiveCasePathLeaf anchor: ExprSyntax, name: String)

// Two-hop: InductiveCasePath(\Root.Cases.x, name: "x", \.y, name: "y")
init(inductiveCasePathTwoHops head: ExprSyntax, headName: String,
     tailKey: ExprSyntax, tailName: String)

// Branch: InductiveCasePath(\Root.Cases.x, name: "x", <tail>)
init(inductiveCasePathBranch head: ExprSyntax, headName: String, tail: ExprSyntax)
```

### D3 — `AnyInductiveCasePath` stores closures

Unlike `AnyInductiveKeyPath`, which stores `keyPath: KeyPath<Root, Value>` directly, there is no
analogous single value for the prism side. Closures captured at init are simple, testable, and
efficient for the call patterns (preview / review per enum root value):

```swift
// swiftlint:disable:next no_unchecked_sendable
public struct AnyInductiveCasePath<Root, Value>: Equatable, Hashable, @unchecked Sendable {
    // @unchecked: (Root) -> Value? and (Value) -> Root are not Sendable; safety
    // is guaranteed by immutability — closures are set once at init and never mutated.
    public let componentKeyPaths: [String]
    private let _preview: (Root) -> Value?
    private let _review: (Value) -> Root

    public init(_ icp: some InductiveCasePathElement<Root, Value>) {
        self.componentKeyPaths = icp.componentKeyPaths
        self._preview = icp.preview
        self._review = icp.review
    }

    public func preview(_ root: Root) -> Value? { _preview(root) }
    public func review(_ value: Value) -> Root { _review(value) }
}
```

### D4 — `Cases` prefix drain

`ExprSyntax(inductiveCasePath:components:)` re-uses the uppercase-drain logic from the key path
side. When the first component is `Cases` (or any uppercase-leading component), it is merged into
the effective root. The resulting anchor key path is expressed as an absolute key path to
`Root.Cases`:

```text
#inductive(\Root1.Cases.branch.left)
  → root = "Root1", components = ["Cases", "branch", "left"]
  → drain "Cases" → effectiveRoot = "Root1.Cases", remaining = ["branch", "left"]
  → anchor = \Root1.Cases.branch  (absolute, two-component)
  → tail   = \.left               (relative; Swift resolves via @dynamicMemberLookup on Case<Branch1>)
  → InductiveCasePath(\Root1.Cases.branch, name: "branch", \.left, name: "left")
```

---

## Phase 1 — `AnyInductiveCasePath` Runtime Type

### Goal

Add `AnyInductiveCasePath<Root, Value>` to the `InductiveCasePath` target — a Next-erased wrapper
parallel to `AnyInductiveKeyPath` that conforms to `InductiveCasePathElement`.

### Interfaces

- **Consumes:** `InductiveCasePathElement` protocol (already in `InductiveCasePath.swift`)
- **Produces:** `AnyInductiveCasePath<Root, Value>: InductiveCasePathElement, Equatable, Hashable`

### Prerequisites

Plan 2.3 Phase 8 (Commit & Tag `0.2.3`) complete `[x]`.

### Steps

1. Create `Sources/InductiveCasePath/AnyInductiveCasePath.swift`:

   ```swift
   import TypeFamilies

   // MARK: - AnyInductiveCasePath

   /// A type-erased `InductiveCasePathElement` that drops the `Next` type parameter.
   ///
   /// Use when the intermediate type is irrelevant — e.g. for local bindings via
   /// `let x = #inductive(\Root.Cases.caseName)` without a `Next` annotation.
   /// Equality and hashing are extensional: based on `componentKeyPaths`.
   ///
   /// `@unchecked Sendable` is required because the stored closures are not
   /// unconditionally Sendable. Safety is guaranteed by immutability — closures
   /// are set once at `init` and are never mutated.
   // swiftlint:disable:next no_unchecked_sendable
   public struct AnyInductiveCasePath<Root, Value>: Equatable, Hashable, @unchecked Sendable {
       public let componentKeyPaths: [String]
       private let _preview: (Root) -> Value?
       private let _review: (Value) -> Root

       public init(_ icp: some InductiveCasePathElement<Root, Value>) {
           self.componentKeyPaths = icp.componentKeyPaths
           self._preview = icp.preview
           self._review = icp.review
       }

       public func preview(_ root: Root) -> Value? { _preview(root) }
       public func review(_ value: Value) -> Root { _review(value) }

       public static func == (lhs: Self, rhs: Self) -> Bool {
           lhs.componentKeyPaths == rhs.componentKeyPaths
       }

       public func hash(into hasher: inout Hasher) {
           for name in componentKeyPaths { hasher.combine(name) }
       }
   }

   extension AnyInductiveCasePath: InductiveCasePathElement {
       public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
           componentKeyPaths == other.componentKeyPaths
       }
   }

   // MARK: - Cross-type equality

   public func == <Root, Next, Value>(
       lhs: AnyInductiveCasePath<Root, Value>,
       rhs: InductiveCasePath<Root, Next, Value>
   ) -> Bool {
       lhs.componentKeyPaths == rhs.componentKeyPaths
   }

   public func == <Root, Next, Value>(
       lhs: InductiveCasePath<Root, Next, Value>,
       rhs: AnyInductiveCasePath<Root, Value>
   ) -> Bool {
       lhs.componentKeyPaths == rhs.componentKeyPaths
   }
   ```

2. Verify `Equatable` and `Hashable` conformances compile — `AnyInductiveCasePath` declares
   `: Equatable, Hashable` in the struct conformance list; the explicit `==` and `hash(into:)`
   implementations satisfy those protocols. `InductiveCasePathElement` conformance is
   declared in the separate `extension` block below.

### Checklist

- [x] `Sources/InductiveCasePath/AnyInductiveCasePath.swift` created
- [x] `AnyInductiveCasePath` conforms to `InductiveCasePathElement`, `Equatable`, `Hashable`
- [x] Cross-type `==` operators present for `AnyInductiveCasePath` ↔ `InductiveCasePath`
- [x] `XcodeRefreshCodeIssuesInFile` clean on `AnyInductiveCasePath.swift`
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — `ExprSyntax+InductiveCasePath` Code-Gen Helpers

### Goal

Add `Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift` with the SwiftSyntax
construction helpers for leaf, two-hop, and branch `InductiveCasePath` initializer calls — parallel
to `ExprSyntax+InductiveKeyPath.swift`.

### Interfaces

- **Consumes:** `SwiftSyntax`, `ExprSyntax`; from `InductiveKeyPathSyntax`: `ExprSyntax(identityKeyPath:)` (public), `ExprSyntax(absoluteKeyPath:component:)` (must be `public` — see Step 1), `ExprSyntax(relativeKeyPath:)` (must be `public` — see Step 1), `ExprSyntax.fatalErrorPlaceholder`
- **Produces:** `ExprSyntax.init(inductiveCasePath:components:)` and three internal helpers (leaf, twoHops, branch)

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. In `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`, verify that
   `ExprSyntax(relativeKeyPath:)` and the single-component `ExprSyntax(absoluteKeyPath:component:)`
   are declared in a `public extension ExprSyntax` block. If they are in an `internal extension`,
   promote them to `public` — they are required by `InductiveCasePathSyntax`, which is a separate
   module and cannot see `internal` declarations.

2. Create `Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift`:

   ```swift
   import InductiveKeyPathSyntax
   import SwiftSyntax

   public extension ExprSyntax {
       /// Builds an `InductiveCasePath(...)` expression from a root type name and
       /// the post-drain component list (already stripped of the `Cases` prefix).
       ///
       /// Mirrors `ExprSyntax(inductiveKeyPath:components:)` but emits
       /// `InductiveCasePath` initializer calls and uses `\Root.Cases.caseName`
       /// as the anchor rather than `\Root.caseName`.
       init(inductiveCasePath root: String?, components: [String]) {
           precondition(!components.isEmpty)
           // Drain uppercase-leading components (e.g. "Cases") into the effective root.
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
           // Build the head anchor key path.
           let head: ExprSyntax
           if let er = effectiveRoot {
               // Absolute: \Root.Cases.caseName — props[0] is the first case name.
               guard !props.isEmpty else {
                   self = ExprSyntax(inductiveCasePathLeaf:
                       ExprSyntax(identityKeyPath: er), name: "self")
                   return
               }
               head = ExprSyntax(absoluteKeyPath: er, component: props[0])
           } else {
               head = ExprSyntax(relativeKeyPath: props[0])
           }
           switch props.count {
               case 0:
                   self = ExprSyntax(inductiveCasePathLeaf:
                       ExprSyntax(identityKeyPath: effectiveRoot ?? ""), name: "self")
               case 1:
                   self = ExprSyntax(inductiveCasePathLeaf: head, name: props[0])
               case 2:
                   self = ExprSyntax(
                       inductiveCasePathTwoHops: head,
                       headName: props[0],
                       tailKey: ExprSyntax(relativeKeyPath: props[1]),
                       tailName: props[1]
                   )
               default:
                   self = ExprSyntax(
                       inductiveCasePathBranch: head,
                       headName: props[0],
                       tail: ExprSyntax(inductiveCasePath: nil, components: Array(props.dropFirst()))
                   )
           }
       }
   }

   // MARK: - Internal syntax helpers

   extension ExprSyntax {
       // InductiveCasePath(casePath: <anchor>, name: "<name>")
       init(inductiveCasePathLeaf anchor: ExprSyntax, name: String) {
           self = ExprSyntax(FunctionCallExprSyntax(
               calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                   baseName: .identifier("InductiveCasePath"))),
               leftParen: .leftParenToken(),
               arguments: LabeledExprListSyntax([
                   LabeledExprSyntax(
                       label: .identifier("casePath"),
                       colon: .colonToken(trailingTrivia: .spaces(1)),
                       expression: anchor,
                       trailingComma: .commaToken(trailingTrivia: .spaces(1))
                   ),
                   LabeledExprSyntax(
                       label: .identifier("name"),
                       colon: .colonToken(trailingTrivia: .spaces(1)),
                       expression: ExprSyntax(StringLiteralExprSyntax(
                           openingQuote: .stringQuoteToken(),
                           segments: StringLiteralSegmentListSyntax([
                               .stringSegment(StringSegmentSyntax(
                                   content: .stringSegment(name))),
                           ]),
                           closingQuote: .stringQuoteToken()
                       ))
                   ),
               ]),
               rightParen: .rightParenToken()
           ))
       }

       /// InductiveCasePath(<head>, name: "<headName>", <tailKey>, name: "<tailName>")
       init(inductiveCasePathTwoHops head: ExprSyntax, headName: String,
            tailKey: ExprSyntax, tailName: String) {
           self = ExprSyntax(FunctionCallExprSyntax(
               calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                   baseName: .identifier("InductiveCasePath"))),
               leftParen: .leftParenToken(),
               arguments: LabeledExprListSyntax([
                   LabeledExprSyntax(expression: head,
                       trailingComma: .commaToken(trailingTrivia: .spaces(1))),
                   LabeledExprSyntax(
                       label: .identifier("name"),
                       colon: .colonToken(trailingTrivia: .spaces(1)),
                       expression: ExprSyntax(StringLiteralExprSyntax(
                           openingQuote: .stringQuoteToken(),
                           segments: StringLiteralSegmentListSyntax([
                               .stringSegment(StringSegmentSyntax(
                                   content: .stringSegment(headName))),
                           ]),
                           closingQuote: .stringQuoteToken()
                       )),
                       trailingComma: .commaToken(trailingTrivia: .spaces(1))
                   ),
                   LabeledExprSyntax(expression: tailKey,
                       trailingComma: .commaToken(trailingTrivia: .spaces(1))),
                   LabeledExprSyntax(
                       label: .identifier("name"),
                       colon: .colonToken(trailingTrivia: .spaces(1)),
                       expression: ExprSyntax(StringLiteralExprSyntax(
                           openingQuote: .stringQuoteToken(),
                           segments: StringLiteralSegmentListSyntax([
                               .stringSegment(StringSegmentSyntax(
                                   content: .stringSegment(tailName))),
                           ]),
                           closingQuote: .stringQuoteToken()
                       ))
                   ),
               ]),
               rightParen: .rightParenToken()
           ))
       }

       /// InductiveCasePath(<head>, name: "<headName>", <tail>)
       init(inductiveCasePathBranch head: ExprSyntax, headName: String, tail: ExprSyntax) {
           self = ExprSyntax(FunctionCallExprSyntax(
               calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                   baseName: .identifier("InductiveCasePath"))),
               leftParen: .leftParenToken(),
               arguments: LabeledExprListSyntax([
                   LabeledExprSyntax(expression: head,
                       trailingComma: .commaToken(trailingTrivia: .spaces(1))),
                   LabeledExprSyntax(
                       label: .identifier("name"),
                       colon: .colonToken(trailingTrivia: .spaces(1)),
                       expression: ExprSyntax(StringLiteralExprSyntax(
                           openingQuote: .stringQuoteToken(),
                           segments: StringLiteralSegmentListSyntax([
                               .stringSegment(StringSegmentSyntax(
                                   content: .stringSegment(headName))),
                           ]),
                           closingQuote: .stringQuoteToken()
                       )),
                       trailingComma: .commaToken(trailingTrivia: .spaces(1))
                   ),
                   LabeledExprSyntax(expression: tail),
               ]),
               rightParen: .rightParenToken()
           ))
       }
   }
   ```

   > **Implementation note:** The `case 0:` arm of the `switch props.count` is dead code —
   > the `guard !props.isEmpty` above it returns early for empty `props`, so `props.count`
   > is always ≥ 1 when the switch is reached. Remove `case 0:` during implementation and
   > start the switch from `case 1:`.

3. Confirm `InductiveCasePathSyntax` already depends on `InductiveKeyPathSyntax` in `Package.swift`
   (it does — verify only, no edit needed).

### Checklist

- [x] `ExprSyntax(relativeKeyPath:)` and `ExprSyntax(absoluteKeyPath:component:)` are `public` in `InductiveKeyPathSyntax`
- [x] `Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift` created
- [x] `init(inductiveCasePath:components:)` drains uppercase prefix and generates correct AST nodes
- [x] Internal helpers `inductiveCasePathLeaf`, `inductiveCasePathTwoHops`, `inductiveCasePathBranch` all defined
- [x] `XcodeRefreshCodeIssuesInFile` clean on `ExprSyntax+InductiveCasePath.swift`
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Macro Types and Declarations

### Goal

Add `InductiveCasePathMacro` and `AnyInductiveCasePathMacro` to `OpticsMacros`, add two new
`#inductive` overloads to `InductiveCasePath/Macros.swift`, and register both macro types in
`Plugin.swift`.

### Interfaces

- **Consumes:** `ExprSyntax(inductiveCasePath:components:)` from Phase 2; `InductiveCasePath`, `AnyInductiveCasePath` from Phase 1
- **Produces:** `#inductive(CasePath<Root,Value>) -> InductiveCasePath<Root,Next,Value>` and `#inductive(CasePath<Root,Value>) -> AnyInductiveCasePath<Root,Value>` macro declarations; `InductiveCasePathMacro.self` and `AnyInductiveCasePathMacro.self` in plugin

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Create `Sources/OpticsMacros/InductiveCasePathMacro.swift`:

   ```swift
   import InductiveCasePathSyntax
   import SwiftDiagnostics
   import SwiftSyntax
   import SwiftSyntaxMacros

   // MARK: - InductiveCasePathMacro

   public struct InductiveCasePathMacro: ExpressionMacro {
       public static func expansion(
           of node: some FreestandingMacroExpansionSyntax,
           in context: some MacroExpansionContext
       ) throws -> ExprSyntax {
           let placeholder = ExprSyntax.fatalErrorPlaceholder

           guard node.arguments.count == 1,
                 let kpExpr = node.arguments.first?.expression
                     .as(KeyPathExprSyntax.self) else
           {
               context.diagnose(Diagnostic(node: node,
                   message: InductiveDiagnostic.requiresKeyPathLiteral))
               return placeholder
           }
           guard let rootSyntax = kpExpr.root else {
               context.diagnose(Diagnostic(node: node,
                   message: InductiveDiagnostic.requiresExplicitRootType, highlights: []))
               return placeholder
           }
           let rootType = rootSyntax.trimmedDescription

           var components: [String] = []
           for comp in kpExpr.components {
               guard let prop = comp.component
                   .as(KeyPathPropertyComponentSyntax.self) else
               {
                   context.diagnose(Diagnostic(
                       node: Syntax(comp),
                       message: InductiveDiagnostic.unsupportedComponent(
                           comp.component.trimmedDescription)))
                   return .fatalErrorPlaceholder
               }
               components.append(prop.declName.baseName.text)
           }
           guard !components.isEmpty else {
               context.diagnose(Diagnostic(node: node,
                   message: InductiveDiagnostic.requiresKeyPathLiteral))
               return .fatalErrorPlaceholder
           }

           return ExprSyntax(inductiveCasePath: rootType, components: components)
       }
   }

   // MARK: - AnyInductiveCasePathMacro

   /// Expands `#inductive(\Root.Cases.x)` to `AnyInductiveCasePath(InductiveCasePath(...))`,
   /// erasing `Next` so the caller does not need to annotate it.
   public struct AnyInductiveCasePathMacro: ExpressionMacro {
       public static func expansion(
           of node: some FreestandingMacroExpansionSyntax,
           in context: some MacroExpansionContext
       ) throws -> ExprSyntax {
           let inner = try InductiveCasePathMacro.expansion(of: node, in: context)
           if let call = inner.as(FunctionCallExprSyntax.self),
              let callee = call.calledExpression.as(DeclReferenceExprSyntax.self),
              callee.baseName.text == "fatalError"
           {
               return inner
           }
           return ExprSyntax(FunctionCallExprSyntax(
               calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                   baseName: .identifier("AnyInductiveCasePath"))),
               leftParen: .leftParenToken(),
               arguments: LabeledExprListSyntax([
                   LabeledExprSyntax(expression: inner),
               ]),
               rightParen: .rightParenToken()
           ))
       }
   }
   ```

2. Update `Sources/OpticsMacros/Plugin.swift` — add the following two entries to the `providingMacros` array:

   ```swift
   InductiveCasePathMacro.self,
   AnyInductiveCasePathMacro.self,
   ```

3. Add two new `#inductive` overloads to `Sources/InductiveCasePath/Macros.swift`:

   ```swift
   /// Constructs an `InductiveCasePath` from a case path literal,
   /// preserving `Next` (the first-hop intermediate type) in the chain.
   ///
   ///     let p: InductiveCasePath<Root1, Branch1, Leaf1> = #inductive(\Root1.Cases.branch.left)
   ///
   /// The key path literal must have an explicit root type and every intermediate
   /// enum must be `CasePathable` (annotated with `@Prism` or a manual conformance).
   @freestanding(expression)
   public macro inductive<Root, Next, Value>(
       _ casePath: CasePath<Root, Value>
   ) -> InductiveCasePath<Root, Next, Value> = #externalMacro(
       module: "OpticsMacros", type: "InductiveCasePathMacro")

   /// Constructs an `AnyInductiveCasePath` from a case path literal, erasing `Next`.
   ///
   /// Use this overload when the intermediate type is irrelevant:
   ///
   ///     let p = #inductive(\Root1.Cases.branch)   // AnyInductiveCasePath<Root1, Branch1>
   ///
   /// When `Next` matters, use an explicit type annotation:
   ///
   ///     let p: InductiveCasePath<Root1, Branch1, _> = #inductive(\Root1.Cases.branch.left)
   ///
   /// The key path literal must have an explicit root type.
   @freestanding(expression)
   public macro inductive<Root, Value>(
       _ casePath: CasePath<Root, Value>
   ) -> AnyInductiveCasePath<Root, Value> = #externalMacro(
       module: "OpticsMacros", type: "AnyInductiveCasePathMacro")
   ```

4. Confirm both new macro declarations compile alongside the existing `InductiveKeyPath` overloads
   (no ambiguity errors in a clean build).

### Checklist

- [x] `Sources/OpticsMacros/InductiveCasePathMacro.swift` created with both macro types
- [x] `Plugin.swift` registers `InductiveCasePathMacro.self` and `AnyInductiveCasePathMacro.self`
- [x] `Sources/InductiveCasePath/Macros.swift` has both new `#inductive` overloads
- [x] No overload ambiguity errors in `BuildProject`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Macro Expansion Tests

### Goal

Add `Tests/InductiveMacroTests/CasePathExpansionTests.swift` with snapshot expansion tests
parallel to `PrismMacroExpansionTests.swift`, covering 1-hop, 2-hop, 3-hop, and error cases.

### Interfaces

- **Consumes:** `InductiveCasePathMacro`, `AnyInductiveCasePathMacro` from Phase 3;
  `MacroTesting` framework
- **Produces:** Snapshot-verified expansion tests for `#inductive(CasePath)` in
  `CasePathExpansionTests.swift`

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Create `Tests/InductiveMacroTests/CasePathExpansionTests.swift`.
   Use `assertMacroExpansion` from `MacroTesting` with `testMacros: ["inductive": InductiveCasePathMacro.self]`.
   Cover all cases:

   **1-hop leaf (single-value case):**

   ```swift
   // input:
   #inductive(\Root1.Cases.direct)
   // expanded:
   InductiveCasePath(casePath: \Root1.Cases.direct, name: "direct")
   ```

   **1-hop leaf (void case):**

   ```swift
   #inductive(\Root1.Cases.unit)
   // expanded:
   InductiveCasePath(casePath: \Root1.Cases.unit, name: "unit")
   ```

   **2-hop path:**

   ```swift
   let _: InductiveCasePath<Root1, Branch1, Leaf1> = #inductive(\Root1.Cases.branch.left)
   // expanded:
   InductiveCasePath(\Root1.Cases.branch, name: "branch", \.left, name: "left")
   ```

   **3-hop path:**

   ```swift
   let _: InductiveCasePath<Root1, Branch1, Int> = #inductive(\Root1.Cases.branch.left.x)
   // expanded:
   InductiveCasePath(\Root1.Cases.branch, name: "branch",
       InductiveCasePath(\.left, name: "left", \.x, name: "x"))
   ```

   **AnyInductiveCasePath (1-hop):**

   ```swift
   #inductive(\Root1.Cases.branch)
   // expanded (AnyInductiveCasePathMacro):
   AnyInductiveCasePath(InductiveCasePath(casePath: \Root1.Cases.branch, name: "branch"))
   ```

   **Error — missing root type:**

   ```swift
   #inductive(\.Cases.direct)
   // diagnostic: #inductive requires an explicit root type
   ```

   **Error — missing key path literal:**

   ```swift
   #inductive(42)
   // diagnostic: #inductive requires a key path literal
   ```

2. Verify existing `KeyPathExpansionTests.swift` and `PrismMacroExpansionTests.swift` all pass
   unchanged.

### Checklist

- [x] `Tests/InductiveMacroTests/CasePathExpansionTests.swift` created
- [x] 1-hop leaf (value), 1-hop leaf (void), 2-hop, 3-hop expansion tests passing
- [x] `AnyInductiveCasePath` wrapper expansion test passing
- [x] Missing-root and missing-literal diagnostic tests passing
- [x] Existing `KeyPathExpansionTests` and `PrismMacroExpansionTests` still pass
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Runtime + Law Tests

### Goal

Add clean-room `@Prism` enum fixtures to `TestFixtures` and a new test file
`Tests/InductiveCasePathTests/InductiveCasePathMacroTests.swift` that exercises `#inductive`-
constructed paths through all prism-law and invariant scenarios (Q1–Q8).

> **Package.swift approval required:** Adding `InductiveCasePath` to the `TestFixtures` target
> dependencies requires an explicit user approval before editing `Package.swift`.
> Present the diff and wait for confirmation before making the change.

### Interfaces

- **Consumes:** `AnyInductiveCasePath` (Phase 1), `#inductive(CasePath)` overloads (Phase 3)
- **Produces:** `@Prism` enum fixtures in `TestFixtures/CasePathFixtures.swift`;
  runtime+law tests in `InductiveCasePathTests/InductiveCasePathMacroTests.swift`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. **Obtain approval** — present the following `Package.swift` change and wait for user confirmation:

   ```swift
   // TestFixtures target: add InductiveCasePath dependency
   .target(
       name: "TestFixtures",
       dependencies: ["KeyPathAlgebra", "InductiveCasePath"],  // add InductiveCasePath
       path: "Tests/TestFixtures",
       swiftSettings: strict
   ),
   ```

2. After approval, edit `Package.swift` and create `Tests/TestFixtures/CasePathFixtures.swift`.
   Names are chosen to avoid collision with the `ExampleModels` types already in `TestFixtures`:

   ```swift
   import InductiveCasePath

   // Clean-room enum fixtures for #inductive CasePath macro tests.

   @Prism public enum Leaf1: Sendable {
       case x(Int)
       case y(String)
       case empty
   }

   @Prism public enum Leaf2: Sendable {
       case a(Double)
       case b(Bool)
   }

   @Prism public enum Branch1: Sendable {
       case left(Leaf1)
       case right(Leaf2)
       case top
   }

   @Prism public enum Root1: Sendable {
       case branch(Branch1)
       case direct(Int)
       case unit
   }
   ```

3. Create `Tests/InductiveCasePathTests/InductiveCasePathMacroTests.swift`.
   Import `InductiveCasePath` and `TestFixtures`. Use the Swift Testing framework (`import Testing`).

   ```swift
   import InductiveCasePath
   import TestFixtures
   import Testing

   @Suite struct InductiveCasePathMacroTests {

       @Test func leafConstruction() {
           let p: InductiveCasePath<Root1, Root1, Int> = #inductive(\Root1.Cases.direct)
           #expect(p.componentKeyPaths == ["direct"])
       }

       @Test func voidConstruction() {
           let p: InductiveCasePath<Root1, Root1, Void> = #inductive(\Root1.Cases.unit)
           #expect(p.componentKeyPaths == ["unit"])
       }

       @Test func twoHopTyped() {
           let p: InductiveCasePath<Root1, Branch1, Leaf1> = #inductive(\Root1.Cases.branch.left)
           #expect(p.componentKeyPaths == ["branch", "left"])
       }

       @Test func threeHopTyped() {
           let p: InductiveCasePath<Root1, Branch1, Int> = #inductive(\Root1.Cases.branch.left.x)
           #expect(p.componentKeyPaths == ["branch", "left", "x"])
       }

       @Test func anyInductiveCasePathRoundTrip() {
           let p: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
           #expect(p.preview(.direct(42)) == 42)
           #expect(p.review(42) == .direct(42))
       }

       @Test func prismLaw1_previewAfterReview() {
           let p: InductiveCasePath<Root1, Root1, Int> = #inductive(\Root1.Cases.direct)
           let root: Root1 = p.review(7)
           #expect(p.preview(root) == 7)
       }

       @Test func prismLaw2_reviewAfterPreviewOnMatch() {
           let p: InductiveCasePath<Root1, Root1, Int> = #inductive(\Root1.Cases.direct)
           let root: Root1 = .direct(5)
           if let v = p.preview(root) { #expect(p.review(v) == root) }
       }

       @Test func partialOrder() {
           let directPath: InductiveCasePath<Root1, Root1, Int> = #inductive(\Root1.Cases.direct)
           let branchPath: InductiveCasePath<Root1, Root1, Branch1> = #inductive(\Root1.Cases.branch)
           let branchLeftPath: InductiveCasePath<Root1, Branch1, Leaf1> = #inductive(\Root1.Cases.branch.left)
           #expect(!directPath.isSuperpath(of: branchPath))
           #expect(branchPath.isSuperpath(of: branchLeftPath))
       }

       @Test func anyInductiveCasePathEquality() {
           let p1: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
           let p2: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
           #expect(p1 == p2)
       }

       @Test func crossTypeEquality() {
           let any: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
           let typed: InductiveCasePath<Root1, Root1, Int> = #inductive(\Root1.Cases.direct)
           #expect(any == typed)
           #expect(typed == any)
       }
   }
   ```

4. Run the full `InductiveCasePathTests` suite — all Q1–Q8 invariant tests must still pass.

### Checklist

- [x] User approved `Package.swift` change before any edit
- [x] `Package.swift` updated — `TestFixtures` depends on `InductiveCasePath`
- [x] `Tests/TestFixtures/CasePathFixtures.swift` created with four `@Prism` enums
- [x] `Tests/InductiveCasePathTests/InductiveCasePathMacroTests.swift` created
- [x] All new tests pass: leaf, void, 2-hop, 3-hop, AnyInductiveCasePath, prism laws, partial order
- [x] Existing Q1–Q8 tests in `InductiveCasePathTests` all still pass
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — `InductiveCasePathExamples` Update

### Goal

Rewrite `BasicExamples.swift`, `PrismLawExamples.swift`, `DeepPathExamples.swift`, and
`PartialOrderExamples.swift` in `InductiveCasePathExamples` to use `#inductive`-constructed paths
where paths are currently built manually, mirroring the structure of `InductiveKeyPathExamples`.

### Interfaces

- **Consumes:** `#inductive(CasePath)` overloads (Phase 3); all existing `InductiveCasePathExamples` files
- **Produces:** Updated example files with `#inductive` usage throughout

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. For each of the four example files, replace every `InductiveCasePath(casePath:name:)` and
   `InductiveCasePath(_ cp1:name:_ cp2:name:)` call with the equivalent `#inductive(\Root.Cases....)`.
   Retain the existing commentary explaining prism semantics — only the construction syntax changes.

2. Example transformation in `DeepPathExamples.swift` (before → after):

   ```swift
   // Before
   let dataPath = InductiveCasePath(
       \HttpOutcome.Cases.success, name: "success",
       \SuccessResult.Cases.data, name: "data"
   )

   // After
   let dataPath: InductiveCasePath<HttpOutcome, SuccessResult, String> =
       #inductive(\HttpOutcome.Cases.success.data)
   ```

3. Add a section to `BasicExamples.swift` demonstrating `AnyInductiveCasePath`:

   ```swift
   // AnyInductiveCasePath — erases Next, same preview/review API
   let anyPath = #inductive(\HttpOutcome.Cases.clientError)  // AnyInductiveCasePath
   print("anyPath.componentKeyPaths: \(anyPath.componentKeyPaths)")
   print("anyPath.preview(.clientError(404)): \(String(describing: anyPath.preview(s2)))")
   ```

4. Verify the executable builds and runs correctly (output matches before the rewrite).

### Checklist

- [x] All four example files updated — no remaining manual `InductiveCasePath` construction calls
- [x] `AnyInductiveCasePath` demonstration added to `BasicExamples.swift`
- [x] Executable builds and runs with correct output
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Audit the public API surface, update documentation, and record the CHANGELOG entry.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Audit `Sources/` — confirm `AnyInductiveCasePath` and its cross-type `==` operators are `public`;
   confirm both `#inductive` overloads in `InductiveCasePath/Macros.swift` are `public`.
2. Add DocC comments to `AnyInductiveCasePath` (already drafted in Phase 1 step), confirm they
   render without DocC warnings.
3. Update `Vision.md`:
   - Add `#inductive(\Root.Cases.caseName)` to the macro narrative section alongside the
     key path form.
   - Update the optic hierarchy table / diagram to show that both lens and prism paths can now
     be constructed with `#inductive`.
4. If the theoretical framing in `VisionSupplement.md` changed (e.g., any reference to
   "manual construction only for prisms"), correct it.
5. Invoke `skill-creator` for any new project skills introduced by this plan. If no new skills
   are needed, confirm that explicitly. Update `CLAUDE.md` if any skill descriptions have changed;
   remove stale skill references.
6. Run `/context-review`; resolve all Must-fix items.
7. Add CHANGELOG entry:

   ```text
   ## [0.2.4] — 2026-07-17

   ### Added
   - `AnyInductiveCasePath<Root, Value>` — Next-erased prism-side wrapper (parallel to `AnyInductiveKeyPath`)
   - `#inductive(CasePath<Root,Value>) -> InductiveCasePath<Root,Next,Value>` macro overload
   - `#inductive(CasePath<Root,Value>) -> AnyInductiveCasePath<Root,Value>` macro overload
   - `InductiveCasePathMacro` and `AnyInductiveCasePathMacro` in `OpticsMacros`
   - `ExprSyntax+InductiveCasePath.swift` code-gen helpers in `InductiveCasePathSyntax`
   - Clean-room `@Prism` enum fixtures in `TestFixtures` (`Root1`, `Branch1`, `Leaf1`, `Leaf2`)
   - `CasePathExpansionTests.swift` — snapshot expansion tests for both macro types
   - `InductiveCasePathMacroTests.swift` — runtime, law, and partial-order tests via `#inductive`
   - `InductiveCasePathExamples` examples updated to use `#inductive` throughout
   ```

8. Update the Evolution series progress table in CHANGELOG.md.

### Checklist

- [x] All new public symbols have DocC comments
- [x] `Vision.md` updated — `#inductive` for CasePath in macro narrative and hierarchy diagram
- [x] `VisionSupplement.md` corrected if any stale reference to "manual-construction-only" prisms
- [x] New skills created (invoked `skill-creator`); CLAUDE.md updated if needed
- [x] Stale skill references removed from CLAUDE.md
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entries verified for all prior phases; missing entries added
- [x] Evolution table updated
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (Step 1 may edit Swift visibility modifiers)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 8 — Commit & Tag

### Goal

Create the `0.2.4` release commit and annotated tag.

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2.4 · Phase 8 — Commit & Tag

   Adds #inductive macro overloads for CasePath → InductiveCasePath and
   AnyInductiveCasePath. Both lens and prism inductive paths can now be
   constructed from a single macro call; Swift's type checker selects the
   correct overload via CasePath<Root,Value> = KeyPath<Case<Root>,Case<Value>>.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

4. Tag:

   ```bash
   git tag -a 0.2.4 -m "Plan 2.4 complete — #inductive overloads for InductiveCasePath"
   git log --oneline -1   # confirm tag lands on correct commit
   ```

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Tag `0.2.4` on HEAD
- [x] `git describe --tags HEAD` == `0.2.4`

---

## Open Questions

*None — all interview groups A–G resolved before writing this plan.*

**Known limitation (documented):** Multi-hop `#inductive` paths require every intermediate enum
type to be `CasePathable`. If an intermediate type is not `CasePathable` (not annotated with
`@Prism` and no manual `CasePathable` conformance), the relative key path component `\.caseName`
will not resolve. This is a call-site error, not a macro bug, and should surface as a clear
Swift type error. Supporting non-`CasePathable` intermediates is a future-plan item.
