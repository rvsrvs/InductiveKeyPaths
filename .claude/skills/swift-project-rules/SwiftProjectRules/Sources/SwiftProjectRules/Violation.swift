struct Violation {
    let file: String
    let line: Int
    let column: Int
    let ruleID: String
    let code: String
    let fix: String

    var reportString: String {
        """
        FILE: \(file):\(line)
        RULE: \(ruleID)
        CODE: \(code)
        FIX:  \(fix)
        """
    }
}
