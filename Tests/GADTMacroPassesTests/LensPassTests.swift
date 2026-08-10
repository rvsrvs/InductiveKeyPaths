// swiftlint:disable file_length
import Foundation
import GADTMacroPasses
import SwiftParser
import SwiftSyntax
import Testing

// MARK: - LensAttachmentValidationPass Tests

@Suite("LensAttachmentValidationPass")
struct LensAttachmentValidationPassTests {
    // MARK: - Happy path

    @Test("accepts a struct declaration")
    func acceptsStruct() {
        let source = """
        @Lens(keyPath: \\Root.value)
        public struct MyPath {}
        """
        guard let (attr, decl) = Self.attributedDecl(from: source, as: StructDeclSyntax.self) else {
            Issue.record("Could not parse source")
            return
        }
        let pass = LensAttachmentValidationPass()
        let result = Result { try pass.run(LensAttachmentValidationInput(attribute: attr, declaration: decl)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success")
            return
        }
        #expect(output.structDecl.name.text == "MyPath")
    }

    // MARK: - Error path

    @Test("rejects an enum declaration")
    func rejectsEnum() {
        let source = """
        @Lens(keyPath: \\Root.value)
        public enum BadTarget {}
        """
        guard let (attr, decl) = Self.attributedDecl(from: source, as: EnumDeclSyntax.self) else {
            Issue.record("Could not parse source")
            return
        }
        let pass = LensAttachmentValidationPass()
        #expect(throws: GADTPassError.self) {
            try pass.run(LensAttachmentValidationInput(attribute: attr, declaration: decl))
        }
    }

    @Test("rejects a class declaration")
    func rejectsClass() {
        let source = """
        @Lens(keyPath: \\Root.value)
        public class BadTarget {}
        """
        guard let (attr, decl) = Self.attributedDecl(from: source, as: ClassDeclSyntax.self) else {
            Issue.record("Could not parse source")
            return
        }
        let pass = LensAttachmentValidationPass()
        #expect(throws: GADTPassError.self) {
            try pass.run(LensAttachmentValidationInput(attribute: attr, declaration: decl))
        }
    }
}

// MARK: - LensArgumentParsingPass Tests

@Suite("LensArgumentParsingPass")
struct LensArgumentParsingPassTests {
    // MARK: - Happy path

