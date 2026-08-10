import SwiftParser
import SwiftProjectRulesCore
import SwiftSyntax
import Testing

@Suite("NoTopLevelFuncRule")
struct NoTopLevelFuncRuleTests {
    private func violations(in source: String) -> [Violation] {
        let tree = Parser.parse(source: source)
        let converter = SourceLocationConverter(fileName: "<test>", tree: tree)
        return NoTopLevelFuncRule().violations(in: tree, file: "<test>", converter: converter)
    }

    @Test
    func topLevelFuncIsViolation() {
        let source = "func foo() {}"
        let result = violations(in: source)
        #expect(result.count == 1)
        #expect(result.first?.ruleID == "no-top-level-func")
    }

    @Test
    func funcInsideStructIsAllowed() {
        let source = "struct S { func foo() {} }"
        #expect(violations(in: source).isEmpty)
    }

    @Test
    func funcInsideClassIsAllowed() {
        let source = "class C { func foo() {} }"
        #expect(violations(in: source).isEmpty)
    }

    @Test
    func funcInsideEnumIsAllowed() {
        let source = "enum E { func foo() {} }"
        #expect(violations(in: source).isEmpty)
    }

    @Test
    func funcInsideExtensionIsAllowed() {
        let source = "extension Int { func foo() {} }"
        #expect(violations(in: source).isEmpty)
    }

    @Test
    func funcInsideActorIsAllowed() {
        let source = "actor A { func foo() {} }"
        #expect(violations(in: source).isEmpty)
    }

    @Test
    func funcInsideProtocolIsAllowed() {
        let source = "protocol P { func foo() }"
        #expect(violations(in: source).isEmpty)
    }

    @Test
    func funcInsideTopLevelFuncIsViolation() {
        // A nested func inside another top-level func is caught because the outer
        // FunctionDeclSyntax ancestor short-circuits — but the outer func is flagged too.
        let source = "func outer() { func inner() {} }"
        let result = violations(in: source)
        // outer is flagged; inner is nested inside a FunctionDeclSyntax so not flagged
        #expect(result.count == 1)
        #expect(result.first?.code == "outer")
    }

    @Test
    func funcInsideFileScopeClosure() {
        // A func nested inside a file-scope closure expression must still be flagged.
        // Before the fix, ClosureExprSyntax was treated as a scope boundary and this
        // produced zero violations (false negative).
        let source = "let _ = { func helper() {} }()"
        let result = violations(in: source)
        #expect(result.count == 1)
        #expect(result.first?.ruleID == "no-top-level-func")
    }
}
