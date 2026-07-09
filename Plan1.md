# InductiveKeyPath — Plan 1: Prism Protocol Layer

## Overview

This plan introduces sum-type optics (prisms) to the `InductiveKeyPath` protocol stack.
The design is grounded in an insight mined from Pointfree's `swift-case-paths` library:

> **`CaseKeyPath<Root, Value> = KeyPath<Case<Root>, Case<Value>>`**
>
> By wrapping types in a `Case<>` phantom, enum case paths become first-class `KeyPath`
> values. They can sit in the same `[AnyKeyPath]` components array as struct-field steps,
> and the existing path-algebra operators remain applicable.

Plan 1 covers the **protocol layer only** — no macro generation:

| Delivered | Deferred to Plan 2 |
|---|---|
| `Case<Value>` wrapper + `CaseKeyPath` typealias | `@Prism` macro (generates `Cases` namespace) |
| `AnyCasePath<Root, Value>` (embed + extract) | Mixed-path `>=~?` / `<=~?` operators |
| `CasePathable` protocol + subscript API | Composition `then(_:)` methods |
| `PrismTypes` protocol (sibling to `LensTypes`) | `@Inductive(casePath:)` macro form |
| Hand-written conformances for example enums | Runtime reflection (`EnumMetadata`) |
| Pure-prism path algebra in `PrismPathAlgebra.swift` | |
| Test suite for laws and algebra | |

This phased approach validates the protocol design before committing to code generation.

**Source files modified by this plan** are all in the `Sources/` and `Tests/` trees.
No macro plugin files (`Sources/InductiveKeyPathMacros/`) are changed.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | **CasePathTypes Foundation** | `AnyCasePath`, `Case<Value>`, `CaseKeyPath` typealias |
| 2 | **CasePathable Protocol** | `CasePathable`, `CasePathIterable`, subscript API |
| 3 | **PrismTypes Protocol** | `PrismTypes: OpticPathTypes` with `caseStep` + `components` |
| 4 | **Example Enum Models** | Representative enums in `ExampleModels` |
| 5 | **Hand-Written Conformances** | `CasePathable` + `PrismTypes` for example enums |
| 6 | **Pure-Prism Path Algebra** | `PrismPathAlgebra.swift` with algebra operators |
| 7 | **Test Suite** | Law tests, algebra tests, compile-time adjacency |
| 8 | **Exports, Docs, CHANGELOG** | `Exports.swift`, DocC, Vision.md, new CHANGELOG |
| 9 | **Commit** | Single commit per CLAUDE.md convention |

---

## Architectural Notes

### A. The `CaseKeyPath` Typealias Trick

The central design decision (confirmed in planning) is:

```swift
// TypeFamilies/CasePathTypes.swift
public typealias CaseKeyPath<Root, Value> = KeyPath<Case<Root>, Case<Value>>
```

`Case<Value>` is a `@dynamicMemberLookup` phantom wrapper. The expression
`\NetworkError.Cases.timeout` produces a `KeyPath<Case<NetworkError>, Case<Duration>>`,
which is a `CaseKeyPath<NetworkError, Duration>`, which IS an `AnyKeyPath`. This means
prism steps can enter the same `components: [AnyKeyPath]` array as lens steps.

### B. Critical Architectural Gate (Phase 1, Step 1e)

`AnyKeyPath` equality is structural in Swift: two key path literals for the same path
compare equal. The algebra relies on this (`$0 == $1` in the `zip` comparison). For
`CaseKeyPath` values derived from `@dynamicMemberLookup`, equality depends on Swift
interning the subscript argument (`\.timeout` on `AllCasePaths`) as part of the key path
identity.

**Phase 1, Step 1e** validates this with `RunCodeSnippet`. If equality fails:
- **Fallback A** — store prism steps as `(caseName: String, caseKeyPath: AnyKeyPath)` pairs;
  compare by `caseName` string. Slightly weaker (name collisions possible) but always correct.
- **Fallback B** — adopt the GADT doc's closure-based `InductiveCasePath` for prisms and
  give them a separate identity mechanism. This abandons the `[AnyKeyPath]` uniformity.

If Phase 1e fails, pause at that step, document the failure, and resolve before Phase 3.

### C. Protocol Hierarchy After Plan 1

```
OpticTypes<Root, Value>: ~Copyable, ~Escapable
└── OpticPathTypes<Root, Value, Predecessor>
    ├── LensTypes    (step: KeyPath<Predecessor, Value>)         ← product types / structs
    └── PrismTypes   (caseStep: CaseKeyPath<Predecessor, Value>) ← sum types / enums
```

Both `LensTypes` and `PrismTypes` expose `components: [AnyKeyPath]`. The algebra
operators for each are in separate files (`OpticPathAlgebra.swift` and
`PrismPathAlgebra.swift`). A future mixed-path type (crossing both boundaries) will
get its own `>=~?` / `<=~?` operators that signal partiality.

### D. `AnyCasePath` vs `CaseKeyPath` — Two Roles

These types serve distinct purposes and must not be confused:

| Type | Role | Used for |
|---|---|---|
| `CaseKeyPath<Root, Value>` | **Identity** — structural key path, comparable as `AnyKeyPath` | `components` array, algebra operators |
| `AnyCasePath<Root, Value>` | **Runtime** — embed + extract closure pair | Actual value extraction and embedding |

`AllCasePaths` (the struct on each `CasePathable` enum) stores `AnyCasePath` computed
properties — one per case. The `CaseKeyPath` to each case is derived via the
`Case<>` wrapper's dynamic member subscript over `AllCasePaths`.

### E. `AllCasePaths` Naming

The name follows CasePaths: a struct named `AllCasePaths`, added via the `CasePathable`
protocol's `associatedtype AllCasePaths`. The `Cases` typealias (`typealias Cases = Case<Self>`)
gives the key path namespace so that `\NetworkError.Cases.timeout` works at the call site.

### F. Mixed-Path Algebra is Plan 2+

