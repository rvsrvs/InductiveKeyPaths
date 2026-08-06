// law-verify corpus item-02 oracle — MUTATION ORACLE (broken optic; tests MUST FAIL)
//
// PURPOSE: Verify that law-verify correctly detects a broken InductiveCasePath.
// The BrokenCirclePath below has an embed implementation that always embeds radius=0
// regardless of the input, violating the extract-after-embed law:
//   extract(embed(value)) == .some(value)
//
// EXPECTED RESULT: law-verify reports failures; score.sh records this oracle as failing.
// A candidate whose emitted code causes this oracle to PASS is rejected.
//
// MUTATION-ORACLE CONTRACT: This file is intentionally broken. Do not fix it.

import InductiveKeyPath
import Testing

enum Shape {
    case circle(radius: Double)
    case rectangle(width: Double, height: Double)
}

/// Broken case path: embed ignores the supplied radius and always emits 0.
/// This violates extract(embed(value)) == .some(value).
struct BrokenCirclePath: InductiveCasePathProtocol {
    typealias Root = Shape
    typealias Value = Double

    func extract(_ root: Shape) -> Double? {
        guard case let .circle(r) = root else { return nil }
        return r
    }

    func embed(_: Double) -> Shape {
        // BUG: always emits radius 0, ignoring value — law violation
        .circle(radius: 0)
    }
}

@Suite("law-verify: item-02 — mutation oracle (must fail)")
struct Item02MutationOracle {
    let brokenPath = BrokenCirclePath()

    @Test("extract-after-embed law — MUST FAIL for broken path")
    func extractAfterEmbed() {
        let embedded = brokenPath.embed(5.0)
        // This will equal .some(0.0), not .some(5.0) — assertion must fail
        #expect(brokenPath.extract(embedded) == .some(5.0))
    }

    @Test("embed-extract law — MUST FAIL for broken path")
    func embedExtract() throws {
        let root = Shape.circle(radius: 3.14)
        let extracted = try #require(brokenPath.extract(root))
        let reembedded = brokenPath.embed(extracted)
        // reembedded will be .circle(radius: 0), not .circle(radius: 3.14)
        guard case let .circle(r) = reembedded else {
            Issue.record("embed did not produce .circle")
            return
        }
        #expect(r == 3.14)
    }
}