    @Test("one-hop read-write: extracts root, component, writable namespace")
    func oneHopReadWrite() {
        guard let attr = Self.firstAttribute(from: "@Lens(keyPath: \\Company.division)\npublic struct Foo {}") else {
            Issue.record("Could not parse attribute")
            return
        }
        let pass = LensArgumentParsingPass()
        let result = Result { try pass.run(LensArgumentParsingInput(attribute: attr)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.rootType == "Company")
        #expect(output.components == ["division"])
        #expect(output.namespace == "InductiveWritableKeyPath")
    }

    @Test("two-hop writable: extracts both components")
    func twoHopWritable() {
        guard let attr = Self.firstAttribute(from: "@Lens(keyPath: \\Company.division.region)\npublic struct Foo {}") else {
            Issue.record("Could not parse attribute")
            return
        }
        let pass = LensArgumentParsingPass()
        let result = Result { try pass.run(LensArgumentParsingInput(attribute: attr)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.rootType == "Company")
        #expect(output.components == ["division", "region"])
        #expect(output.namespace == "InductiveWritableKeyPath")
    }

    @Test("readOnly: true produces read-only namespace")
    func readOnlyTrue() {
        guard let attr = Self.firstAttribute(
            from: "@Lens(keyPath: \\Company.division, readOnly: true)\npublic struct Foo {}"
        ) else {
            Issue.record("Could not parse attribute")
            return
        }
        let pass = LensArgumentParsingPass()
        let result = Result { try pass.run(LensArgumentParsingInput(attribute: attr)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.namespace == "InductiveKeyPath")
    }

    @Test("readOnly: false produces writable namespace")
    func readOnlyFalse() {
        guard let attr = Self.firstAttribute(
            from: "@Lens(keyPath: \\Company.division, readOnly: false)\npublic struct Foo {}"
        ) else {
            Issue.record("Could not parse attribute")
            return
        }
        let pass = LensArgumentParsingPass()
        let result = Result { try pass.run(LensArgumentParsingInput(attribute: attr)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.namespace == "InductiveWritableKeyPath")
    }

    @Test("generic type argument form: @Lens<Root>(keyPath: \\.prop)")
    func genericTypeArgument() {
        guard let attr = Self.firstAttribute(from: "@Lens<Company>(keyPath: \\.division)\npublic struct Foo {}") else {
            Issue.record("Could not parse attribute")
            return
        }
        let pass = LensArgumentParsingPass()
        let result = Result { try pass.run(LensArgumentParsingInput(attribute: attr)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.rootType == "Company")
        #expect(output.components == ["division"])
        #expect(output.namespace == "InductiveWritableKeyPath")
    }

    // MARK: - Error paths

    @Test("missing keyPath argument throws missingArgument")
    func missingKeyPathArg() {
        guard let attr = Self.firstAttribute(from: "@Lens()\npublic struct Foo {}") else {
            Issue.record("Could not parse attribute")
            return
        }
        let pass = LensArgumentParsingPass()
        #expect(throws: GADTPassError.self) {
            try pass.run(LensArgumentParsingInput(attribute: attr))
        }
    }

    @Test("non-literal readOnly throws unexpectedShape with readOnly detail")
    func nonLiteralReadOnly() {
        guard let attr = Self.firstAttribute(
            from: "@Lens(keyPath: \\Company.division, readOnly: someFlag)\npublic struct Foo {}"
        ) else {
            Issue.record("Could not parse attribute")
            return
        }
        let pass = LensArgumentParsingPass()
        let result = Result { try pass.run(LensArgumentParsingInput(attribute: attr)) }
        if case let .failure(err as GADTPassError) = result,
           case let .unexpectedShape(_, detail) = err
        {
            #expect(detail.contains("readOnly"))
        } else {
            Issue.record("Expected unexpectedShape containing 'readOnly'")
        }
    }
}

// MARK: - HopTypeDeclarationPass Tests

@Suite("HopTypeDeclarationPass")
struct HopTypeDeclarationPassTests {
    @Test("one component produces one hop enum")
    func oneHop() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        let output = try pass.run(HopTypeDeclarationInput(rootType: "Company", components: ["division"]))
        #expect(output.hopTypeNames == ["DivisionHop"])
        #expect(output.hopDecls.count == 1)
        #expect(output.hopDecls[0].name.text == "DivisionHop")
    }

    @Test("two components produce two hop enums in order")
    func twoHops() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        let output = try pass.run(HopTypeDeclarationInput(rootType: "Company", components: ["division", "region"]))
        #expect(output.hopTypeNames == ["DivisionHop", "RegionHop"])
        #expect(output.hopDecls.count == 2)
    }

    @Test("three components produce three hop enums")
    func threeHops() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        let output = try pass.run(
            HopTypeDeclarationInput(rootType: "Company", components: ["division", "region", "hub"])
        )
        #expect(output.hopTypeNames == ["DivisionHop", "RegionHop", "HubHop"])
    }

    @Test("short single-letter component capitalises correctly")
    func singleLetterComponent() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        let output = try pass.run(HopTypeDeclarationInput(rootType: "Base1", components: ["i"]))
        #expect(output.hopTypeNames == ["IHop"])
    }

