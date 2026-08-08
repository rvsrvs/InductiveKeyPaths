/// A phantom wrapper used to form ``CasePath`` values.
///
/// `Case<Value>` carries embed and extract closures that mirror those
/// of a ``CasePathAccessor``. The **key path through** a `Case` wrapper is
/// what becomes a ``CasePath`` — the wrapper itself is never stored
/// at runtime.
///
/// ### How `CasePath` values are formed
///
/// The `@dynamicMemberLookup` subscript defined in `CasePathable.swift`
/// chains through `AllCasePaths`, so the expression
/// `\NetworkError.Cases.timeout` desugars to a `KeyPath<Case<NetworkError>,
/// Case<Duration>>` — which is a `CasePath<NetworkError, Duration>`.
///
/// Because `CasePath<Root, Value>` IS a `KeyPath`, it IS an `AnyKeyPath`,
/// and prism steps can sit in the same `components: [AnyKeyPath]` array
/// as lens steps.
///
/// - SeeAlso: ``CasePath``, ``CasePathAccessor``, ``CasePathable``
// CasePath ergonomics: Case requires @dynamicMemberLookup (library API).
// swiftlint:disable:next no_dynamic_member_lookup
@dynamicMemberLookup
public struct Case<Value>: Sendable {
    // swiftlint:disable:next embedded_swift_no_any
    fileprivate let _embed: @Sendable (Value) -> Any
    // swiftlint:disable:next embedded_swift_no_any
    fileprivate let _extract: @Sendable (Any) -> Value?
}

public extension Case {
    /// Constructs a typed `Case` from a concrete embed/extract pair.
    init<Root>(
        embed: @escaping @Sendable (Value) -> Root,
        extract: @escaping @Sendable (Root) -> Value?
    ) {
        self._embed = { embed($0) }
        self._extract = { ($0 as? Root).flatMap(extract) }
    }

    /// The identity `Case` — wraps `Self` (used as the root of a path chain).
    init() {
        self.init(embed: { $0 }, extract: { $0 })
    }

    /// Constructs a `Case` from a ``CasePath`` (used in ``CasePathable`` subscripts).
    init<Root>(_ keyPath: CasePath<Root, Value>) {
        self = Case<Root>()[keyPath: keyPath]
    }

    // swiftlint:disable:next embedded_swift_no_any
    func _embed(_ value: Value) -> Any {
        _embed(value)
    }

    // swiftlint:disable:next embedded_swift_no_any
    func _extract(from root: Any) -> Value? {
        _extract(root)
    }
}

/// A key path that focuses on an enum case's associated value.
///
/// Defined as `KeyPath<Case<Root>, Case<Value>>` so that case paths are
/// first-class `KeyPath` values and can be stored as `AnyKeyPath` alongside
/// lens steps in the same `components` array.
///
/// The expression `\NetworkError.Cases.timeout` produces a value of type
/// `CasePath<NetworkError, Duration>` (assuming `timeout` carries a
/// `Duration` payload).
///
/// - SeeAlso: ``Case``, ``AnyCasePath``, ``PartialCasePath``
public typealias CasePath<Root, Value> = KeyPath<Case<Root>, Case<Value>>

/// Partially type-erased case path — erases the `Value` type parameter.
///
/// Analogous to `PartialKeyPath<Root>` for regular key paths.
///
/// - SeeAlso: ``CasePath``
public typealias PartialCasePath<Root> = PartialKeyPath<Case<Root>>

// MARK: - CasePath legacy extraction helpers

/// Legacy `Case<V>`-based extraction for backward-compatible `Leaf`/`Branch` initializers.
///
/// These methods are the fallback path used by `InductiveCasePath.Leaf.init(casePath:hopID:)` and
/// `InductiveCasePath.Branch.init(casePath:hopID:tail:)` — the convenience initializers that omit
/// `prismWitness:`. New code should supply an explicit `AnyPrismWitness` (via `@Prism`-generated
/// `_{CaseName}Prism` witnesses) so that `preview`/`review` dispatches without constructing
/// `Case<V>` on every call.
public extension KeyPath {
    /// Attempts to extract a `V` from `root` along this `CasePath<R, V>` (legacy path).
    ///
    /// Constructs `Case<V>(self)` and invokes `._extract(from:)`. Called only from the
    /// backward-compatible `AnyPrismWitness.fromCasePath(_:)` factory.
    func prismExtractLegacy<R, V>(from root: R) -> V?
        where Root == Case<R>, Value == Case<V>
    {
        Case<V>(self)._extract(from: root)
    }

    /// Embeds a `V` into an `R` along this `CasePath<R, V>` (legacy path).
    ///
    /// Constructs `Case<V>(self)` and invokes `._embed(_:)`. Called only from the
    /// backward-compatible `AnyPrismWitness.fromCasePath(_:)` factory.
    func prismEmbedLegacy<R, V>(_ value: V) -> R
        where Root == Case<R>, Value == Case<V>
    {
        // swiftlint:disable:next force_cast
        Case<V>(self)._embed(value) as! R
    }
}

public extension Case {
    /// Chains this `Case` through one more case path step via `AllCasePaths`.
    ///
    /// Enables key path expressions like `\NetworkError.Cases.timeout` and
    /// composed paths like `\Outer.Cases.inner.specificCase`.
    ///
    /// - Note: The `nonisolated(unsafe)` binding is required because `KeyPath`
    ///   is not `Sendable` in the general case, but key path literals are safe
    ///   to capture across concurrency boundaries.
    subscript<AppendedValue>(
        dynamicMember keyPath: KeyPath<Value.AllCasePaths, CasePathAccessor<Value, AppendedValue>>
    ) -> Case<AppendedValue>
        where Value: CasePathable & Sendable
    {
        // Value: Sendable ensures Value.Type is Sendable, satisfying the @Sendable
        // closure requirements on the Case<AppendedValue> initializer below.
        let path = Value.allCasePaths[keyPath: keyPath]
        return Case<AppendedValue>(
            embed: { [_embed] appended in _embed(path.embed(appended)) },
            extract: { [_extract] root in _extract(root).flatMap(path.extract) }
        )
    }
}
