// MARK: - CustomStringConvertible

extension AnyInductiveKeyPath: CustomStringConvertible {
    public var description: String {
        _inductiveDescription
    }
}
