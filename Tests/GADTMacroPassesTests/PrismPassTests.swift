import GADTMacroPasses
import InductiveCasePathSyntax
import SwiftParser
import SwiftSyntax
import Testing

// MARK: - PrismAttachmentValidationPass Tests

@Suite("PrismAttachmentValidationPass")
struct PrismAttachmentValidationPassTests {
    // MARK: - Happy path

    @Test("accepts an enum declaration")
    func acceptsEnum() {
        let source = """
        @Prism
        public enum NetworkError { case timeout }
        """
        guard let (attr, decl) = Self.attributedDecl(from: source, as: EnumDeclSyntax.self) else {
            Issue.record("Could not parse source")
            return
        }
        let pass = PrismAttachmentValidationPass()
        let result = Result { try pass.run(PrismAttachmentValidationInput(attribute: attr, declaration: decl)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success")
            return
        }
        #expect(output.enumDecl.name.text == "NetworkError")
    }

    // MARK: - Error path

    @Test("rejects a struct declaration")
    func rejectsStruct() {
        let source = """
        @Prism
        public struct BadTarget {}
        """
        guard let (attr, decl) = Self.attributedDecl(from: source, as: StructDeclSyntax.self) else {
            Issue.record("Could not parse source")
            return
        }
        let pass = PrismAttachmentValidationPass()
        #expect(throws: GADTPassError.self) {
            try pass.run(PrismAttachmentValidationInput(attribute: attr, declaration: decl))
        }
    }

    @Test("rejects a class declaration")
    func rejectsClass() {
        let source = """
        @Prism
        public class BadTarget {}
        """
        guard let (attr, decl) = Self.attributedDecl(from: source, as: ClassDeclSyntax.self) else {
            Issue.record("Could not parse source")
            return
        }
        let pass = PrismAttachmentValidationPass()
        #expect(throws: GADTPassError.self) {
            try pass.run(PrismAttachmentValidationInput(attribute: attr, declaration: decl))
        }
    }
}

// MARK: - PrismCaseCollectionPass Tests

@Suite("PrismCaseCollectionPass")
struct PrismCaseCollectionPassTests {
    @Test("collects zero-payload case with Void value type")
    func zeroPayloadCase() throws(GADTPassError) {
        let enumDecl = Self.parseEnum("public enum E { case noPayload }")
        let pass = PrismCaseCollectionPass()
        let output = try pass.run(PrismCaseCollectionInput(enumDecl: enumDecl))
        #expect(output.cases.count == 1)
        #expect(output.cases[0].name == "noPayload")
        #expect(output.cases[0].valueType == "Void")
        #expect(output.cases[0].paramCount == 0)
    }

    @Test("collects single-payload case with concrete value type")
    func singlePayloadCase() throws(GADTPassError) {
        let enumDecl = Self.parseEnum("public enum E { case timeout(_ v: Duration) }")
        let pass = PrismCaseCollectionPass()
        let output = try pass.run(PrismCaseCollectionInput(enumDecl: enumDecl))
        #expect(output.cases.count == 1)
        #expect(output.cases[0].name == "timeout")
        #expect(output.cases[0].valueType == "Duration")
        #expect(output.cases[0].paramCount == 1)
    }

    @Test("collects two-payload case as tuple value type")
    func twoPayloadCase() throws(GADTPassError) {
        let enumDecl = Self.parseEnum("public enum E { case pair(_ a: Int, _ b: String) }")
        let pass = PrismCaseCollectionPass()
        let output = try pass.run(PrismCaseCollectionInput(enumDecl: enumDecl))
        #expect(output.cases.count == 1)
        #expect(output.cases[0].name == "pair")
        #expect(output.cases[0].valueType == "(Int, String)")
        #expect(output.cases[0].paramCount == 2)
    }

    @Test("collects multiple cases in declaration order")
    func multipleCases() throws(GADTPassError) {
        let enumDecl = Self.parseEnum("public enum E { case a; case b(Int); case c }")
        let pass = PrismCaseCollectionPass()
        let output = try pass.run(PrismCaseCollectionInput(enumDecl: enumDecl))
        #expect(output.cases.count == 3)
        #expect(output.cases[0].name == "a")
        #expect(output.cases[1].name == "b")
        #expect(output.cases[2].name == "c")
    }

    @Test("empty enum produces empty case list")
    func emptyEnum() throws(GADTPassError) {
        let enumDecl = Self.parseEnum("public enum E {}")
        let pass = PrismCaseCollectionPass()
        let output = try pass.run(PrismCaseCollectionInput(enumDecl: enumDecl))
        #expect(output.cases.isEmpty)
    }
}

// MARK: - PrismHopEnumEmissionPass Tests