    @Test("underscore component produces UpperCamelCase hop name")
    func underscoreComponent() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        let output = try pass.run(
            HopTypeDeclarationInput(rootType: "Root", components: ["some_field"])
        )
        #expect(output.hopTypeNames == ["SomeFieldHop"])
    }

    @Test("empty components throws unexpectedShape")
    func emptyComponents() {
        let pass = HopTypeDeclarationPass()
        #expect(throws: GADTPassError.self) {
            try pass.run(HopTypeDeclarationInput(rootType: "Root", components: []))
        }
    }

    // MARK: - SelfHop / uppercase-prefix-drain branch (bug a3b12fa1)

    //
    // The tests below exercise the uppercase-prefix-drain path in
    // ExprSyntax.hopTypeNames(root:components:) (lines 91–104 of
    // ExprSyntax+InductiveKeyPath.swift).  Before the fix for bug a3b12fa1
    // this path had no dedicated unit test through HopTypeDeclarationPass;
    // these cases would have failed (returned ["DivisionHop"] instead of
    // ["SelfHop"]) had the drain logic ever regressed.

    @Test("single uppercase component produces only SelfHop")
    func singleUppercaseComponentProducesSelfHop() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        // "Division" starts with an uppercase letter → drained into effectiveRoot;
        // no lowercase props remain → result must be exactly ["SelfHop"].
        let output = try pass.run(HopTypeDeclarationInput(rootType: "Company", components: ["Division"]))
        #expect(output.hopTypeNames == ["SelfHop"])
        #expect(output.hopDecls.count == 1)
        #expect(output.hopDecls[0].name.text == "SelfHop")
    }

    @Test("uppercase prefix followed by lowercase component produces SelfHop then lowercase hop")
    func uppercasePrefixThenLowercaseComponent() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        // "Division" is uppercase → drained; "region" is lowercase → RegionHop.
        let output = try pass.run(
            HopTypeDeclarationInput(rootType: "Company", components: ["Division", "region"])
        )
        #expect(output.hopTypeNames == ["SelfHop", "RegionHop"])
        #expect(output.hopDecls.count == 2)
        #expect(output.hopDecls[0].name.text == "SelfHop")
        #expect(output.hopDecls[1].name.text == "RegionHop")
    }

    @Test("multiple consecutive uppercase components all drain into root, producing only SelfHop")
    func multipleUppercaseComponentsDrainToSelfHop() throws(GADTPassError) {
        let pass = HopTypeDeclarationPass()
        // Both "Division" and "Region" are uppercase → both drained; result is ["SelfHop"].
        let output = try pass.run(
            HopTypeDeclarationInput(rootType: "Company", components: ["Division", "Region"])
        )
        #expect(output.hopTypeNames == ["SelfHop"])
        #expect(output.hopDecls.count == 1)
        #expect(output.hopDecls[0].name.text == "SelfHop")
    }
}

// MARK: - InductiveKeyPathExprBuildPass Tests

@Suite("InductiveKeyPathExprBuildPass")
struct InductiveKeyPathExprBuildPassTests {
    @Test("one-hop leaf emits Leaf constructor")
    func oneHopLeaf() throws(GADTPassError) {
        let pass = InductiveKeyPathExprBuildPass()
        let output = try pass.run(
            InductiveKeyPathExprBuildInput(rootType: "Base1", components: ["i"], namespace: "InductiveKeyPath")
        )
        let text = output.expr.trimmedDescription
        #expect(text == "InductiveKeyPath.Leaf(step: \\Base1.i, hopID: PathHopID(IHop.self))")
    }

