// MARK: - componentKeyPaths

public extension InductiveCasePath {
    var componentKeyPaths: [String] {
        switch self {
            case let .leaf(_, name):
                [name]
            case let .branch(_, name, child):
                [name] + child.componentKeyPaths
        }
    }
}

// MARK: - Superpath / subpath predicates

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
