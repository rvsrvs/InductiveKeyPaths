//
//  InductiveKeyPath+IntensionalEquality.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

extension InductiveKeyPath: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
            case (.leaf(let l), .leaf(let r)):
                return l == r
            case (.branch(let lkp, let lchild), .branch(let rkp, let rchild)):
                return lkp == rkp && lchild.isEqual(to: rchild)
            default:
                return false
        }
    }

    public func isEqual(to other: Self) -> Bool {
        return self == other
    }
}
