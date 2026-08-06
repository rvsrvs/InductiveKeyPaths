// route-verify corpus item-01 oracle — minimal route contract
//
// PURPOSE: Verify that a well-formed route definition satisfies the route-verify contract.
// The encode/decode round-trip law must hold: decode(encode(route)) == route.
//
// EXPECTED RESULT: route-verify passes; all assertions hold.

import Testing

/// Minimal route types for the oracle (route-verify supplies the real framework types).
struct GetUserRoute: Equatable {
    let id: Int
}

struct RouteComponents {
    let path: String
    let method: String
}

/// Minimal encoder/decoder stubs representing what route-verify would exercise.
func encodeRoute(_ route: GetUserRoute) -> RouteComponents {
    RouteComponents(path: "/users/\(route.id)", method: "GET")
}

func decodeRoute(_ components: RouteComponents) -> GetUserRoute? {
    guard components.method == "GET",
          components.path.hasPrefix("/users/"),
          let idStr = components.path.split(separator: "/").last,
          let id = Int(idStr) else { return nil }
    return GetUserRoute(id: id)
}

@Suite("route-verify: item-01 — GetUserRoute contract")
struct Item01RouteContract {
    @Test("encode/decode round-trip law")
    func roundTrip() {
        let route = GetUserRoute(id: 42)
        let encoded = encodeRoute(route)
        let decoded = decodeRoute(encoded)
        #expect(decoded == route)
    }

    @Test("path template format")
    func pathTemplate() {
        let route = GetUserRoute(id: 7)
        let encoded = encodeRoute(route)
        #expect(encoded.path == "/users/7")
        #expect(encoded.method == "GET")
    }
}
