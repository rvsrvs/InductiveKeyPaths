// law-verify corpus item-01 oracle — minimal struct key paths
//
// PURPOSE: Verify that the #inductive macro emits correct InductiveKeyPath values for
// a minimal struct. Both key paths must satisfy the get/set round-trip law:
//   set(root, get(root)) == root
//   get(set(root, value)) == value
//
// EXPECTED RESULT: law-verify passes; all assertions hold.

import InductiveKeyPath
import Testing

struct Point {
    var x: Double
    var y: Double
}

@Suite("law-verify: item-01 — Point key paths")
struct Item01Laws {
    let xPath = #inductive(\Point.x)
    let yPath = #inductive(\Point.y)
    let root = Point(x: 1.0, y: 2.0)

    @Test("get/set round-trip — x")
    func xRoundTrip() {
        #expect(xPath.set(root, xPath.get(root)) == root)
        #expect(xPath.get(xPath.set(root, 99.0)) == 99.0)
    }

    @Test("get/set round-trip — y")
    func yRoundTrip() {
        #expect(yPath.set(root, yPath.get(root)) == root)
        #expect(yPath.get(yPath.set(root, 42.0)) == 42.0)
    }
}
