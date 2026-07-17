import ExampleModels
import KeyPathAlgebra

// MARK: - Optic Algebra Examples

//
// All operators below use the macro-generated CompanyDivisionRegionHub hierarchy.
// CompanyDivisionRegionHub is produced by @Lens(keyPath: \Company.division.region.hub).

public func runOpticsAlgebraExamples() {
    print("=== OpticTypes Path Algebra Examples (macro-generated CompanyDivisionRegionHub) ===")
    print()

    // Superpath (>=~): L's components are a prefix of R's — L is an ancestor of R.
    print("Superpath (>=~): L is an ancestor of R")
    print("  root >=~ Division : \(CompanyDivisionRegionHub.self >=~ CompanyDivisionRegionHub.Division.self)")
    print("  root >=~ Hub      : \(CompanyDivisionRegionHub.self >=~ CompanyDivisionRegionHub.Division.Region.Hub.self)")
    print("  Division >=~ root : \(CompanyDivisionRegionHub.Division.self >=~ CompanyDivisionRegionHub.self)")
    print(
        "  Division >=~ Hub  : \(CompanyDivisionRegionHub.Division.self >=~ CompanyDivisionRegionHub.Division.Region.Hub.self)"
    )
    print(
        "  Division >=~ Division : \(CompanyDivisionRegionHub.Division.self >=~ CompanyDivisionRegionHub.Division.self)"
    )
    print()

    // Subpath (<=~): L's components extend R's — L is a descendant of R.
    print("Subpath (<=~): L is a descendant of R")
    print(
        "  Region <=~ Division : \(CompanyDivisionRegionHub.Division.Region.self <=~ CompanyDivisionRegionHub.Division.self)"
    )
    print(
        "  Hub    <=~ root     : \(CompanyDivisionRegionHub.Division.Region.Hub.self <=~ CompanyDivisionRegionHub.self)"
    )
    print(
        "  Division <=~ Hub    : \(CompanyDivisionRegionHub.Division.self <=~ CompanyDivisionRegionHub.Division.Region.Hub.self)"
    )
    print()

    // Strict ordering (>~, <~): exclude the reflexive case.
    print("Strict ordering (>~, <~)")
    print(
        "  Division >~ Region   : \(CompanyDivisionRegionHub.Division.self >~ CompanyDivisionRegionHub.Division.Region.self)"
    )
    print("  Division >~ Division : \(CompanyDivisionRegionHub.Division.self >~ CompanyDivisionRegionHub.Division.self)")
    print(
        "  Hub <~ Division      : \(CompanyDivisionRegionHub.Division.Region.Hub.self <~ CompanyDivisionRegionHub.Division.self)"
    )
    print(
        "  Hub <~ Hub           : \(CompanyDivisionRegionHub.Division.Region.Hub.self <~ CompanyDivisionRegionHub.Division.Region.Hub.self)"
    )
    print()

    // classify: returns the KeyPathRelationship between two paths.
    print("classify: returns KeyPathRelationship")
    let rootVsDiv = classify(CompanyDivisionRegionHub.self, CompanyDivisionRegionHub.Division.self)
    let divVsHub = classify(CompanyDivisionRegionHub.Division.self, CompanyDivisionRegionHub.Division.Region.Hub.self)
    let hubVsDiv = classify(CompanyDivisionRegionHub.Division.Region.Hub.self, CompanyDivisionRegionHub.Division.self)
    let divVsDiv = classify(CompanyDivisionRegionHub.Division.self, CompanyDivisionRegionHub.Division.self)
    print("  classify(root, Division) = \(rootVsDiv)")
    print("  classify(Division, Hub)  = \(divVsHub)")
    print("  classify(Hub, Division)  = \(hubVsDiv)")
    print("  classify(Division, Division) = \(divVsDiv)")
    print()
    print("  Note: .unrelated applies to sibling paths sharing a Root but diverging at some hop.")
    print()

    // isImmediateParent: compile-time proof of adjacency (no type erasure).
    print("isImmediateParent: compile-time proof of immediate parent-child relationship")
    let rootIsParentOfDiv = CompanyDivisionRegionHub.isImmediateParent(of: CompanyDivisionRegionHub.Division.self)
    let divIsParentOfRegion = CompanyDivisionRegionHub.Division.isImmediateParent(
        of: CompanyDivisionRegionHub.Division.Region.self
    )
    let regionIsParentOfHub = CompanyDivisionRegionHub.Division.Region.isImmediateParent(
        of: CompanyDivisionRegionHub.Division.Region.Hub.self
    )
    print("  root.isImmediateParent(of: Division) = \(rootIsParentOfDiv)")
    print("  Division.isImmediateParent(of: Region) = \(divIsParentOfRegion)")
    print("  Region.isImmediateParent(of: Hub) = \(regionIsParentOfHub)")
    print()
    print("  Note: root.isImmediateParent(of: Region.self) is a compile error —")
    print("        Region.Predecessor == Division (model), not Company.")
    print()
}
