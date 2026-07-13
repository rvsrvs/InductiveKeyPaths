public struct CaseInfo: Sendable {
    public let name: String
    public let valueType: String
    public let paramCount: Int

    public init(name: String, valueType: String, paramCount: Int) {
        self.name = name
        self.valueType = valueType
        self.paramCount = paramCount
    }
}
