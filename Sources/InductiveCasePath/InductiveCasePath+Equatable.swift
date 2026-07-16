extension InductiveCasePath: Equatable {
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
}
