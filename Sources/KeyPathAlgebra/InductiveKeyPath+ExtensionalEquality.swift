import InductiveKeyPath

// MARK: - Extensional match (~=)

/// ~= is extensional equality: true when both paths have the same cut-eliminated
/// component sequence, regardless of structural representation or intermediate type.
///
/// Two overloads cover the two cases:
///
///   same-type free function: for path1 ~= path2 where both have the same concrete type.
///     For GADT struct types (InductiveKeyPath.Leaf, InductiveKeyPath.Branch), they use
///     intensional auto-synthesized == but our free function is structurally more specific,
///     so it wins for concrete GADT types when Root and Value match.
///
///   cross-type static member: for path1 ~= path3 where lhs and rhs have different concrete types.
///     The stdlib ~=<T> cannot unify across different types, so only our static member applies.
///
/// Same Root and Value are required — different destinations are never extensionally equivalent.
public extension InductiveKeyPathElement {
    static func ~=(lhs: Self, rhs: some InductiveKeyPathElement<Root, Value>) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }
}

public func ~= <Root, Value, E: InductiveKeyPathElement>(
    lhs: E,
    rhs: E
) -> Bool where E.Root == Root, E.Value == Value {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

/// Cross-type overload: lhs and rhs are different concrete types with the same Root and Value.
/// Also handles existential operands via SE-0352 implicit opening — #inductive declares
/// `-> any InductiveKeyPathElement<Root,Value>`, so macro-produced paths are existentials
/// that the same-E overload above cannot accept.
public func ~= <Root, Value>(
    lhs: some InductiveKeyPathElement<Root, Value>,
    rhs: some InductiveKeyPathElement<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

// MARK: - Extensional partial order (>=~, <=~, >~, <~)

// Extensional counterparts to the intensional >=, <=, >, < protocol extension methods.
// As free functions with both operands generic, both sides can have any concrete
// InductiveKeyPathElement type (cross-type), and unlike ~= the Value types can differ
// (a superpath leads to a different destination than its subpath).
// Same Root constraint is preserved — prefix comparison across unrelated
// root types is not meaningful.
infix operator >=~: ComparisonPrecedence
infix operator <=~: ComparisonPrecedence
infix operator >~: ComparisonPrecedence
infix operator <~: ComparisonPrecedence

public func >=~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs)
}

public func <=~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs)
}

public func >~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
}

public func <~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs)
}
