import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - Optic Algebra Examples

//
// All operators below use the macro-generated CompanyDivisionRegionHub GADT value.
// CompanyDivisionRegionHub is produced by @Lens(keyPath: \Company.division.region.hub).
//
// Phase 3: `#inductive` macro generates bare `XxxHop` names not in scope.
// Build shorter prefixes directly using hop tokens from CompanyDivisionRegionHub's extension.
// Hop identity is per-struct in Phase 3: CompanyDivisionRegionHub.DivisionHop etc.

public func runOpticsAlgebraExamples() {
    print("=== InductiveKeyPath Value-Level Algebra Examples ===")
    print()

    // Build comparison values using direct GADT construction with hop tokens from
    // CompanyDivisionRegionHub's @Lens-generated extension.
    let full = CompanyDivisionRegionHub.value // 3-hop (Branch)
    let div = InductiveKeyPath.Leaf(
        step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
    )
    let reg = InductiveKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self),
        tail: InductiveKeyPath.Leaf(
            step: \.region, hopID: PathHopID(CompanyDivisionRegionHub.RegionHop.self)
        )
    )

    print("Superpath (>=~): L's components are a prefix of R's")
    print("  div >=~ reg  : \(div >=~ reg)")
    print("  div >=~ full : \(div >=~ full)")
    print("  full >=~ div : \(full >=~ div)")
    print("  div >=~ div  : \(div >=~ div)")
    print()

    print("Subpath (<=~): L's components extend R's")
    print("  reg  <=~ div  : \(reg <=~ div)")
    print("  full <=~ div  : \(full <=~ div)")
    print("  div  <=~ full : \(div <=~ full)")
    print()

    print("Strict ordering (>~, <~): exclude the reflexive case")
    print("  div  >~ reg  : \(div >~ reg)")
    print("  div  >~ div  : \(div >~ div)")
    print("  full <~ div  : \(full <~ div)")
    print("  full <~ full : \(full <~ full)")
    print()

    // Extensional equality (~=) requires same Root and Value type.
    // Two values from the same @Lens struct are guaranteed to match.
    let full2 = CompanyDivisionRegionHub.value
    print("Extensional equality (~=): same Root+Value required")
    print("  full ~= full2 : \(full ~= full2)")
    print()

    _ = full
    _ = div
    _ = reg
    _ = full2
}
