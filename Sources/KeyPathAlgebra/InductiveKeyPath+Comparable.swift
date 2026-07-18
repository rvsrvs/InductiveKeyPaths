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
