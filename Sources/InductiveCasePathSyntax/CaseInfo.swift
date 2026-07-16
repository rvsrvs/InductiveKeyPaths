/// Metadata extracted from a single enum case, used by prism macro code generators.
public struct CaseInfo: Sendable {
    /// The case name as declared in the source enum.
    public let name: String
    /// The fully-qualified value type associated with the case (e.g. `"(String, Int)"`).
    public let valueType: String
    /// The number of associated-value parameters; 0 for cases with no payload.
    public let paramCount: Int

    /// Creates a `CaseInfo` with the given name, value type, and parameter count.
    public init(name: String, valueType: String, paramCount: Int) {
        self.name = name
        self.valueType = valueType
        self.paramCount = paramCount
    }
}
