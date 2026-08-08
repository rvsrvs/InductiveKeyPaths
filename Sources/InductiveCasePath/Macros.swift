import TypeFamilies

// MARK: - @GADT

/// Generates the full induction scaffolding from a bare ADT `Signature` enum.
///
/// The spec enum is a pure *case list*: it enumerates the constructors (`leaf`, `branch`, …) and
/// their fields, with recursive slots marked by ``TypeFamilies/Inductive``. It needs no protocol of
/// its own. From it `@GADT` emits, as peers into the `namespace:` namespace: the family-bound
/// `Induction` protocol (refining the `operations:` protocol and ``TypeFamilies/InductiveElement``),
/// the `Match` discriminator, the `Visitor` protocol, and one struct per case — each with a public
/// memberwise `init` and its `match`/`fold`/`accept` wired. The observable family requirements live
/// on the `operations:` protocol, which `Induction` and every case struct inherit.
///
///     enum InductiveCasePath {
///         @GADT(namespace: InductiveCasePath.self, operations: CasePathOperations.self)
///         enum Signature<Root, Next, Value> {
///             case leaf(step: CasePath<Root, Value>, name: String)
///             case branch(step: CasePath<Root, Next>, name: String, tail: Inductive<Next, Value>)
///         }
///     }
///
/// The `namespace:` argument is **required**: a peer macro cannot read the enclosing type's name,
/// but the generated peers cross-reference each other by qualified name. Both `namespace:` and
/// `operations:` are metatype values (`InductiveCasePath.self`); the macro reads the written
/// identifiers from its attribute syntax and never evaluates the metatypes.
///
/// The `operations:` argument is **optional**: omit it for a bare family whose `Induction` refines
/// only ``TypeFamilies/InductiveElement``. Apply ``BorrowedWitness`` to the operations protocol to
/// give the whole family a zero-heap borrowed witness (`withBorrowedWitness`) over its requirements.
///
/// - Note: Three similarly named roles collaborate here. ``TypeFamilies/Inductive`` is the *marker*
///   written in a slot of a `@GADT` spec enum; the generated `Induction` protocol is the per-namespace
///   *family bound* every generated case struct conforms to; `InductiveCasePath` (the namespace enum)
///   is the caseless *container* the peers are emitted into.
///
/// The `witness:` argument selects `@GADT`-emitted borrowed-witness generation over `Induction`'s own
/// requirements (default ``TypeFamilies/GADTWitness/none``); the dogfooded families instead deliver
/// their witness by applying ``BorrowedWitness`` to the `operations:` protocol. `.copyable` is
/// reserved and currently emits a `notYetImplemented` diagnostic.
@attached(peer, names: arbitrary)
public macro GADT<Namespace>(namespace: Namespace.Type, witness: GADTWitness = .none) = #externalMacro(
    module: "OpticsMacros",
    type: "GADTMacro"
)

/// Full induction scaffolding for a bare ADT `Signature` enum whose generated `Induction` refines a
/// named `operations:` protocol. See ``GADT(namespace:witness:)`` for the full description.
///
/// `operations:` is typed `Any.Type` so it accepts a protocol metatype (`CasePathOperations.self`),
/// which a generic `Operations.Type` parameter cannot infer; the macro only reads the written name.
@attached(peer, names: arbitrary)
public macro GADT<Namespace>(
    namespace: Namespace.Type,
    operations: Any.Type,
    witness: GADTWitness = .none
) = #externalMacro(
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
///
/// - **Layer 1:** `CasePathable` + `AllCasePaths` conformance (via `@attached(extension)`) —
///   normalises enum cases into `CaseKeyPath` values so that `\OrgUnit.Cases.division`-style
///   key path syntax is available.
/// - **Layer 2:** `{CaseName}Path` structs conforming to `DependentTypes` (via `@attached(member)`) —
///   one promoted type per case, each with `static let value` holding an `InductiveCasePath.Leaf`.
/// - **Layer 3 (hop tokens + `PrismExtract` witnesses):** (via `@attached(member)`)
///   - Zero-byte `{CaseName}Hop` token enums for `PathHopID = ObjectIdentifier(XxxHop.self)` hop
///     identity — the same token is used across all optic families navigating the same case.
///   - `_{CaseName}Prism: PrismExtract` nested witness enums — each contains two `static` methods:
///     `_prismExtract(from:)` using `guard case` pattern matching (zero heap, no `Case<V>`
///     construction) and `_prismEmbed(_:)`. These are stored in `InductiveCasePath.Leaf.prismWitness`
///     and `Branch.prismWitness` as `AnyPrismWitness` values so `preview`/`review` dispatch
///     via the witness without allocating on every call.
///
///     @Prism
///     public enum OrgUnit { case division(Division); case contractor(String); case inactive }
///
/// The macro produces (per case) in the annotated enum's own extension:
///
/// - `extension OrgUnit: CasePathable { public struct AllCasePaths { ... } }`
/// - `public struct DivisionPath: DependentTypes { ... }` etc. as direct members of the enum
/// - `public enum DivisionHop {}` etc. — zero-byte hop token types
/// - `public enum _DivisionPrism: PrismExtract { ... }` — `guard case`-based witness for
///   zero-heap `preview`/`review` dispatch (see ``PrismExtract``, ``AnyPrismWitness``)
///
/// The `XxxHop` types enable cross-family `isSuperpath`/`isSubpath` comparison: the same token
/// type is referenced regardless of which optic family navigates through a given enum case.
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
///
/// > **Zero-heap limitation.** For multi-hop paths the macro emits `prismWitness:` only for
/// > hops whose `Root` type has a resolvable `_{CaseName}Prism` witness at expansion time
/// > (i.e. the enum is annotated with `@Prism`). Intermediate hops whose witness cannot be
/// > resolved fall back to the legacy `Case<V>` dispatch path (one allocation per hop per
/// > `preview`/`review` call). For guaranteed zero-heap dispatch on all hops, construct
/// > `InductiveCasePath.Leaf`/`Branch` manually with explicit `prismWitness:` arguments.
@freestanding(expression)
public macro inductive<Root, Value>(
    _ casePath: CasePath<Root, Value>
) -> any InductiveCasePathElement<Root, Value> = #externalMacro(
    module: "OpticsMacros", type: "InductiveCasePathMacro"
)
