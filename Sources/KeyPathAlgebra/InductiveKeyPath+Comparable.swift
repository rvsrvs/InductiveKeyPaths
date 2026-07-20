import InductiveKeyPath

public extension InductiveKeyPathElement {
    func isSuperpath(of other: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        let mine = componentKeyPaths
        let theirs = other.componentKeyPaths
        guard mine.count <= theirs.count else { return false }
        return zip(mine, theirs).allSatisfy { $0 == $1 }
    }

    func isSubpath(of other: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        other.isSuperpath(of: self)
    }

    static func >=(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSuperpath(of: rhs)
    }

    static func <=(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSubpath(of: rhs)
    }

    static func >(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
    }

    static func <(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSubpath(of: rhs) && !rhs.isSubpath(of: lhs)
    }
}

// MARK: - Free-function overloads for existential operands

//
// #inductive declares `-> any InductiveKeyPathElement<Root,Value>`, so macro-produced
// paths are existentials. Static protocol-extension operators can't dispatch on an
// existential self; these free functions mirror the >=~/<=~/>/< family pattern and
// let SE-0352 open each existential to its concrete conforming type.

public func >= <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs)
}

public func <= <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs)
}

public func > <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
}

public func < <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs)
}
