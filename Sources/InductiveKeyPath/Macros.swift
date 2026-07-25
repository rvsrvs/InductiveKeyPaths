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
///     enum InductiveKeyPath {
///         @GADT(namespace: InductiveKeyPath.self, operations: KeyPathOperations.self)
///         enum Signature<Root, Next, Value> {
///             case leaf(step: KeyPath<Root, Value>, name: String)
///             case branch(step: KeyPath<Root, Next>, name: String, tail: Inductive<Next, Value>)
///         }
///     }
///
/// The `namespace:` argument is **required**: a peer macro cannot read the enclosing type's name,
/// but the generated peers cross-reference each other by qualified name. Both `namespace:` and
/// `operations:` are metatype values (`InductiveKeyPath.self`); the macro reads the written
/// identifiers from its attribute syntax and never evaluates the metatypes.
///
/// The `operations:` argument is **optional**: omit it for a bare family whose `Induction` refines
/// only ``TypeFamilies/InductiveElement``. Apply ``BorrowedWitness`` to the operations protocol to
/// give the whole family a zero-heap borrowed witness (`withBorrowedWitness`) over its requirements.
///
/// - Note: Three similarly named roles collaborate here. ``TypeFamilies/Inductive`` is the *marker*
///   written in a slot of a `@GADT` spec enum; the generated `Induction` protocol is the per-namespace
///   *family bound* every generated case struct conforms to; `InductiveKeyPath` (the namespace enum)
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
/// `operations:` is typed `Any.Type` so it accepts a protocol metatype (`KeyPathOperations.self`),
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
