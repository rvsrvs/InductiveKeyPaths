extension InductiveCasePath: Hashable {
    public func hash(into hasher: inout Hasher) {
        switch self {
            case let .leaf(ck):
                hasher.combine(0)
                hasher.combine(ck)
            case let .branch(ck, _):
                hasher.combine(1)
                hasher.combine(ck)
        }
    }
}
