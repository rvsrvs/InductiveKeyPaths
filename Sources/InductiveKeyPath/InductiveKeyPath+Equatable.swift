//
//  InductiveKeyPath+Equatable.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

extension InductiveKeyPath: Equatable {
    public static func ==(lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
            case let (.leaf(l, _), .leaf(r, _)):
                l == r
            case let (.branch(lkp, _, lchild), .branch(rkp, _, rchild)):
                lkp == rkp && lchild.isEqual(to: rchild)
            default:
                false
        }
    }

    public func isEqual(to other: Self) -> Bool {
        self == other
    }
}
