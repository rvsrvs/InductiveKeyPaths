//
//  InductiveKeyPath+Comparable.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

@_spi(Internals) import InductiveKeyPath

extension InductiveKeyPath: Comparable {
    public func isSuperpath<N, OtherValue>(of other: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        let mine   = componentKeyPaths
        let theirs = other.componentKeyPaths
        guard mine.count <= theirs.count else { return false }
        return zip(mine, theirs).allSatisfy { $0 == $1 }
    }

    public func isSubpath<N, OtherValue>(of other: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        other.isSuperpath(of: self)
    }

    public static func >= <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSuperpath(of: rhs)
    }

    public static func <= <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSubpath(of: rhs)
    }

    public static func > <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
    }

    public static func < <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSubpath(of: rhs) && !rhs.isSubpath(of: lhs)
    }
}
