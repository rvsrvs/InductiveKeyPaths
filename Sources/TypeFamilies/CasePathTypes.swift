/// A phantom wrapper used to form ``CaseKeyPath`` values.
///
/// `Case<Value>` carries embed and extract closures that mirror those
/// of an ``AnyCasePath``. The **key path through** a `Case` wrapper is
/// what becomes a ``CaseKeyPath`` — the wrapper itself is never stored
/// at runtime.
///
/// ### How `CaseKeyPath` values are formed
///
/// The `@dynamicMemberLookup` subscript defined in `CasePathable.swift`
/// chains through `AllCasePaths`, so the expression
/// `\NetworkError.Cases.timeout` desugars to a `KeyPath<Case<NetworkError>,
/// Case<Duration>>` — which is a `CaseKeyPath<NetworkError, Duration>`.
///
/// Because `CaseKeyPath<Root, Value>` IS a `KeyPath`, it IS an `AnyKeyPath`,
/// and prism steps can sit in the same `components: [AnyKeyPath]` array
/// as lens steps.
///
/// - SeeAlso: ``CaseKeyPath``, ``AnyCasePath``, ``CasePathable``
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

    /// Constructs a `Case` from a ``CaseKeyPath`` (used in ``CasePathable`` subscripts).
    init<Root>(_ keyPath: CaseKeyPath<Root, Value>) {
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
/// `CaseKeyPath<NetworkError, Duration>` (assuming `timeout` carries a
/// `Duration` payload).
///
/// - SeeAlso: ``Case``, ``AnyCasePath``, ``PartialCaseKeyPath``
public typealias CaseKeyPath<Root, Value> = KeyPath<Case<Root>, Case<Value>>

/// Partially type-erased case key path — erases the `Value` type parameter.
///
/// Analogous to `PartialKeyPath<Root>` for regular key paths.
///
/// - SeeAlso: ``CaseKeyPath``
public typealias PartialCaseKeyPath<Root> = PartialKeyPath<Case<Root>>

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
        dynamicMember keyPath: KeyPath<Value.AllCasePaths, AnyCasePath<Value, AppendedValue>>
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
