import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - Optic Algebra Examples

//
// Prefix and full paths use `leaf(_:)`/`branch(_:tail:)` so hop IDs come from
// key-path interning and algebra operators see concrete Leaf/Branch types.

public func runOpticsAlgebraExamples() {
    print("=== InductiveKeyPath Value-Level Algebra Examples ===")
    print()

    let full = InductiveKeyPath.branch(
        CompanyHops.DivisionHop.self,
        tail: InductiveKeyPath.branch(
            CompanyHops.RegionHop.self,
            tail: InductiveKeyPath.leaf(CompanyHops.HubHop.self)
        )
    )
    let div = InductiveKeyPath.leaf(CompanyHops.DivisionHop.self)
    let reg = InductiveKeyPath.branch(
        CompanyHops.DivisionHop.self,
        tail: InductiveKeyPath.leaf(CompanyHops.RegionHop.self)
    )

    printOpticsOrder(div: div, reg: reg, full: full)
    let full2 = InductiveKeyPath.branch(
        CompanyHops.DivisionHop.self,
        tail: InductiveKeyPath.branch(
            CompanyHops.RegionHop.self,
            tail: InductiveKeyPath.leaf(CompanyHops.HubHop.self)
        )
    )
    print("Extensional equality (~=): same Root+Value required")
    print("  full ~= full2 : \(full ~= full2)")
    print()
    _ = CompanyDivisionRegionHub.value
}

private typealias CompanyHubPath = InductiveKeyPath.Branch<
    Company, Division, InductiveKeyPath.Branch<Division, Region, InductiveKeyPath.Leaf<Region, Hub>>
>

private func printOpticsOrder(
    div: InductiveKeyPath.Leaf<Company, Division>,
    reg: InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Leaf<Division, Region>>,
    full: CompanyHubPath
) {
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
}