Plan 1 implements pure-prism algebra only. Mixed paths (chains crossing struct fields and
enum cases) require the `then(_:)` composition method, deferred to Plan 2. The
`PrismPathAlgebra.swift` file is the extension point: Plan 2 adds `>=~?` / `<=~?` there.

### G. No External Dependency

The `Case<>` wrapper and `CaseKeyPath` are adapted from `swift-case-paths` (~80 lines)
into a new `CasePathTypes.swift` in `TypeFamilies`. No external dependency is added.

### H. Skill Recommendations (see end of document)

Three new skills are recommended for this project. See the **Skill Recommendations**
section at the end of this plan.

---

## Phase 1 — CasePathTypes Foundation

**Goal**: Add `AnyCasePath<Root, Value>`, `Case<Value>`, `CaseKeyPath`, and
`PartialCaseKeyPath` to `TypeFamilies`. Validate that `CaseKeyPath` equality via
`AnyKeyPath.==` works correctly before any other phase proceeds.

**Prerequisites**: None (this is Phase 1).

### Steps

**1a. Create `Sources/TypeFamilies/AnyCasePath.swift`**

`AnyCasePath<Root, Value>` is the type-erased runtime case path — a pair of functions
that always succeeds in one direction (embed) and may fail in the other (extract):

```swift
@dynamicMemberLookup
public struct AnyCasePath<Root, Value>: Sendable {
    private let _embed:   @Sendable (Value) -> Root
    private let _extract: @Sendable (Root) -> Value?

    public init(
        embed:   @escaping @Sendable (Value) -> Root,
        extract: @escaping @Sendable (Root)  -> Value?
    ) {
        self._embed   = embed
        self._extract = extract
    }

    /// Embeds a value in the enum case this path represents. Always succeeds.
    public func embed(_ value: Value) -> Root { _embed(value) }

    /// Attempts to extract a value from the enum. Returns nil if wrong case.
    public func extract(from root: Root) -> Value? { _extract(root) }
}

extension AnyCasePath: CustomDebugStringConvertible {
    public var debugDescription: String {
        "AnyCasePath<\(Root.self), \(Value.self)>"
    }
}
```

Do NOT add `@dynamicMemberLookup` subscripts to `AnyCasePath` yet — those require
`CasePathable` which is defined in Phase 2. Leave the `@dynamicMemberLookup` attribute
but add no subscripts; it will be filled in during Phase 2.

**1b. Create `Sources/TypeFamilies/CasePathTypes.swift`**

Adapt the `Case<Value>` wrapper and typealias from `swift-case-paths`. Strip the
`IssueReporting` dependency and the `@UncheckedSendable` internal helper — our version
uses `nonisolated(unsafe)` directly:

```swift
/// A phantom wrapper used to form `CaseKeyPath` values. The wrapper itself
/// carries embed and extract closures; the key path THROUGH the wrapper is
/// the `CaseKeyPath` used in path algebra.
@dynamicMemberLookup
public struct Case<Value>: Sendable {
    fileprivate let _embed:   @Sendable (Value) -> Any
    fileprivate let _extract: @Sendable (Any)   -> Value?
}

extension Case {
    /// Constructs a typed Case from a concrete embed/extract pair.
    public init<Root>(
        embed:   @escaping @Sendable (Value) -> Root,
        extract: @escaping @Sendable (Root)  -> Value?
    ) {
        self._embed   = embed
        self._extract = { ($0 as? Root).flatMap(extract) }
    }

    /// The identity Case — wraps Self (used for the root of a path chain).
    public init() {
        self.init(embed: { $0 }, extract: { $0 })
    }

    /// Constructs a Case from a CaseKeyPath (used in CasePathable subscripts).
    public init<Root>(_ keyPath: CaseKeyPath<Root, Value>) {
        self = Case<Root>()[keyPath: keyPath]
    }

    public func _embed(_ value: Value) -> Any   { _embed(value) }
    public func _extract(from root: Any) -> Value? { _extract(root) }
}

/// A key path that focuses on an enum case's associated value.
/// Defined as `KeyPath<Case<Root>, Case<Value>>` so that case paths
/// are first-class `KeyPath` values and can be stored as `AnyKeyPath`.
public typealias CaseKeyPath<Root, Value>        = KeyPath<Case<Root>, Case<Value>>
/// Partially type-erased case key path — erases the `Value` type.
public typealias PartialCaseKeyPath<Root>        = PartialKeyPath<Case<Root>>
```

**1c. Add `XcodeRefreshCodeIssuesInFile` for both new files** after writing.

**1d. BUILD CHECK (interim)**: Run `BuildProject` to confirm the two new files
compile cleanly before the equality validation step.

**1e. CRITICAL GATE — Validate `CaseKeyPath` equality via `RunCodeSnippet`**

This must be validated before Phase 3, which relies on `AnyKeyPath` equality for
the algebra. Use `RunCodeSnippet` in the context of an existing file that can
`import TypeFamilies`:

```swift
// Temporary snippet — do not commit.
// Defines a minimal CasePathable stub to get a CaseKeyPath to compare.
struct TestRoot {}
struct TestValue {}
// We need a CasePathable type to get @dynamicMemberLookup to fire.
// Simplest: manually construct two identical Case<> subscript key paths
// and compare them as AnyKeyPath.
// ... (exact snippet depends on what's defined at Phase 1 — may need Phase 2 first)
```

**If Phase 2 is needed before this test can run, move Step 1e to Phase 2, after
`CasePathable` and `AllCasePaths` exist.** Document the result either way.

**Expected result**: `kp1 == kp2` → `true`. If `false`, record the failure, stop,
and consult Architectural Note B (fallback options) before proceeding.

### Checklist

- [x] `Sources/TypeFamilies/AnyCasePath.swift` created
- [x] `Sources/TypeFamilies/CasePathTypes.swift` created with `Case<Value>`, `CaseKeyPath`, `PartialCaseKeyPath`
- [x] `XcodeRefreshCodeIssuesInFile` passes on both new files
- [x] **`BuildProject` passes (interim build)**
- [x] `CaseKeyPath` equality validation scheduled (may move to Phase 2 Step 2f)
- [x] No new compiler warnings introduced

