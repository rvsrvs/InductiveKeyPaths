/// A type (typically an enum) that provides a namespace of case paths —
/// one per case — and supports extraction and embedding via those paths.
///
/// Use the `@Prism` macro (Plan 2) to synthesise this conformance automatically.
/// Hand-write it by providing an `AllCasePaths` struct with one computed
/// `AnyCasePath` property per case.
///
/// - SeeAlso: ``CasePathIterable``, ``AnyCasePath``, ``PrismTypes``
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
    /// No-ops if the enum value is a different case.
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

// Internal protocol allowing type-erased extraction through PartialCaseKeyPath.
protocol _AnyCaseExtractable {
    func extractAny(from root: Any) -> Any?
}

extension Case: _AnyCaseExtractable {
    func extractAny(from root: Any) -> Any? {
        _extract(from: root)
    }
}

extension KeyPath {
    /// Enables `switch enum { case \.caseName: }` syntax for `CasePathable` types.
    public static func ~= <Enum: CasePathable, AssociatedValue>(
        lhs: KeyPath, rhs: Enum
    ) -> Bool where Root == Case<Enum>, Value == Case<AssociatedValue> {
        rhs[case: lhs] != nil
    }
}
