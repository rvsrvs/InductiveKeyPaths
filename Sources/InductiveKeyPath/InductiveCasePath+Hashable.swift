extension InductiveCasePath: Hashable {
    public func hash(into hasher: inout Hasher) {
        for kp in componentKeyPaths {
            hasher.combine(kp)
        }
    }
}
