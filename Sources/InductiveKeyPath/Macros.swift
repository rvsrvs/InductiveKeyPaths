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
/// - `<Protocol>VTable<...>` — vtable of `(UnsafeRawPointer) -> ReturnType` closures for non-generic property
/// requirements
/// - `Borrowed<Protocol><...>: ~Copyable` — borrowed witness wrapping an `UnsafeRawPointer` and vtable
/// - `extension <Protocol> { func withBorrowedWitness<R>(...) -> R }` — scoped entry point
///
/// Generic requirements (`fold<R>`, `accept<V>`) are excluded from the vtable;
/// a compile-time note is emitted for each one skipped.
@attached(peer, names: prefixed(Borrowed), prefixed(MutableBorrowed), suffixed(VTable))
@attached(extension, names: named(withBorrowedWitness), named(withMutableBorrowedWitness))
public macro BorrowedWitness() = #externalMacro(
    module: "OpticsMacros",
    type: "BorrowedWitnessMacro"
)

// MARK: - #inductive

/// Constructs an inductive key path from a composed key path literal.
///
/// Returns the concrete GADT struct: `InductiveKeyPath.Leaf<Root, Value>` for
/// single-hop paths, `InductiveKeyPath.Branch<Root, Next, Tail>` for multi-hop paths.
/// The returned value conforms to `InductiveKeyPathElement` and works with all
/// cross-type algebra operators (`>=~`, `<=~`, `~=`, `classify`, …).
///
///     let ikpDiv  = #inductive(\Company.division)
///     let ikpDept = #inductive(\Company.division.region.hub.department)
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
@freestanding(expression)
public macro inductive<Root, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> any InductiveKeyPathElement<Root, Value> = #externalMacro(
    module: "OpticsMacros",
    type: "InductiveMacro"
)