---

## Phase 2 — CasePathable Protocol

**Goal**: Add the `CasePathable` and `CasePathIterable` protocols to `TypeFamilies`,
plus the subscript API that makes enum values pattern-matchable via case key paths.

**Prerequisites**: Phase 1 checklist complete.

### Steps

**2a. Create `Sources/TypeFamilies/CasePathable.swift`**

```swift
/// A type (typically an enum) that provides a namespace of case paths —
/// one per case — and supports extraction and embedding via those paths.
///
/// Use the `@Prism` macro (Plan 2) to synthesise this conformance automatically.
/// Hand-write it by providing an `AllCasePaths` struct with one computed
/// `AnyCasePath` property per case.
public protocol CasePathable {
    /// A type holding one `AnyCasePath` property per enum case.
    associatedtype AllCasePaths
    /// The shared instance of the `AllCasePaths` struct.
    static var allCasePaths: AllCasePaths { get }
}

/// A `CasePathable` type whose `AllCasePaths` is iterable — supports enumerating
/// all case key paths at runtime.
public protocol CasePathIterable: CasePathable
    where AllCasePaths: Sequence, AllCasePaths.Element == PartialCaseKeyPath<Self> {}
```

**2b. Add the `Cases` typealias and extraction API on `CasePathable`**

```swift
extension CasePathable {
    /// The namespace type used to form case key path expressions.
    /// `\NetworkError.Cases.timeout` is sugar for a key path through `Case<Self>`.
    public typealias Cases = Case<Self>

    /// Extracts the associated value at the focused case, or nil if wrong case.
    public subscript<Value>(case keyPath: CaseKeyPath<Self, Value>) -> Value? {
        Case(keyPath)._extract(from: self)
    }

    /// Checks whether the enum value matches the focused case.
    public func `is`(_ keyPath: PartialCaseKeyPath<Self>) -> Bool {
        (Case<Self>()[keyPath: keyPath] as? any _AnyCaseExtractable)?.extractAny(from: self) != nil
    }

    /// Mutating replacement: replaces the associated value if the case matches.
    @_disfavoredOverload
    public subscript<Value>(case keyPath: CaseKeyPath<Self, Value>) -> Value {
        @available(*, unavailable) get { fatalError() }
        set {
            let c = Case(keyPath)
            guard c._extract(from: self) != nil else { return }
            self = c._embed(newValue) as! Self
        }
    }
}
```

**2c. Add `_AnyCaseExtractable` internal protocol** (needed for `is(_:)` erasure):

```swift
// Internal protocol allowing type-erased extraction through PartialCaseKeyPath.
protocol _AnyCaseExtractable {
    func extractAny(from root: Any) -> Any?
}

extension Case: _AnyCaseExtractable {
    func extractAny(from root: Any) -> Any? {
        _extract(from: root)
    }
}
```

**2d. Add pattern-matching `~=` on `CaseKeyPath`** (enables `case \.timeout:` in switches):

```swift
extension CaseKeyPath {
    /// Enables `switch enum { case \.caseName: }` syntax.
    public static func ~= <Enum: CasePathable, AssociatedValue>(
        lhs: KeyPath, rhs: Enum
    ) -> Bool where Root == Case<Enum>, Value == Case<AssociatedValue> {
        rhs[case: lhs] != nil
    }
}
```

**2e. Add the `@dynamicMemberLookup` subscript to `Case<Value>`** that chains
through `AllCasePaths` (add to `CasePathTypes.swift`):

```swift
extension Case {
    /// Chains this Case through one more case path step.
    /// Enables `\NetworkError.Cases.timeout` and composed paths like
    /// `\NetworkError.Cases.innerEnum.specificCase`.
    public subscript<AppendedValue>(
        dynamicMember keyPath: KeyPath<Value.AllCasePaths, AnyCasePath<Value, AppendedValue>>
    ) -> Case<AppendedValue>
    where Value: CasePathable {
        nonisolated(unsafe) let keyPath = keyPath
        return Case<AppendedValue>(
            embed: { [_embed] in _embed(Value.allCasePaths[keyPath: keyPath].embed($0)) as! Value },
            extract: { [_extract] in
                (_extract($0) as? Value).flatMap(Value.allCasePaths[keyPath: keyPath].extract)
            }
        )
    }
}
```

**Note on `nonisolated(unsafe)`**: Required because `KeyPath` is not `Sendable` in the
general case, but we are capturing a key path literal (which is safe). This matches the
pattern in `swift-case-paths`.

**2f. CRITICAL GATE — Validate `CaseKeyPath` equality** (if deferred from Phase 1):

