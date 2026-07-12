extension InductiveCasePath: Equatable {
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
}
