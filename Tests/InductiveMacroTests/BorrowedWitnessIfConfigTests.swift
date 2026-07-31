import InductiveCasePathSyntax
import SwiftParser
import SwiftSyntax
import Testing

@Suite("BorrowedWitness #if pure evaluator")
struct BorrowedWitnessIfConfigTests {
    // MARK: - Condition AST

    @Test
    func trueLiteralIsActive() {
        let expr = parseExpr("true")
        #expect(isIfConfigConditionActive(expr, activeFlags: []) == true)
    }

    @Test
    func falseLiteralIsInactive() {
        let expr = parseExpr("false")
        #expect(isIfConfigConditionActive(expr, activeFlags: []) == false)
    }

    @Test
    func embeddedFlagUnset() {
        let bare = parseExpr("EMBEDDED_SWIFT")
        let negated = parseExpr("!EMBEDDED_SWIFT")
        #expect(isIfConfigConditionActive(bare, activeFlags: []) == false)
        #expect(isIfConfigConditionActive(negated, activeFlags: []) == true)
    }

    @Test
    func embeddedFlagSet() {
        let bare = parseExpr("EMBEDDED_SWIFT")
        let negated = parseExpr("!EMBEDDED_SWIFT")
        let flags: Set = ["EMBEDDED_SWIFT"]
        #expect(isIfConfigConditionActive(bare, activeFlags: flags) == true)
        #expect(isIfConfigConditionActive(negated, activeFlags: flags) == false)
    }

    @Test
    func unknownIdentifierInactive() {
        let expr = parseExpr("SOME_OTHER_FLAG")
        #expect(isIfConfigConditionActive(expr, activeFlags: ["SOME_OTHER_FLAG"]) == false)
    }

    @Test
    func elseClauseNilConditionIsActive() {
        #expect(isIfConfigConditionActive(nil, activeFlags: []) == true)
    }

    // MARK: - Member walk with activeFlags

    @Test
    func falseArmMemberExcluded() {
        let proto = parseProtocol(
            """
            protocol P {
            #if false
                var hidden: Int { get }
            #endif
                var visible: Int { get }
            }
            """
        )
        let reqs = proto.borrowedWitnessRequirements(activeFlags: [])
        #expect(reqs.properties.map(\.name) == ["visible"])
    }

    @Test
    func notEmbeddedArmPresentWhenFlagsEmpty() {
        let proto = parseProtocol(
            """
            protocol P {
            #if !EMBEDDED_SWIFT
                var componentKeyPaths: [String] { get }
            #endif
                var keyPath: Int { get }
            }
            """
        )
        let reqs = proto.borrowedWitnessRequirements(activeFlags: [])
        #expect(Set(reqs.properties.map(\.name)) == ["componentKeyPaths", "keyPath"])
    }

    @Test
    func notEmbeddedArmExcludedWhenFlagSet() {
        let proto = parseProtocol(
            """
            protocol P {
            #if !EMBEDDED_SWIFT
                var componentKeyPaths: [String] { get }
            #endif
                var keyPath: Int { get }
            }
            """
        )
        let reqs = proto.borrowedWitnessRequirements(activeFlags: ["EMBEDDED_SWIFT"])
        #expect(reqs.properties.map(\.name) == ["keyPath"])
    }

    @Test
    func embeddedArmOnlyWhenFlagSet() {
        let proto = parseProtocol(
            """
            protocol P {
            #if EMBEDDED_SWIFT
                var embeddedOnly: Int { get }
            #else
                var fullOnly: Int { get }
            #endif
            }
            """
        )
        let unset = proto.borrowedWitnessRequirements(activeFlags: [])
        #expect(unset.properties.map(\.name) == ["fullOnly"])
        let set = proto.borrowedWitnessRequirements(activeFlags: ["EMBEDDED_SWIFT"])
        #expect(set.properties.map(\.name) == ["embeddedOnly"])
    }
}

// MARK: - Parse helpers

private func parseExpr(_ source: String) -> ExprSyntax {
    // Parse as a single expression statement wrapper.
    let tree = Parser.parse(source: "let _ = \(source)")
    if let binding = tree.statements.first?.item.as(VariableDeclSyntax.self),
       let initValue = binding.bindings.first?.initializer?.value
    {
        return initValue
    }
    Issue.record("failed to parse expression: \(source)")
    return ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("false")))
}

private func parseProtocol(_ source: String) -> ProtocolDeclSyntax {
    let tree = Parser.parse(source: source)
    guard let proto = tree.statements.first?.item.as(ProtocolDeclSyntax.self) else {
        Issue.record("expected ProtocolDeclSyntax")
        return ProtocolDeclSyntax(
            name: .identifier("P"),
            memberBlock: MemberBlockSyntax(members: [])
        )
    }
    return proto
}
