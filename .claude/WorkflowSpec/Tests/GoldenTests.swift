import Foundation
import Testing
@testable import WorkflowSpec

/// Layer 1 of Rec J's test plan: emit and diff. It catches every accidental change to either
/// printer and makes an emitter diff reviewable — the generated files are in the review, not just
/// the Swift that produced them.
struct GoldenTests {
    @Test(arguments: WorkflowHost.allCases)
    func pilotMatchesItsGolden(host: WorkflowHost) throws {
        let name = "issue-compliance-check"
        let spec = Fixtures.workflows.appendingPathComponent("\(name).workflow.yaml")
        let golden = Fixtures.goldenDirectory.appendingPathComponent("\(name).\(host.fileExtension)")
        let emitted = try Emitter.emit(contentsOf: spec, host: host, schema: Fixtures.schema)
        let expected = try String(contentsOf: golden, encoding: .utf8)
        #expect(
            emitted == expected,
            "\(golden.lastPathComponent) is stale — regenerate it with emitters/\(host.wrapperName)"
        )
    }

    /// The header is the contract `harness doctor --sync-drift` reads, so it is asserted by shape
    /// rather than only by the golden diff.
    @Test(arguments: WorkflowHost.allCases)
    func provenanceHeaderNamesTheSourceAndTheEmitter(host: WorkflowHost) throws {
        let spec = Fixtures.workflows.appendingPathComponent("issue-compliance-check.workflow.yaml")
        let lines = try Emitter.emit(contentsOf: spec, host: host, schema: Fixtures.schema)
            .components(separatedBy: "\n")
        #expect(lines.first == "// GENERATED FROM issue-compliance-check.workflow.yaml — DO NOT EDIT")
        #expect(lines[1].contains("emitter: \(host.wrapperName) \(EmitOptions.version)"))
        #expect(lines[1].contains("pack: plan-lifecycle"))
        #expect(lines[1].contains("spec sha: "))
    }

    /// The pilot has no `parallel` or `pipeline`, so neither dialect may claim a degradation.
    @Test(arguments: WorkflowHost.allCases)
    func pilotDeclaresNoDegradation(host: WorkflowHost) throws {
        let spec = Fixtures.workflows.appendingPathComponent("issue-compliance-check.workflow.yaml")
        let emitted = try Emitter.emit(contentsOf: spec, host: host, schema: Fixtures.schema)
        #expect(!emitted.contains("// degraded:"))
    }

    /// Emission is a pure function of the spec: two runs must agree, or a golden file is a
    /// coin toss and the whole regenerate-and-diff gate (A4) is worthless.
    @Test
    func emissionIsDeterministic() throws {
        let spec = Fixtures.workflows.appendingPathComponent("issue-compliance-check.workflow.yaml")
        for host in WorkflowHost.allCases {
            let first = try Emitter.emit(contentsOf: spec, host: host, schema: Fixtures.schema)
            let second = try Emitter.emit(contentsOf: spec, host: host, schema: Fixtures.schema)
            #expect(first == second)
        }
    }
}
