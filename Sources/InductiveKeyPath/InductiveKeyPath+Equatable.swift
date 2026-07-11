//
//  InductiveKeyPath+Equatable.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

extension InductiveKeyPath: Equatable {
    public static func ==(lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
            case let (.leaf(l), .leaf(r)):
                l == r
            case let (.branch(lkp, lchild), .branch(rkp, rchild)):
                lkp == rkp && lchild.isEqual(to: rchild)
            default:
                false
        }
    }

    public func isEqual(to other: Self) -> Bool {
        self == other
    }
}