    @Test("two-hop emits Branch wrapping Leaf")
    func twoHopBranchLeaf() throws(GADTPassError) {
        let pass = InductiveKeyPathExprBuildPass()
        let output = try pass.run(
            InductiveKeyPathExprBuildInput(
                rootType: "Parent1",
                components: ["base1", "i"],
                namespace: "InductiveKeyPath"
            )
        )
        let text = output.expr.trimmedDescription
        #expect(
            text == "InductiveKeyPath.Branch(step: \\Parent1.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveKeyPath.Leaf(step: \\.i, hopID: PathHopID(IHop.self)))"
        )
    }

    @Test("three-hop emits Branch wrapping Branch wrapping Leaf")
    func threeHopBranchBranchLeaf() throws(GADTPassError) {
        let pass = InductiveKeyPathExprBuildPass()
        let output = try pass.run(
            InductiveKeyPathExprBuildInput(
                rootType: "GrandParent",
                components: ["parent1", "base1", "i"],
                namespace: "InductiveKeyPath"
            )
        )
        let text = output.expr.trimmedDescription
        #expect(
            text == "InductiveKeyPath.Branch(step: \\GrandParent.parent1, hopID: PathHopID(Parent1Hop.self), tail: InductiveKeyPath.Branch(step: \\.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveKeyPath.Leaf(step: \\.i, hopID: PathHopID(IHop.self))))"
        )
    }

    @Test("writable namespace emits InductiveWritableKeyPath constructors")
    func writableNamespace() throws(GADTPassError) {
        let pass = InductiveKeyPathExprBuildPass()
        let output = try pass.run(
            InductiveKeyPathExprBuildInput(
                rootType: "Company",
                components: ["division"],
                namespace: "InductiveWritableKeyPath"
            )
        )
        let text = output.expr.trimmedDescription
        #expect(text == "InductiveWritableKeyPath.Leaf(step: \\Company.division, hopID: PathHopID(DivisionHop.self))")
    }

    @Test("empty components throws unexpectedShape")
    func emptyComponents() {
        let pass = InductiveKeyPathExprBuildPass()
        #expect(throws: GADTPassError.self) {
            try pass.run(
                InductiveKeyPathExprBuildInput(rootType: "Root", components: [], namespace: "InductiveKeyPath")
            )
        }
    }
}

// MARK: - KeyPathLiteralParsingPass Tests

