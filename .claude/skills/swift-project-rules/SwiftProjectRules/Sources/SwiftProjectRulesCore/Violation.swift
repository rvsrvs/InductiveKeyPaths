public struct Violation {
    public let file: String
    public let line: Int
    public let column: Int
    public let ruleID: String
    public let code: String
    public let fix: String

    public init(file: String, line: Int, column: Int, ruleID: String, code: String, fix: String) {
        self.file = file
        self.line = line
        self.column = column
        self.ruleID = ruleID
        self.code = code
        self.fix = fix
    }

    public var reportString: String {
        """
        FILE: \(file):\(line)
        RULE: \(ruleID)
        CODE: \(code)
        FIX:  \(fix)
        """
    }
}
