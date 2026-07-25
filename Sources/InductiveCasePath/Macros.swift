import TypeFamilies

// MARK: - @GADT

/// Generates the full induction scaffolding from a readable ADT `Signature` enum (Plan 2.13).
///
/// From the spec enum `@GADT` emits, as peers into the `namespace:` namespace: the family-bound
/// `Induction` protocol (refining the user's domain protocol and ``TypeFamilies/InductiveElement``),
/// the `Match` discriminator, the `Visitor` protocol, and one struct per case with each
/// ``TypeFamilies/Inductive`` slot lifted to a constrained generic tail and its
/// `match`/`fold`/`accept` wired. The user writes only the domain semantics.
///
/// Apply to an enum that has at least one non-system protocol in its inheritance clause (the
/// user's *domain* protocol) and pass the enclosing namespace explicitly:
///
///     enum InductiveCasePath {
///         @GADT(namespace: InductiveCasePath.self)
///         enum Signature<Root, Next, Value>: CasePathAccessing {
///             case leaf(AnyCasePath<Root, Value>)
///             case branch(step: AnyCasePath<Root, Next>, tail: Inductive<Next, Value>)
///         }
///     }
///
/// The `namespace:` argument is **required**: a peer macro cannot read the enclosing type's name,
/// but the generated peers (`Induction`, `Match`, `Visitor`, one struct per case) must
/// cross-reference each other by qualified name. The argument is a metatype value
/// (`namespace: InductiveCasePath.self`); the macro reads the written identifier from its attribute
/// syntax — it never evaluates the metatype.
///
/// Recursive slots are written with the library-provided ``TypeFamilies/Inductive`` marker; the
/// macro lifts each slot to a constrained generic tail on the generated case struct.
///
/// - Note: Three similarly named roles collaborate here. ``TypeFamilies/Inductive`` is the *marker*
///   written in a slot of a `@GADT` spec enum; the generated `Induction` protocol is the per-namespace
///   *family bound* every generated case struct conforms to; `InductiveCasePath` (the namespace enum)
///   is the caseless *container* the peers are emitted into.
///
/// - Note: `@GADT` was not dogfooded onto the shipping `InductiveKeyPath`/`InductiveCasePath`
///   `Leaf`/`Branch` structs — that migration (Plan 2.13 Phase 3) was halted at its go/no-go gate
///   because the `@BorrowedWitness` surface on the element protocols cannot be regenerated on a
///   `@GADT`-emitted peer. The hand-written structs remain authoritative; the macro's generation is
///   validated by the `Chain`/`Tree` fixtures in `GADTExamples`.
/// The `witness:` argument selects borrowed-witness generation (default ``TypeFamilies/GADTWitness/none``).
/// Pass `witness: .borrowed` to also emit zero-heap `*VTable`/`Borrowed*` peers and have the generated
/// `Induction` refine ``TypeFamilies/BorrowedWitnessProviding`` (Plan 2.14). `.copyable` is reserved
/// and currently emits a `notYetImplemented` diagnostic.
@attached(peer, names: arbitrary)
public macro GADT<Namespace>(namespace: Namespace.Type, witness: GADTWitness = .none) = #externalMacro(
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