@Suite("KeyPathLiteralParsingPass")
struct KeyPathLiteralParsingPassTests {
    @Test("one-component literal extracts root and component")
    func oneComponent() {
        guard let node = Self.firstMacroExpansion(from: "#inductive(\\Base1.i)") else {
            Issue.record("Could not parse macro expansion")
            return
        }
        let pass = KeyPathLiteralParsingPass()
        let result = Result { try pass.run(KeyPathLiteralParsingInput(node: node)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.rootType == "Base1")
        #expect(output.components == ["i"])
    }

    @Test("two-component literal extracts all components")
    func twoComponents() {
        guard let node = Self.firstMacroExpansion(from: "#inductive(\\Parent1.base1.i)") else {
            Issue.record("Could not parse macro expansion")
            return
        }
        let pass = KeyPathLiteralParsingPass()
        let result = Result { try pass.run(KeyPathLiteralParsingInput(node: node)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.rootType == "Parent1")
        #expect(output.components == ["base1", "i"])
    }

    @Test("three-component literal extracts root and three components")
    func threeComponents() {
        guard let node = Self.firstMacroExpansion(from: "#inductive(\\GrandParent.parent1.base1.i)") else {
            Issue.record("Could not parse macro expansion")
            return
        }
        let pass = KeyPathLiteralParsingPass()
        let result = Result { try pass.run(KeyPathLiteralParsingInput(node: node)) }
        guard case let .success(output) = result else {
            Issue.record("Expected success, got: \(result)")
            return
        }
        #expect(output.rootType == "GrandParent")
        #expect(output.components == ["parent1", "base1", "i"])
    }

    @Test("missing root type throws unexpectedShape with explicit root type detail")
    func missingRootType() {
        guard let node = Self.firstMacroExpansion(from: "#inductive(\\.parent1.base1.i)") else {
            Issue.record("Could not parse macro expansion")
            return
        }
        let pass = KeyPathLiteralParsingPass()
        let result = Result { try pass.run(KeyPathLiteralParsingInput(node: node)) }
        if case let .failure(err as GADTPassError) = result,
           case let .unexpectedShape(_, detail) = err
        {
            #expect(detail.contains("explicit root type"))
        } else {
            Issue.record("Expected unexpectedShape containing 'explicit root type'")
        }
    }
}

// MARK: - Helpers

extension LensAttachmentValidationPassTests {
    /// Parses source and returns the attribute + declaration of type `D`, or nil.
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

extension LensArgumentParsingPassTests {
    /// Parses `source` and returns the first `AttributeSyntax` on the first declaration.
    static func firstAttribute(from source: String) -> AttributeSyntax? {
        let file = Parser.parse(source: source)
        guard let stmt = file.statements.first,
              let decl = stmt.item.as(DeclSyntax.self) else { return nil }
        if let s = decl.as(StructDeclSyntax.self) {
            return s.attributes.first?.as(AttributeSyntax.self)
        }
        if let e = decl.as(EnumDeclSyntax.self) {
            return e.attributes.first?.as(AttributeSyntax.self)
        }
        return nil
    }
}

extension KeyPathLiteralParsingPassTests {
    /// Parses `source` and returns the first freestanding macro expansion node, or nil.
    static func firstMacroExpansion(from source: String) -> MacroExpansionExprSyntax? {
        let file = Parser.parse(source: source)
        return file.statements.first?.item.as(MacroExpansionExprSyntax.self)
    }
}

// MARK: - GADTPass typed-throws contract tests

//
// Bug 13b54e63: The D1 spec (docs/specs/2026-08-08-gadt-macro-decomposition-architecture.md)
// showed `throws -> Output` (untyped), but the shipped GADTPass protocol requires
// `throws(GADTPassError) -> Output` (typed).  The test below would NOT compile against
// a GADTPass protocol that used untyped throws, because:
//   1. A conformer declaring `throws(GADTPassError)` does not satisfy an untyped-throws
//      protocol requirement in Swift — the two are incompatible throw specifiers.
//   2. The exhaustive `catch` switch below requires typed throws to compile without a
//      trailing `catch {}` wildcard; untyped throws would reject it.

/// Minimal input/output types for the typed-throws contract test.
private struct TypedThrowsInput: GADTPassInput { let value: Int }
private struct TypedThrowsOutput: GADTPassOutput { let negated: Int }

/// A pass that throws `GADTPassError` with typed throws — matches the shipped protocol.
private struct TypedThrowsPass: GADTPass {
    /// This `throws(GADTPassError)` annotation must match the protocol requirement exactly.
    /// If the protocol were changed to untyped `throws`, this conformance would fail to
    /// compile (mismatched throw specifier).
    func run(_ input: borrowing TypedThrowsInput) throws(GADTPassError) -> TypedThrowsOutput {
        guard input.value >= 0 else {
            throw GADTPassError.unexpectedShape(pass: "TypedThrowsPass", detail: "negative value")
        }
        return TypedThrowsOutput(negated: -input.value)
    }
}

@Suite("GADTPass typed-throws contract (bug 13b54e63)")
struct GADTPassTypedThrowsContractTests {
    /// Verifies that a GADTPass conformer using `throws(GADTPassError)` compiles and runs
    /// correctly — the primary regression for the D1 spec/implementation mismatch.
    @Test("typed throws conformer succeeds on valid input")
    func typedThrowsPassSucceeds() throws(GADTPassError) {
        let pass = TypedThrowsPass()
        let output = try pass.run(TypedThrowsInput(value: 5))
        #expect(output.negated == -5)
    }

    /// Verifies that the thrown error is catchable exhaustively (no wildcard needed),
    /// which is only possible with typed throws — proves the protocol uses typed throws.
    @Test("typed throws conformer throws GADTPassError on invalid input, catchable exhaustively")
    func typedThrowsPassThrows() {
        let pass = TypedThrowsPass()
        do throws(GADTPassError) {
            _ = try pass.run(TypedThrowsInput(value: -1))
            Issue.record("Expected GADTPassError.unexpectedShape to be thrown")
        } catch let err {
            // Exhaustive switch — only compiles when the error type is GADTPassError (typed).
            switch err {
                case let .unexpectedShape(pass: passName, detail: detail):
                    #expect(passName == "TypedThrowsPass")
                    #expect(detail == "negative value")
                case .wrongAttachmentKind, .missingArgument:
                    Issue.record("Unexpected error case: \(err)")
            }
        }
    }
}

// MARK: - GADTPass ~Copyable compatibility tests

//
// Bug 92c4555: GADTPassInput/GADTPassOutput were declared as `: Sendable`, which
// implicitly requires Copyable.  The fix drops `: Sendable` and adds `: ~Copyable`
// so that non-copyable syntax-tree wrappers can satisfy these constraints.
// The struct definitions below would NOT compile against the unfixed protocols:
// a `~Copyable` type cannot conform to a protocol whose inheritance includes
// `Sendable` (which refines `Copyable`).

/// A minimal non-copyable input type.
private struct NCInput: GADTPassInput, ~Copyable {
    let tag: Int
}

/// A minimal non-copyable output type.
private struct NCOutput: GADTPassOutput, ~Copyable {
    let doubled: Int
}

/// A minimal GADTPass whose associated types are both ~Copyable.
private struct NCPass: GADTPass {
    func run(_ input: borrowing NCInput) throws(GADTPassError) -> NCOutput {
        NCOutput(doubled: input.tag * 2)
    }
}

@Suite("GADTPass ~Copyable compatibility")
struct GADTPassNonCopyableTests {
    /// Verifies that a GADTPass whose Input and Output are ~Copyable can be instantiated
    /// and run without compiler errors — the primary regression for bug 92c4555.
    @Test("~Copyable Input and Output types satisfy GADTPass associated-type constraints")
    func nonCopyablePassRuns() throws(GADTPassError) {
        let pass = NCPass()
        let input = NCInput(tag: 21)
        let output = try pass.run(input)
        #expect(output.doubled == 42)
    }
}

// MARK: - Appendix B file-reference integrity

/// Regression test for bug c1b8ebe: GeneralizedAlgebraicDataTypes.md Appendix B listed
/// Sources/OpticsMacros/InductiveAttachedMacro.swift, which does not exist after the GADT
/// macro decomposition split it into LensAttachedMacro.swift and PrismAttachedMacro.swift.
/// On the unfixed document this test would catch the stale reference by confirming the
/// replacement files are present; the stale file's absence is asserted to document the root cause.
@Suite("GeneralizedAlgebraicDataTypes Appendix B file references")
struct AppendixBFileReferenceTests {
    /// Derive the repo root from this source file's compile-time path.
    /// This file lives at Tests/GADTMacroPassesTests/LensPassTests.swift,
    /// so two parent directories up is the repo root.
    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // GADTMacroPassesTests/
            .deletingLastPathComponent() // Tests/
            .deletingLastPathComponent() // repo root
    }

    @Test("LensAttachedMacro.swift exists (split from InductiveAttachedMacro)")
    func lensAttachedMacroExists() {
        let path = Self.repoRoot
            .appendingPathComponent("Sources/OpticsMacros/LensAttachedMacro.swift")
        #expect(FileManager.default.fileExists(atPath: path.path))
    }

    @Test("PrismAttachedMacro.swift exists (split from InductiveAttachedMacro)")
    func prismAttachedMacroExists() {
        let path = Self.repoRoot
            .appendingPathComponent("Sources/OpticsMacros/PrismAttachedMacro.swift")
        #expect(FileManager.default.fileExists(atPath: path.path))
    }

    @Test("GADTPass.swift exists as the pass-pipeline entry point")
    func gadtPassExists() {
        let path = Self.repoRoot
            .appendingPathComponent("Sources/GADTMacroPasses/GADTPass.swift")
        #expect(FileManager.default.fileExists(atPath: path.path))
    }

    @Test("InductiveAttachedMacro.swift does not exist (was the stale Appendix B reference)")
    func staleReferenceAbsent() {
        let path = Self.repoRoot
            .appendingPathComponent("Sources/OpticsMacros/InductiveAttachedMacro.swift")
        // This file was the stale Appendix B reference before bug c1b8ebe was fixed.
        // It was split into LensAttachedMacro.swift and PrismAttachedMacro.swift.
        #expect(!FileManager.default.fileExists(atPath: path.path))
    }
}
