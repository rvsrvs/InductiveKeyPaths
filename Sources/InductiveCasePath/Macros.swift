import TypeFamilies

// MARK: - @GADT

/// Lifts a typed Swift enum into GADT form.
///
/// Apply to an enum that has at least one non-system protocol in its inheritance clause.
/// The macro generates:
/// - One peer `struct` per enum case (in the enclosing scope), named with PascalCase from the case name.
///   Each struct has stored properties matching the case's associated-value parameter list.
/// - A `#warning` stub inside each generated struct for protocol conformance requirements.
/// - An extension that deprecates the enum's case constructors, directing users to the generated structs.
///
/// The target protocol is derived syntactically from the first non-system protocol in the enum's
/// inheritance clause. If the inheritance clause contains only system protocols or is empty, the
/// macro emits an error.
///
/// Associated-value parameters typed `some P<...>` produce generic type parameters with the
/// corresponding conformance constraint.
///
///     @GADT
///     enum MyList<Element>: ListElement {
///         case cons(head: Element, tail: some ListElement<Element>)
///         case empty
///     }
///     // Generates: struct Cons<Element, Tail: ListElement>: ListElement { ... }
///     //            struct Empty<Element>: ListElement { ... }
@attached(peer, names: arbitrary)
@attached(extension, names: arbitrary)
public macro GADT() = #externalMacro(
    module: "OpticsMacros",
    type: "GADTMacro"
)

// MARK: - @BorrowedWitness

/// Generates zero-heap-allocation borrowed-existential infrastructure for a protocol.
///
/// Apply to a protocol declaration to generate:
/// - `<Protocol>VTable<...>` — vtable closures for non-generic property, function, and subscript
///   requirements; getter slots use `UnsafeRawPointer`, setter/mutable subscript slots use
///   `UnsafeMutableRawPointer`
/// - `Borrowed<Protocol><...>: ~Copyable, ~Escapable` — borrowed witness wrapping an
///   `UnsafeRawPointer` and the vtable; lifetime-scoped by the compiler to prevent dangling pointers
/// - `MutableBorrowed<Protocol><...>: ~Copyable, ~Escapable` — mutable variant generated when the
///   protocol declares `get set` property or `get set` subscript requirements; wraps
///   `UnsafeMutableRawPointer`
/// - `extension <Protocol> { func withBorrowedWitness<R>(...) -> R }` — scoped read-only entry point
/// - `extension <Protocol> { mutating func withMutableBorrowedWitness<R>(...) -> R }` — scoped
///   mutable entry point (generated alongside `MutableBorrowed<Protocol>`)
///
/// **Handled requirements:** non-generic instance properties (`get` and `get set`), non-generic
/// instance functions (including `throws` variants), get-only and `get set` subscripts,
/// associated-type constraints and defaults (propagated to generic parameters), protocol-level
/// `where` clauses.
///
/// **Diagnostics emitted:**
/// - `static` requirements: note — excluded from vtable
/// - `init` requirements: error — incompatible with vtable pattern
/// - Protocol inheritance from non-system protocols: note — requirements not collected; apply
///   `@BorrowedWitness` to the parent protocol separately or redeclare requirements
/// - `async` function requirements: error — `withBorrowedWitness` is synchronous by design
///
/// Generic requirements (`fold<R>`, `accept<V>`) are excluded from the vtable;
/// a compile-time note is emitted for each one skipped.
@attached(peer, names: prefixed(Borrowed), prefixed(MutableBorrowed), suffixed(VTable))
@attached(extension, names: named(withBorrowedWitness), named(withMutableBorrowedWitness))
public macro BorrowedWitness() = #externalMacro(
    module: "OpticsMacros",
    type: "BorrowedWitnessMacro"
)

// MARK: - @Prism (enum annotation)

/// Generates case-path optic layers from an enum annotation:
/// - Layer 1: `CasePathable` + `AllCasePaths` conformance (via `@attached(extension)`)
/// - Layer 2: `{CaseName}Path` structs conforming to `DependentTypes` (via `@attached(member)`)
///
///     @Prism
///     public enum OrgUnit { case division(Division); case contractor(String); case inactive }
///
/// The macro is applied to an enum and produces:
/// - `extension OrgUnit: CasePathable { public struct AllCasePaths { ... } }`
/// - `public struct DivisionPath: DependentTypes { ... }` etc. as direct members of the enum
@attached(
    member,
    names: arbitrary
)
@attached(
    extension,
    conformances: CasePathable,
    names: named(AllCasePaths), named(allCasePaths)
)
public macro Prism() = #externalMacro(
    module: "OpticsMacros",
    type: "PrismAttachedMacro"
)

// MARK: - @Prism(casePath:) (struct annotation)

/// Promotes a case key path literal to a `DependentTypes`-conforming type.
/// The annotated struct must be empty. The macro generates a single extension
/// conforming to `DependentTypes` with `static let value` holding the promoted
/// `InductiveCasePath.Leaf` or `InductiveCasePath.Branch` value.
///
/// Usage:
///
///     @Prism(casePath: \OrgUnit.Cases.division)
///     public struct OrgUnitDivisionPath {}
///
@attached(extension, conformances: DependentTypes, names: named(value))
public macro Prism<Root, Value>(
    casePath: CasePath<Root, Value>
) = #externalMacro(module: "OpticsMacros", type: "PrismCasePathAttachedMacro")

// MARK: - #inductive (CasePath overload)

/// Constructs an inductive case path from a case path literal.
///
/// Returns the concrete GADT struct: `InductiveCasePath.Leaf<Root, Value>` for
/// single-hop paths, `InductiveCasePath.Branch<Root, Next, Tail>` for multi-hop paths.
/// The returned value conforms to `InductiveCasePathElement` and works with all
/// cross-type algebra operators.
///
///     let p = #inductive(\Root1.Cases.branch)   // InductiveCasePath.Leaf<Root1, Branch1>
///
/// The key path literal must have an explicit root type and every intermediate
/// enum must be `CasePathable` (annotated with `@Prism` or a manual conformance).
@freestanding(expression)
public macro inductive<Root, Value>(
    _ casePath: CasePath<Root, Value>
) -> any InductiveCasePathElement<Root, Value> = #externalMacro(
    module: "OpticsMacros", type: "InductiveCasePathMacro"
)