@Suite("PrismHopEnumEmissionPass")
struct PrismHopEnumEmissionPassTests {
    @Test("emits zero-byte enum named {CaseName}Hop")
    func emitsHopEnum() throws(GADTPassError) {
        let pass = PrismHopEnumEmissionPass()
        let caseInfo = CaseInfo(name: "timeout", valueType: "Duration", paramCount: 1)
        let output = try pass.run(PrismHopEnumEmissionInput(caseInfo: caseInfo))
        #expect(output.hopDecl.name.text == "TimeoutHop")
        #expect(output.hopDecl.memberBlock.members.isEmpty)
    }

    @Test("capitalises single-letter case name")
    func singleLetterCase() throws(GADTPassError) {
        let pass = PrismHopEnumEmissionPass()
        let caseInfo = CaseInfo(name: "a", valueType: "Void", paramCount: 0)
        let output = try pass.run(PrismHopEnumEmissionInput(caseInfo: caseInfo))
        #expect(output.hopDecl.name.text == "AHop")
    }

    @Test("UpperCamelCases underscore-separated case name")
    func underscoreCase() throws(GADTPassError) {
        let pass = PrismHopEnumEmissionPass()
        let caseInfo = CaseInfo(name: "network_error", valueType: "Void", paramCount: 0)
        let output = try pass.run(PrismHopEnumEmissionInput(caseInfo: caseInfo))
        // "network_error" → upperCamelCased → "NetworkError" → hop name "NetworkErrorHop"
        #expect(output.hopDecl.name.text == "NetworkErrorHop")
    }

    @Test("hop enum is public")
    func hopEnumIsPublic() throws(GADTPassError) {
        let pass = PrismHopEnumEmissionPass()
        let caseInfo = CaseInfo(name: "foo", valueType: "Void", paramCount: 0)
        let output = try pass.run(PrismHopEnumEmissionInput(caseInfo: caseInfo))
        let modifiers = output.hopDecl.modifiers.map(\.name.text)
        #expect(modifiers.contains("public"))
    }
}

// MARK: - PrismCasePathStructEmissionPass Tests

@Suite("PrismCasePathStructEmissionPass")
struct PrismCasePathStructEmissionPassTests {
    @Test("emits struct named {CaseName}Path")
    func emitsPathStruct() throws(GADTPassError) {
        let pass = PrismCasePathStructEmissionPass()
        let caseInfo = CaseInfo(name: "timeout", valueType: "Duration", paramCount: 1)
        let output = try pass.run(PrismCasePathStructEmissionInput(caseInfo: caseInfo, typeName: "NetworkError"))
        #expect(output.structDecl.name.text == "TimeoutPath")
    }

    @Test("emitted struct conforms to DependentTypes")
    func structConformsToDependentTypes() throws(GADTPassError) {
        let pass = PrismCasePathStructEmissionPass()
        let caseInfo = CaseInfo(name: "foo", valueType: "Int", paramCount: 1)
        let output = try pass.run(PrismCasePathStructEmissionInput(caseInfo: caseInfo, typeName: "MyEnum"))
        let inheritedTypes = output.structDecl.inheritanceClause?.inheritedTypes.map(\.type.trimmedDescription) ?? []
        #expect(inheritedTypes.contains("DependentTypes"))
    }

    @Test("emitted struct has public static let value binding")
    func structHasValueBinding() throws(GADTPassError) {
        let pass = PrismCasePathStructEmissionPass()
        let caseInfo = CaseInfo(name: "bar", valueType: "String", paramCount: 1)
        let output = try pass.run(PrismCasePathStructEmissionInput(caseInfo: caseInfo, typeName: "MyEnum"))
        let members = output.structDecl.memberBlock.members
        #expect(!members.isEmpty)
        let hasValueBinding = members.contains { item in
            guard let varDecl = item.decl.as(VariableDeclSyntax.self) else { return false }
            return varDecl.bindings.contains { $0.pattern.trimmedDescription == "value" }
        }
        #expect(hasValueBinding)
    }

    @Test("struct is public")
    func structIsPublic() throws(GADTPassError) {
        let pass = PrismCasePathStructEmissionPass()
        let caseInfo = CaseInfo(name: "baz", valueType: "Void", paramCount: 0)
        let output = try pass.run(PrismCasePathStructEmissionInput(caseInfo: caseInfo, typeName: "E"))
        let modifiers = output.structDecl.modifiers.map(\.name.text)
        #expect(modifiers.contains("public"))
    }
}

// MARK: - PrismExtractWitnessEmissionPass Tests

@Suite("PrismExtractWitnessEmissionPass")
struct PrismExtractWitnessEmissionPassTests {
    @Test("emits enum named _{CaseName}Prism")
    func emitsWitnessEnum() throws(GADTPassError) {
        let pass = PrismExtractWitnessEmissionPass()
        let caseInfo = CaseInfo(name: "timeout", valueType: "Duration", paramCount: 1)
        let output = try pass.run(PrismExtractWitnessEmissionInput(caseInfo: caseInfo, typeName: "NetworkError"))
        #expect(output.witnessDecl.name.text == "_TimeoutPrism")
    }

