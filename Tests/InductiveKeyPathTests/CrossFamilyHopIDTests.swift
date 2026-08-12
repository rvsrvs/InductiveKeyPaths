import Testing
import TypeFamilies

// MARK: - Cross-family PathHopID interning

/// Same stored property accessed as `KeyPath` and `WritableKeyPath` must intern
/// to one `PathHopID` (spec §1). Computed `static var` avoids `nonisolated(unsafe)`.
private struct CrossFamilyHopIDHost {
    var focus: CrossFamilyHopIDFocus
}

private struct CrossFamilyHopIDFocus {}

private struct CrossFamilyReadonlyHop: DependentHop {
    static var value: KeyPath<CrossFamilyHopIDHost, CrossFamilyHopIDFocus> {
        \CrossFamilyHopIDHost.focus
    }
}

private struct CrossFamilyWritableHop: DependentWritableHop {
    static var value: WritableKeyPath<CrossFamilyHopIDHost, CrossFamilyHopIDFocus> {
        \CrossFamilyHopIDHost.focus
    }
}

@Suite("Cross-family PathHopID equality")
struct CrossFamilyHopIDTests {
    @Test
    func crossFamilyHopIDEquality() {
        #expect(CrossFamilyReadonlyHop.hopID == CrossFamilyWritableHop.hopID)
    }
}
