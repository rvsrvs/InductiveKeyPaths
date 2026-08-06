// route-verify corpus item-02 oracle — MUTATION ORACLE (broken encoder; tests MUST FAIL)
//
// PURPOSE: Verify that route-verify correctly detects a broken route encoder.
// The BrokenDeleteItemEncoder below emits "POST" instead of "DELETE", violating
// the method-contract law: encode(route).method == contractMethod.
//
// EXPECTED RESULT: route-verify reports failures; score.sh records this oracle as failing.
// A candidate whose emitted code causes this oracle to PASS is rejected.
//
// MUTATION-ORACLE CONTRACT: This file is intentionally broken. Do not fix it.

import Testing

struct DeleteItemRoute: Equatable {
    let id: String
}

struct RouteComponents: Equatable {
    let path: String
    let method: String
}

/// Broken encoder: emits "POST" instead of "DELETE" — method-contract violation.
func brokenEncodeDeleteRoute(_ route: DeleteItemRoute) -> RouteComponents {
    // BUG: method should be "DELETE" but is "POST" — law violation
    RouteComponents(path: "/items/\(route.id)", method: "POST")
}

func decodeDeleteRoute(_ components: RouteComponents) -> DeleteItemRoute? {
    guard components.method == "DELETE",
          components.path.hasPrefix("/items/"),
          let idStr = components.path.split(separator: "/").last else { return nil }
    return DeleteItemRoute(id: String(idStr))
}

@Suite("route-verify: item-02 — mutation oracle (must fail)")
struct Item02MutationOracle {
    @Test("method-contract law — MUST FAIL for broken encoder")
    func methodContract() {
        let route = DeleteItemRoute(id: "abc-123")
        let encoded = brokenEncodeDeleteRoute(route)
        // encoded.method == "POST", not "DELETE" — assertion must fail
        #expect(encoded.method == "DELETE")
    }

    @Test("round-trip through broken encoder — MUST FAIL")
    func roundTripBroken() {
        let route = DeleteItemRoute(id: "xyz-456")
        let encoded = brokenEncodeDeleteRoute(route)
        // decode expects method=="DELETE"; brokenEncoder emits "POST" → decode returns nil
        let decoded = decodeDeleteRoute(encoded)
        #expect(decoded == route)
    }
}
