/// A type-erased runtime case path: a pair of functions that always
/// succeeds in one direction (embed) and may fail in the other (extract).
///
/// `AnyCasePath` is the **runtime** companion to ``CaseKeyPath``. Where
/// a `CaseKeyPath` provides structural identity for path-algebra comparison,
/// an `AnyCasePath` provides the actual value-level operations:
///
/// | Operation | Direction | Result |
/// |---|---|---|
/// | `embed(_:)` | Value → Root | Always succeeds |
/// | `extract(from:)` | Root → Value | Returns `nil` if wrong case |
///
/// ### Relationship to `CaseKeyPath`
///
/// `AllCasePaths` (on each ``CasePathable`` enum) stores one `AnyCasePath`
/// computed property per case. The ``CaseKeyPath`` for each case is derived
/// by applying the ``Case`` wrapper's `@dynamicMemberLookup` subscript over
/// `AllCasePaths` — the key path through the wrapper IS the `CaseKeyPath`.
///
/// - SeeAlso: ``CaseKeyPath``, ``CasePathable``, ``Case``
public struct AnyCasePath<Root, Value>: Sendable {
    private let _embed: @Sendable (Value) -> Root
    private let _extract: @Sendable (Root) -> Value?

    public init(
        embed: @escaping @Sendable (Value) -> Root,
        extract: @escaping @Sendable (Root) -> Value?
    ) {
        self._embed = embed
        self._extract = extract
    }

    /// Embeds a value in the enum case this path represents. Always succeeds.
    public func embed(_ value: Value) -> Root {
        _embed(value)
    }

    /// Attempts to extract a value from the enum. Returns nil if wrong case.
    public func extract(from root: Root) -> Value? {
        _extract(root)
    }
}

extension AnyCasePath: CustomDebugStringConvertible {
    public var debugDescription: String {
        "AnyCasePath<\(Root.self), \(Value.self)>"
    }
}