    @Test("witness enum conforms to PrismExtract")
    func witnessConformsToPrismExtract() throws(GADTPassError) {
        let pass = PrismExtractWitnessEmissionPass()
        let caseInfo = CaseInfo(name: "foo", valueType: "Int", paramCount: 1)
        let output = try pass.run(PrismExtractWitnessEmissionInput(caseInfo: caseInfo, typeName: "MyEnum"))
        let inheritedTypes = output.witnessDecl.inheritanceClause?.inheritedTypes.map(\.type.trimmedDescription) ?? []
        #expect(inheritedTypes.contains("PrismExtract"))
    }

    @Test("witness enum has _prismExtract and _prismEmbed static methods")
    func witnessHasStaticMethods() throws(GADTPassError) {
        let pass = PrismExtractWitnessEmissionPass()
        let caseInfo = CaseInfo(name: "bar", valueType: "String", paramCount: 1)
        let output = try pass.run(PrismExtractWitnessEmissionInput(caseInfo: caseInfo, typeName: "MyEnum"))
        let members = output.witnessDecl.memberBlock.members
        let funcNames = members.compactMap { item -> String? in
            item.decl.as(FunctionDeclSyntax.self)?.name.text
        }
        #expect(funcNames.contains("_prismExtract"))
        #expect(funcNames.contains("_prismEmbed"))
    }

    @Test("witness enum is public")
    func witnessIsPublic() throws(GADTPassError) {
        let pass = PrismExtractWitnessEmissionPass()
        let caseInfo = CaseInfo(name: "baz", valueType: "Void", paramCount: 0)
        let output = try pass.run(PrismExtractWitnessEmissionInput(caseInfo: caseInfo, typeName: "E"))
        let modifiers = output.witnessDecl.modifiers.map(\.name.text)
        #expect(modifiers.contains("public"))
    }

    @Test("zero-payload case emits return () in _prismExtract body")
    func zeroPayloadExtractBody() throws(GADTPassError) {
        let pass = PrismExtractWitnessEmissionPass()
        let caseInfo = CaseInfo(name: "empty", valueType: "Void", paramCount: 0)
        let output = try pass.run(PrismExtractWitnessEmissionInput(caseInfo: caseInfo, typeName: "E"))
        let extractFunc = output.witnessDecl.memberBlock.members.compactMap { item in
            item.decl.as(FunctionDeclSyntax.self)
        }.first { $0.name.text == "_prismExtract" }
        #expect(extractFunc != nil)
        // Verify return type is Optional<Void>
        let returnType = extractFunc?.signature.returnClause?.type.trimmedDescription
        #expect(returnType == "Void?")
    }

    @Test("two-payload case name suffix is _{CaseName}Prism with UpperCamelCase")
    func twoPayloadWitnessName() throws(GADTPassError) {
        let pass = PrismExtractWitnessEmissionPass()
        let caseInfo = CaseInfo(name: "networkError", valueType: "(Int, String)", paramCount: 2)
        let output = try pass.run(PrismExtractWitnessEmissionInput(caseInfo: caseInfo, typeName: "Errors"))
        #expect(output.witnessDecl.name.text == "_NetworkErrorPrism")
    }
}

// MARK: - Helpers

extension PrismAttachmentValidationPassTests {
    static func attributedDecl<D: DeclGroupSyntax>(
        from source: String,
        as _: D.Type
    ) -> (AttributeSyntax, D)? {
        let file = Parser.parse(source: source)
        guard let stmt = file.statements.first,
              let decl = stmt.item.as(D.self),
              let attr = extractFirstAttribute(from: DeclSyntax(decl)) else { return nil }
        return (attr, decl)
    }

    private static func extractFirstAttribute(from decl: DeclSyntax) -> AttributeSyntax? {
        if let s = decl.as(StructDeclSyntax.self) {
            return s.attributes.first?.as(AttributeSyntax.self)
        }
        if let e = decl.as(EnumDeclSyntax.self) {
            return e.attributes.first?.as(AttributeSyntax.self)
        }
        if let c = decl.as(ClassDeclSyntax.self) {
            return c.attributes.first?.as(AttributeSyntax.self)
        }
        return nil
    }
}

extension PrismCaseCollectionPassTests {
    static func parseEnum(_ source: String) -> EnumDeclSyntax {
        let file = Parser.parse(source: source)
        // swiftlint:disable:next force_unwrapping
        return file.statements.first!.item.as(EnumDeclSyntax.self)!
    }
}