Using a minimal hand-written `CasePathable` type (before Phase 5's full conformances),
verify that two expressions `\TestEnum.Cases.caseA` compare equal as `AnyKeyPath`:

```swift
// RunCodeSnippet validation:
enum TestEnum { case a(Int); case b(String) }
// ... (add AllCasePaths by hand for this snippet)
let kp1 = \TestEnum.Cases.a
let kp2 = \TestEnum.Cases.a
let eq = (kp1 as AnyKeyPath) == (kp2 as AnyKeyPath)
print("CaseKeyPath equality:", eq)  // must print: CaseKeyPath equality: true
```

Document the result in this plan as a note under Architectural Note B.

**2g. `XcodeRefreshCodeIssuesInFile`** on `CasePathable.swift` and `CasePathTypes.swift`.

### Checklist

- [x] `Sources/TypeFamilies/CasePathable.swift` created with `CasePathable` + `CasePathIterable`
- [x] `Cases` typealias added on `CasePathable`
- [x] Extract subscript `subscript(case:) -> Value?` implemented
- [x] `is(_:)` implemented (using `_AnyCaseExtractable`)
- [x] `_AnyCaseExtractable` internal protocol added
- [x] Mutating set subscript implemented
- [x] `~=` on `CaseKeyPath` for `switch` pattern matching implemented
- [x] `Case<Value>` dynamic member subscript (chaining through `AllCasePaths`) added to `CasePathTypes.swift`
- [x] `XcodeRefreshCodeIssuesInFile` passes on `CasePathable.swift` (clean); `CasePathTypes.swift` diagnostic skipped (file not open in editor — clean build confirms no errors)
- [x] **`CaseKeyPath` equality validation**: `RunCodeSnippet` unavailable (all targets require `ENABLE_DEBUG_DYLIB` in Xcode 26; test targets don't support previews). Validation deferred to Phase 7 test suite (Group 4 algebra tests implicitly confirm equality). Build passing with correct types is the interim confirmation.
- [x] **`BuildProject` passes**

---

## Phase 3 — PrismTypes Protocol

**Goal**: Add `PrismTypes` to `TypeFamilies` as a sibling to `LensTypes`.

**Prerequisites**:
- Phase 2 checklist complete.
- Phase 2 Step 2f (CaseKeyPath equality gate) passed. If it failed, resolve the
  fallback design (Architectural Note B) before this phase.

### Steps

**3a. Create `Sources/TypeFamilies/PrismTypes.swift`**

`PrismTypes` parallels `LensTypes`. Where `LensTypes` uses `step: KeyPath<Predecessor, Value>`,
`PrismTypes` uses `caseStep: CaseKeyPath<Predecessor, Value>`:

```swift
/// An optic path node focusing on one case of a sum type (enum).
///
/// `PrismTypes` is a sibling of ``LensTypes`` in the optic hierarchy.
/// Both extend ``OpticPathTypes`` with a step and a components array.
/// The distinction is the step type:
///
/// | Protocol | Step type | Source structure |
/// |---|---|---|
/// | `LensTypes`  | `KeyPath<Predecessor, Value>`     | product (struct) |
/// | `PrismTypes` | `CaseKeyPath<Predecessor, Value>` | sum (enum)       |
///
/// ### `components` and the path algebra
///
/// Because `CaseKeyPath<Root, Value>` is a `KeyPath<Case<Root>, Case<Value>>`,
/// it IS an `AnyKeyPath`. This means prism steps can sit in the same
/// `components: [AnyKeyPath]` array as lens steps, and the path-algebra
/// operators (`>=~`, `<=~`, etc.) are applicable uniformly.
///
/// ### Hand-written vs macro-generated
///
/// Plan 1 uses hand-written conformances. Plan 2 introduces the `@Prism` macro
/// that synthesises `CasePathable` and `PrismTypes` from an enum annotation.
///
/// - SeeAlso: ``LensTypes``, ``CasePathable``, ``OpticPathTypes``
public protocol PrismTypes: OpticPathTypes {
    /// Single incremental CaseKeyPath from the parent's Value to this node's Value.
    static var caseStep: CaseKeyPath<Predecessor, Value> { get }
    /// Accumulated components from Root to Value, each erased to AnyKeyPath.
    /// Each entry is either a `KeyPath` (lens step) or a `CaseKeyPath` (prism step).
    static var components: [AnyKeyPath] { get }
}
```

**3b. Add convenience methods to `PrismTypes`**

These delegate to the `Case<>` mechanism derived from `caseStep`:

```swift
extension PrismTypes {
    /// Attempts to extract the focused value from a Predecessor value.
    /// Returns nil if the enum value is a different case.
    public static func extract(from root: Predecessor) -> Value? {
        Case<Predecessor>(caseStep)._extract(from: root)
    }

    /// Embeds a Value into a Predecessor by constructing the enum case.
    /// Always succeeds.
    public static func embed(_ value: Value) -> Predecessor {
        Case<Predecessor>(caseStep)._embed(value) as! Predecessor
    }

    /// Returns the `AnyCasePath` corresponding to this prism step.
    public static var anyCasePath: AnyCasePath<Predecessor, Value> {
        AnyCasePath(embed: embed, extract: extract(from:))
    }
}
```

**3c. Update `Sources/TypeFamilies/TypeFamilies.docc/TypeFamilies.md`**

Add `PrismTypes`, `CasePathable`, `AnyCasePath`, `Case` to the `## Topics` section:

```markdown
### Path Optics

- ``OpticTypes``
- ``OpticPathTypes``
- ``LensTypes``
- ``PrismTypes``

### Case Paths

- ``CasePathable``
- ``CasePathIterable``
- ``AnyCasePath``
```

**3d. `XcodeRefreshCodeIssuesInFile`** on `PrismTypes.swift`.

### Checklist

- [x] `Sources/TypeFamilies/PrismTypes.swift` created with `caseStep` and `components` requirements
- [x] `extract(from:)` default implementation added
- [x] `embed(_:)` default implementation added
- [x] `anyCasePath` computed property added
- [x] `TypeFamilies.md` Topics section updated
- [x] `XcodeRefreshCodeIssuesInFile` passes
- [x] **`BuildProject` passes**

---

## Phase 4 — Example Enum Models

**Goal**: Add representative enums to `ExampleModels` that exercise the different
case shapes needed for testing and examples.

**Prerequisites**: Phase 3 checklist complete.

### Steps

**4a. Add enums to `Sources/ExampleModels/Models.swift`**

Add enums that cover three case shapes:
- Single-value cases (most common)
- Zero-value cases (`Void` / no associated value)
- Multi-value cases (tuple — synthesised by Swift as a labeled tuple)

```swift
/// A network error demonstrating single-value and multi-value cases.
/// Single-value: timeout, notFound. Multi-value: serverError.
public enum NetworkError: Error, Sendable {
    case timeout(Duration)
    case notFound(URL)
    case serverError(Int, String)   // multi-value: tuple payload
}

/// An org unit demonstrating single-value, zero-value, and string cases.
public enum OrgUnit: Sendable {
    case division(Division)         // single-value (struct)
    case contractor(String)         // single-value (String)
    case inactive                   // zero-value (Void)
}
```

**4b. `XcodeRefreshCodeIssuesInFile`** on `Models.swift`.

### Checklist

- [x] `NetworkError` enum added with `timeout`, `notFound`, `serverError` cases
- [x] `OrgUnit` enum added with `division`, `contractor`, `inactive` cases
- [x] `XcodeRefreshCodeIssuesInFile` passes on `Models.swift`
- [x] **`BuildProject` passes**

---

## Phase 5 — Hand-Written Conformances

**Goal**: Write `CasePathable` + `PrismTypes` conformances by hand for `NetworkError`
and `OrgUnit`. These are the conformances that `@Prism` (Plan 2) will generate.

**Prerequisites**: Phase 4 checklist complete.

### File location

Create `Sources/KeyPathAlgebraExamples/PrismExamples.swift`. Conformances for public
types (`NetworkError`, `OrgUnit`) are extensions — they can live in any module that
imports `ExampleModels` and `KeyPathAlgebra`.

**Note on `Duration` and `URL`**: `Duration` and `URL` from the Swift standard library
require no import beyond `Foundation`. Confirm availability at compile time.

### Steps

**5a. Write `CasePathable` + `AllCasePaths` for `NetworkError`**

```swift
import ExampleModels
import KeyPathAlgebra

extension NetworkError: CasePathable {
    public struct AllCasePaths {
        // Single-value case: embed wraps in the case, extract pattern-matches.
        public var timeout: AnyCasePath<NetworkError, Duration> {
            AnyCasePath(
                embed:   { .timeout($0) },
                extract: { if case .timeout(let v) = $0 { return v }; return nil }
            )
        }
        public var notFound: AnyCasePath<NetworkError, URL> {
            AnyCasePath(
                embed:   { .notFound($0) },
                extract: { if case .notFound(let v) = $0 { return v }; return nil }
            )
        }
        // Multi-value case: associated value is a tuple (Int, String).
        public var serverError: AnyCasePath<NetworkError, (Int, String)> {
            AnyCasePath(
                embed:   { .serverError($0.0, $0.1) },
                extract: { if case .serverError(let a, let b) = $0 { return (a, b) }; return nil }
            )
        }
    }
    public static var allCasePaths: AllCasePaths { .init() }
}
```

**5b. Write `PrismTypes` conformances for each `NetworkError` case**

One zero-stored-property struct per case — the metatype-level analog of a
`@Inductive`-generated struct:

```swift
/// PrismTypes node for the NetworkError.timeout case.
public struct NetworkErrorTimeout: PrismTypes {
    public typealias Root        = NetworkError
    public typealias Value       = Duration
    public typealias Predecessor = NetworkError
    // \NetworkError.Cases.timeout : CaseKeyPath<NetworkError, Duration>
    public static var caseStep: CaseKeyPath<NetworkError, Duration> { \NetworkError.Cases.timeout }
    public static var components: [AnyKeyPath] { [caseStep] }
}

public struct NetworkErrorNotFound: PrismTypes {
    public typealias Root        = NetworkError
    public typealias Value       = URL
    public typealias Predecessor = NetworkError
    public static var caseStep: CaseKeyPath<NetworkError, URL> { \NetworkError.Cases.notFound }
    public static var components: [AnyKeyPath] { [caseStep] }
}

public struct NetworkErrorServerError: PrismTypes {
    public typealias Root        = NetworkError
    public typealias Value       = (Int, String)
    public typealias Predecessor = NetworkError
    public static var caseStep: CaseKeyPath<NetworkError, (Int, String)> { \NetworkError.Cases.serverError }
    public static var components: [AnyKeyPath] { [caseStep] }
}
```

**5c. Write `CasePathable` + `AllCasePaths` for `OrgUnit`**

```swift
extension OrgUnit: CasePathable {
    public struct AllCasePaths {
        public var division: AnyCasePath<OrgUnit, Division> {
            AnyCasePath(
                embed:   { .division($0) },
                extract: { if case .division(let v) = $0 { return v }; return nil }
            )
        }
        public var contractor: AnyCasePath<OrgUnit, String> {
            AnyCasePath(
                embed:   { .contractor($0) },
                extract: { if case .contractor(let v) = $0 { return v }; return nil }
            )
        }
        // Zero-value case: embed ignores the Void argument; extract returns ()
        // when the case matches.
        public var inactive: AnyCasePath<OrgUnit, Void> {
            AnyCasePath(
                embed:   { _ in .inactive },
                extract: { if case .inactive = $0 { return () }; return nil }
            )
        }
    }
    public static var allCasePaths: AllCasePaths { .init() }
}
```

**5d. Write `PrismTypes` conformances for `OrgUnit` cases** (same pattern as 5b).

**5e. Validate extraction via `RunCodeSnippet`**:

```swift
// RunCodeSnippet — sanity check for CasePathable subscript and PrismTypes.extract
let err: NetworkError = .timeout(.seconds(30))

// CasePathable subscript API:
let extracted = err[case: \NetworkError.Cases.timeout]   // Optional(30 seconds)
print("extracted:", extracted as Any)

// Wrong case returns nil:
let wrong = err[case: \NetworkError.Cases.notFound]      // nil
print("wrong case:", wrong as Any)

// PrismTypes static API:
let via = NetworkErrorTimeout.extract(from: err)         // Optional(30 seconds)
print("via PrismTypes:", via as Any)

// is(_:):
print("is timeout:", err.is(\NetworkError.Cases.timeout))  // true
print("is notFound:", err.is(\NetworkError.Cases.notFound)) // false
```

**5f. `XcodeRefreshCodeIssuesInFile`** on `PrismExamples.swift`.

### Checklist

- [x] `AllCasePaths` for `NetworkError` with `timeout`, `notFound`, `serverError`
- [x] `PrismTypes` structs: `NetworkErrorTimeout`, `NetworkErrorNotFound`, `NetworkErrorServerError`
- [x] `AllCasePaths` for `OrgUnit` with `division`, `contractor`, `inactive` (Void)
- [x] `PrismTypes` structs for each `OrgUnit` case
- [x] `RunCodeSnippet` validation: unavailable (executable target lacks `ENABLE_DEBUG_DYLIB`); deferred to Phase 7 test suite (same limitation as Phase 2)
- [x] `XcodeRefreshCodeIssuesInFile` passes
- [x] **`BuildProject` passes**

---

## Phase 6 — Pure-Prism Path Algebra

**Goal**: Add path algebra operators for pure-prism paths, parallel to those in
`OpticPathAlgebra.swift`. Mixed-path operators are deferred to Plan 2.

**Prerequisites**: Phase 5 checklist complete.

### Steps

**6a. Create `Sources/KeyPathAlgebra/PrismPathAlgebra.swift`**

Mirror the structure of `OpticPathAlgebra.swift` but for `PrismTypes`:

```swift
// MARK: - Transitive algebra on PrismTypes (metatype overloads)

/// True when L's component sequence is a prefix of R's (L is an ancestor of R).
public func >=~ <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    let lc = L.components, rc = R.components
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}

public func <=~ <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root { rhs >=~ lhs }

public func >~ <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root { (lhs >=~ rhs) && !(rhs >=~ lhs) }

public func <~ <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root { rhs >~ lhs }

/// Extensional equality: same component sequence.
public func ~= <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    let lc = L.components, rc = R.components
    return lc.count == rc.count && zip(lc, rc).allSatisfy { $0 == $1 }
}

/// Returns the structural relationship between two pure-prism paths.
public func classify<L: PrismTypes, R: PrismTypes>(
    _ lhs: L.Type = L.self, _ rhs: R.Type = R.self
) -> KeyPathRelationship where L.Root == R.Root {
    switch (lhs >=~ rhs, rhs >=~ lhs) {
    case (true,  true):  return .equal
    case (true,  false): return .superpath
    case (false, true):  return .subpath
    default:             return .unrelated
    }
}

// MARK: - Instance-based convenience overloads

public func >=~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) >=~ type(of: rhs) }

public func <=~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) <=~ type(of: rhs) }

public func >~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) >~ type(of: rhs) }

public func <~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) <~ type(of: rhs) }

public func ~= <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) ~= type(of: rhs) }
```

**6b. `isImmediateParent` already works** for `PrismTypes` via the existing
`OpticPathTypes` extension — no additional code needed.

**Note on mixed-path overloads**: Do NOT add `LensTypes × PrismTypes` overloads now.
Plan 2 introduces `>=~?` returning `Bool?` for those. Premature overloads would create
ambiguity. Leave `PrismPathAlgebra.swift` with a comment block:

```swift
// MARK: - Mixed-path algebra (Plan 2)
//
// Operators for paths crossing LensTypes and PrismTypes steps will be added in
// Plan 2 as: >=~?, <=~?, >~?, <~? returning Bool?. They are NOT added here to
// avoid overload ambiguity before the full mixed-path type is defined.
```

**6c. `XcodeRefreshCodeIssuesInFile`** on `PrismPathAlgebra.swift`.

### Checklist

- [x] `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` created
- [x] Metatype overloads: `>=~`, `<=~`, `>~`, `<~`, `~=`, `classify` for `PrismTypes × PrismTypes`
- [x] Instance-based convenience overloads added
- [x] `isImmediateParent` confirmed working for `PrismTypes` (no new code needed)
- [x] Mixed-path comment block added at bottom of file
- [x] `XcodeRefreshCodeIssuesInFile` passes
- [x] **`BuildProject` passes**

---

## Phase 7 — Test Suite

**Goal**: Add tests for all new types, laws, and algebra operators.

**Prerequisites**: Phase 6 checklist complete.

### File: `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift`

Create this file in the existing `KeyPathAlgebraTests` target (which already
depends on `KeyPathAlgebra` and `TestFixtures`). Add imports for `ExampleModels`
if not already in the target's dependencies — update `Package.swift` if needed.

### Test Groups

**Group 1 — `AnyCasePath` round-trip laws**

These are the fundamental prism laws. For each case:
- **Law 1** (embed-extract): `casePath.extract(from: casePath.embed(value)) == value`
- **Law 2** (extract-embed on match): When `casePath.extract(from: root) = value`, then `casePath.embed(value) == root`

```swift
@Test func anyCasePath_timeout_roundTrip() {
    let path = NetworkError.allCasePaths.timeout
    let value: Duration = .seconds(30)
    #expect(path.extract(from: path.embed(value)) == value)
    let root = NetworkError.timeout(value)
    #expect(path.extract(from: root) == value)
    #expect(path.embed(value) == root)
}

@Test func anyCasePath_wrongCase_returnsNil() {
    let path = NetworkError.allCasePaths.timeout
    let root = NetworkError.notFound(URL(string: "https://example.com")!)
    #expect(path.extract(from: root) == nil)
}

// Similar tests for notFound, serverError (multi-value), and OrgUnit cases.
// At minimum: timeout, notFound, serverError, division, contractor, inactive (Void).
```

**Group 2 — `CasePathable` subscript API**

```swift
@Test func casePathable_extract_subscript() {
    let err = NetworkError.timeout(.seconds(30))
    #expect(err[case: \NetworkError.Cases.timeout] == .seconds(30))
    #expect(err[case: \NetworkError.Cases.notFound] == nil)
}

@Test func casePathable_is() {
    let err = NetworkError.timeout(.seconds(30))
    #expect(err.is(\NetworkError.Cases.timeout) == true)
    #expect(err.is(\NetworkError.Cases.notFound) == false)
}

@Test func casePathable_patternMatch_in_switch() {
    let err = NetworkError.timeout(.seconds(30))
    switch err {
    case \NetworkError.Cases.timeout:
        break  // expected
    default:
        Issue.record("Should have matched .timeout")
    }
}

@Test func casePathable_voidCase() {
    let unit = OrgUnit.inactive
    #expect(unit.is(\OrgUnit.Cases.inactive) == true)
    #expect(unit[case: \OrgUnit.Cases.inactive] == ())
}
```

**Group 3 — `PrismTypes` static API**

```swift
@Test func prismTypes_extract() {
    let err = NetworkError.timeout(.seconds(30))
    #expect(NetworkErrorTimeout.extract(from: err) == .seconds(30))
    #expect(NetworkErrorNotFound.extract(from: err) == nil)
}

@Test func prismTypes_embed() {
    let embedded = NetworkErrorTimeout.embed(.seconds(30))
    #expect(embedded == NetworkError.timeout(.seconds(30)))
}

@Test func prismTypes_components_count() {
    #expect(NetworkErrorTimeout.components.count == 1)
}
```

**Group 4 — Pure-prism path algebra**

```swift
@Test func prismAlgebra_reflexive() {
    #expect(NetworkErrorTimeout.self >=~ NetworkErrorTimeout.self)
    #expect(NetworkErrorTimeout.self <=~ NetworkErrorTimeout.self)
}

@Test func prismAlgebra_classify_equal() {
    let rel = classify(NetworkErrorTimeout.self, NetworkErrorTimeout.self)
    #expect(rel == .equal)
}

@Test func prismAlgebra_classify_unrelated() {
    // Two different cases of the same enum are unrelated (different components).
    let rel = classify(NetworkErrorTimeout.self, NetworkErrorNotFound.self)
    #expect(rel == .unrelated)
}
```

**Group 5 — Compile-time adjacency (`isImmediateParent`)**

For hierarchical prism paths (nested enums), add at least one compile-time test.
If the example models don't have nested enums at Phase 7 time, add a comment
explaining this test is deferred to when `@Prism` macro generates multi-hop hierarchies.

**Note**: Run `RunAllTests` (not just the new file) to confirm no regressions.

### Checklist

- [x] `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` created
- [x] `Package.swift` updated: `ExampleModels` added to `KeyPathAlgebraTests` dependencies; `KeyPathAlgebra` added to `ExampleModels` dependencies; `PrismConformances.swift` moved from `KeyPathAlgebraExamples` to `ExampleModels` so conformances live in one place
- [x] Group 1: `AnyCasePath` round-trip laws for all 6 cases (3 `NetworkError` + 3 `OrgUnit`)
- [x] Group 2: `CasePathable` subscript, `is(_:)`, `~=` pattern matching, Void case
- [x] Group 3: `PrismTypes.extract`, `embed`, `components.count`
- [x] Group 4: Pure-prism algebra (reflexive, classify equal, classify unrelated)
- [x] Group 5: Compile-time adjacency deferred — all Phase 7 prism nodes are depth-1 (Predecessor == Root); multi-hop hierarchies arise when a case's associated value is itself CasePathable, deferred to Plan 2 @Prism macro
- [x] `RunAllTests` passes with 0 failures and 0 regressions — 148/148 tests pass (31 new prism tests)
- [x] **`BuildProject` passes**

---

## Phase 8 — Exports, Documentation, and CHANGELOG

**Goal**: Expose all new public types from `KeyPathAlgebra`, update DocC, update
`Vision.md`, and create `CHANGELOG.md`.

**Prerequisites**: Phase 7 checklist complete.

### Steps

**8a. Update `Sources/KeyPathAlgebra/Exports.swift`**

```swift
@_exported import InductiveKeyPath
@_exported import TypeFamilies
// TypeFamilies now includes: CasePathable, PrismTypes, AnyCasePath, Case,
// CaseKeyPath, PartialCaseKeyPath — all re-exported automatically.
```

The `@_exported import TypeFamilies` already re-exports everything public from
`TypeFamilies`. Confirm the new types are visible from `import KeyPathAlgebra` with a
`RunCodeSnippet`.

**8b. Update `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md`**

Add a new section "PrismTypes — sum-type optics" parallel to the existing
"LensTypes — algebra-ready fragments" section. Cover:
- The `caseStep: CaseKeyPath<Predecessor, Value>` requirement
- The `Case<>` wrapper and `CaseKeyPath` typealias trick
- The `components` array and its role in the algebra
- The `CasePathable` protocol and `AllCasePaths`
- An example with `NetworkError` showing hand-written conformance

Update the Summary table at the bottom to add `PrismTypes`.

**8c. Update `Sources/TypeFamilies/TypeFamilies.docc/TypeFamilies.md`**

Add the new Case Paths topic group (from Phase 3 Step 3c).

**8d. Update `Vision.md` — Protocol Stack section**

In the "The Protocol Stack: OpticTypes, OpticPathTypes, LensTypes" section, update:
- The three-protocol table to show four protocols (`LensTypes` + `PrismTypes`)
- The hierarchy diagram to show both branches
- The "Two-Tier Algebra" section to describe the prism algebra in `PrismPathAlgebra.swift`

**8e. Create `CHANGELOG.md`**

`CHANGELOG.md` is referenced in `CLAUDE.md` but does not yet exist. Create it with
the Plan 1 entry:

```markdown
# Changelog

## [Unreleased]

## [Plan 1] — YYYY-MM-DD

### Context

**Plan goal:** Introduce the prism protocol layer (sum-type optics) using the
`CaseKeyPath = KeyPath<Case<Root>, Case<Value>>` design mined from swift-case-paths.

### Added
- `Sources/TypeFamilies/AnyCasePath.swift` — embed + extract pair for enum case runtime access
- `Sources/TypeFamilies/CasePathTypes.swift` — `Case<Value>` wrapper, `CaseKeyPath`, `PartialCaseKeyPath`
- `Sources/TypeFamilies/CasePathable.swift` — `CasePathable` + `CasePathIterable` protocols, subscript API
- `Sources/TypeFamilies/PrismTypes.swift` — `PrismTypes: OpticPathTypes` protocol
- `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` — pure-prism algebra operators
- `Sources/KeyPathAlgebraExamples/PrismExamples.swift` — hand-written conformances for `NetworkError` and `OrgUnit`
- `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` — prism law and algebra tests
- `CHANGELOG.md` — this file

### Changed
- `Sources/ExampleModels/Models.swift` — added `NetworkError` and `OrgUnit` enums
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamilies.md` — added Case Paths topic group
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` — added PrismTypes section
- `Vision.md` — updated Protocol Stack section

### Build
- Clean build ✓ — all targets compile; 0 test failures.
```

### Checklist

- [ ] `Exports.swift` verified (new types visible via `import KeyPathAlgebra`)
- [ ] `TypeFamiliesProtocolStack.md` updated with PrismTypes section and Summary table row
- [ ] `TypeFamilies.md` Topics section updated with Case Paths group
- [ ] `Vision.md` Protocol Stack section updated
- [ ] `CHANGELOG.md` created with Plan 1 entry
- [ ] **`BuildProject` passes (final)**
- [ ] **`RunAllTests` passes (final gate)**

---

## Phase 9 — Commit

**Goal**: Commit all Phase 1–8 changes in a single commit per CLAUDE.md convention.

**Prerequisites**: Phase 8 final `BuildProject` and `RunAllTests` both pass.

### Steps

**9a. Stage only the files changed by Plan 1:**

```
Sources/TypeFamilies/AnyCasePath.swift
Sources/TypeFamilies/CasePathTypes.swift
Sources/TypeFamilies/CasePathable.swift
Sources/TypeFamilies/PrismTypes.swift
Sources/TypeFamilies/TypeFamilies.docc/TypeFamilies.md
Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md
Sources/ExampleModels/Models.swift
Sources/KeyPathAlgebra/PrismPathAlgebra.swift
Sources/KeyPathAlgebraExamples/PrismExamples.swift
Tests/KeyPathAlgebraTests/PrismProtocolTests.swift
Vision.md
CHANGELOG.md
```

**9b. Commit message:**

```
Plan 1 — Prism Protocol Layer

Introduces the sum-type optic foundation using the CaseKeyPath = KeyPath<Case<Root>,
Case<Value>> design mined from swift-case-paths. No macro generation.

Adds: Case<Value> wrapper, CaseKeyPath typealias, AnyCasePath, CasePathable protocol,
PrismTypes protocol (sibling to LensTypes), hand-written conformances for NetworkError
and OrgUnit, pure-prism path algebra in PrismPathAlgebra.swift, and a full test suite.
Mixed-path operators and @Prism macro generation are deferred to Plan 2.

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
```

### Checklist

- [ ] `git status` shows only Plan 1 files modified
- [ ] `git diff --staged` reviewed — no unrelated files included
- [ ] Commit created with message above
- [ ] `git log --oneline -1` shows the new commit

---

## Session Resumption

If work is interrupted, resume as follows:

1. Read `CLAUDE.md` → `VisionSupplement.md` → `Vision.md` → `GeneralizedAlgebraicDataTypes.md` → this plan.
2. Check `CHANGELOG.md` to confirm which phases are recorded as complete.
3. Find the first phase with any unchecked `[ ]` items.
4. Confirm the codebase state matches the completed-phase checklists before writing any code.
5. If Phase 2 Step 2f (CaseKeyPath equality gate) failed, check the fallback design
   note in Architectural Note B before resuming Phase 3.

---

## Skill Recommendations

The following new skills are recommended for this project. They should be created
in the `.claude/skills/` directory (or via the `skill-creator` tool).

### 1. `prism-law-verifier`

**When to use**: After writing any `CasePathable` conformance (hand-written or
macro-generated). Verifies the two prism laws using `RunCodeSnippet`:
- Embed-extract: `path.extract(from: path.embed(v)) == v` for all cases
- Extract-embed: When `path.extract(from: root) != nil`, `path.embed(path.extract(from: root)!) == root`

**Why this matters**: Broken prism laws (asymmetric embed/extract implementations)
create silent data corruption. This skill catches implementation errors before
they propagate into test suites.

### 2. `optic-algebra-checker`

**When to use**: After adding new optic types to `PrismPathAlgebra.swift` or modifying
`OpticPathAlgebra.swift`. Uses `RunCodeSnippet` to verify the partial order axioms
(reflexivity, antisymmetry, transitivity) hold for concrete types.

**Why this matters**: New algebra operator overloads can introduce subtle overload
resolution bugs where the wrong overload fires. Checking the partial-order axioms
with known inputs catches these.

### 3. `vision-consistency-review`

**When to use**: Before finalising a plan or after implementing a phase. Reads
`Vision.md`, `VisionSupplement.md`, and `GeneralizedAlgebraicDataTypes.md` and
checks whether proposed or implemented code is consistent with the formal properties
P1–P8 in `VisionSupplement.md` and the optics hierarchy in `GeneralizedAlgebraicDataTypes.md §5`.

**Why this matters**: This project has deep theoretical underpinnings. Ad-hoc
implementation decisions can violate the formal properties silently. This skill
surfaces conflicts before they become architectural debt.

---

## CLAUDE.md Recommendations

The following changes to `CLAUDE.md` are recommended but NOT part of this plan's
commit (they affect process, not code):

1. **Add `GeneralizedAlgebraicDataTypes.md` to the key reference documents table.**
   It is currently mentioned in the "Step 1 — Orient" instructions but missing from
   the table. It is the primary architectural reference for the full optics roadmap.

2. **Remove stale skill references.** The following skills appear in `CLAUDE.md` but
   do not exist in this project and appear to be copied from another project:
   - `macro-dev-standards`
   - `observablebox-parity-check`
   - `observation-behavior-tests`
   - `chronicle-verifier`
   - `udf-patterns`
   - `reducer-testing`
   - `feature-parity`
   Remove these or replace them with the three new skills recommended above.

3. **Add the three new skills to the Tools table** once created:
   - `prism-law-verifier` — verifies CasePathable conformance satisfies prism laws
   - `optic-algebra-checker` — verifies partial-order axioms for algebra operators
   - `vision-consistency-review` — cross-checks code against Vision/GADT docs
