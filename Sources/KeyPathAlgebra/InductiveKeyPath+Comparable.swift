//
//  InductiveKeyPath+Comparable.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

@_spi(Internals) import InductiveKeyPath

extension InductiveKeyPath: Comparable {
    public func isSuperpath(of other: InductiveKeyPath<Root, some Any, some Any>) -> Bool {
        let mine = componentKeyPaths
        let theirs = other.componentKeyPaths
        guard mine.count <= theirs.count else { return false }
        return zip(mine, theirs).allSatisfy { $0 == $1 }
    }

    public func isSubpath(of other: InductiveKeyPath<Root, some Any, some Any>) -> Bool {
        other.isSuperpath(of: self)
    }

    public static func >=(lhs: Self, rhs: InductiveKeyPath<Root, some Any, some Any>) -> Bool {
        lhs.isSuperpath(of: rhs)
    }

    public static func <=(lhs: Self, rhs: InductiveKeyPath<Root, some Any, some Any>) -> Bool {
        lhs.isSubpath(of: rhs)
    }

    public static func >(lhs: Self, rhs: InductiveKeyPath<Root, some Any, some Any>) -> Bool {
        lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
    }

    public static func <(lhs: Self, rhs: InductiveKeyPath<Root, some Any, some Any>) -> Bool {
        lhs.isSubpath(of: rhs) && !rhs.isSubpath(of: lhs)
    }
}
