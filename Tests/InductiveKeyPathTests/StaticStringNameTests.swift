import Testing
import TypeFamilies

// MARK: - StaticString component-name compare-helper tests

//
// Phase 4 (Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3) stores
// component names as `StaticString` for a zero-heap path. `StaticString` has no stdlib content
// `Equatable`/`Hashable`; `TypeFamilies` supplies both over a UTF8-buffer compare (`StaticStringName`).
// These tests pin that content comparison — equal names compare equal, different names do not, the
// `"self"` identity marker matches itself, and the hash is consistent with `==` — so the whole peel
// algebra and the value-semantics conformances that route through it stay correct.

@Suite("StaticString component-name comparison")
struct StaticStringNameTests {
    @Test("Equal literals compare equal")
    func equalLiteralsAreEqual() {
        let a: StaticString = "division"
        let b: StaticString = "division"
        #expect(a == b)
        #expect(!(a != b))
    }

    @Test("Different literals compare unequal")
    func differentLiteralsAreUnequal() {
        let a: StaticString = "division"
        let b: StaticString = "region"
        #expect(a != b)
        #expect(!(a == b))
    }

    @Test("A prefix name does not equal the longer name it prefixes")
    func prefixIsNotEqual() {
        let short: StaticString = "div"
        let long: StaticString = "division"
        #expect(short != long)
    }

    @Test("The identity marker matches itself")
    func identityMarkerMatches() {
        let selfMarker: StaticString = "self"
        #expect(selfMarker == "self")
    }

    @Test("Empty names compare equal")
    func emptyNamesAreEqual() {
        let a: StaticString = ""
        let b: StaticString = ""
        #expect(a == b)
    }

    @Test("A single-scalar name compares by content")
    func singleScalarComparesByContent() {
        let a: StaticString = "x"
        let b: StaticString = "x"
        let c: StaticString = "y"
        #expect(a == b)
        #expect(a != c)
    }

    @Test("Hashing is consistent with content equality")
    func hashConsistentWithEquality() {
        let a: StaticString = "region"
        let b: StaticString = "region"
        var ha = Hasher()
        var hb = Hasher()
        a.hashName(into: &ha)
        b.hashName(into: &hb)
        #expect(ha.finalize() == hb.finalize())
    }
}
