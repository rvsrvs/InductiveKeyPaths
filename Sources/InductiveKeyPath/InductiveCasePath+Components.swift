// MARK: - _InductiveKeyPathComponents

@_spi(Internals)
extension InductiveCasePath: _InductiveKeyPathComponents {
    public var componentKeyPaths: [AnyKeyPath] {
        switch self {
            case let .leaf(ck):
                return [ck]
            case let .branch(ck, child):
                if let childComponents = child as? any _InductiveKeyPathComponents {
                    return [ck] + childComponents.componentKeyPaths
                }
                return [ck]
        }
    }
}

// MARK: - Superpath / subpath predicates

@_spi(Internals)
public extension InductiveCasePath {
    func isSuperpath(of other: InductiveCasePath<Root, some Any, some Any>) -> Bool {
        let lc = componentKeyPaths, rc = other.componentKeyPaths
        guard lc.count <= rc.count else { return false }
        return zip(lc, rc).allSatisfy { $0 == $1 }
    }

    func isSubpath(of other: InductiveCasePath<Root, some Any, some Any>) -> Bool {
        other.isSuperpath(of: self)
    }
}

// MARK: - Extensional matching (~=)

@_spi(Internals)
public func ~= <Root, Next, V>(
    lhs: InductiveCasePath<Root, Next, V>,
    rhs: InductiveCasePath<Root, Next, V>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

public extension InductiveCasePath {
    static func ~=(lhs: Self, rhs: InductiveCasePath<Root, some Any, Value>) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }
}
