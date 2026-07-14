import ExampleModels
import KeyPathAlgebra

// MARK: - Optic Algebra Examples

//
// All operators below use the macro-generated CompanyToHub hierarchy.
// CompanyToHub is produced by @Inductive(keyPath: \Company.division.region.hub).

public func runOpticAlgebraExamples() {
    print("=== OpticTypes Path Algebra Examples (macro-generated CompanyToHub) ===")
    print()

    // Superpath (>=~): L's components are a prefix of R's — L is an ancestor of R.
    print("Superpath (>=~): L is an ancestor of R")
    print("  root >=~ Division : \(CompanyToHub.self >=~ CompanyToHub.Division.self)")
    print("  root >=~ Hub      : \(CompanyToHub.self >=~ CompanyToHub.Division.Region.Hub.self)")
    print("  Division >=~ root : \(CompanyToHub.Division.self >=~ CompanyToHub.self)")
    print("  Division >=~ Hub  : \(CompanyToHub.Division.self >=~ CompanyToHub.Division.Region.Hub.self)")
    print("  Division >=~ Division : \(CompanyToHub.Division.self >=~ CompanyToHub.Division.self)")
    print()

    // Subpath (<=~): L's components extend R's — L is a descendant of R.
    print("Subpath (<=~): L is a descendant of R")
    print("  Region <=~ Division : \(CompanyToHub.Division.Region.self <=~ CompanyToHub.Division.self)")
    print("  Hub    <=~ root     : \(CompanyToHub.Division.Region.Hub.self <=~ CompanyToHub.self)")
    print("  Division <=~ Hub    : \(CompanyToHub.Division.self <=~ CompanyToHub.Division.Region.Hub.self)")
    print()

    // Strict ordering (>~, <~): exclude the reflexive case.
    print("Strict ordering (>~, <~)")
    print("  Division >~ Region   : \(CompanyToHub.Division.self >~ CompanyToHub.Division.Region.self)")
    print("  Division >~ Division : \(CompanyToHub.Division.self >~ CompanyToHub.Division.self)")
    print("  Hub <~ Division      : \(CompanyToHub.Division.Region.Hub.self <~ CompanyToHub.Division.self)")
    print("  Hub <~ Hub           : \(CompanyToHub.Division.Region.Hub.self <~ CompanyToHub.Division.Region.Hub.self)")
    print()

    // classify: returns the KeyPathRelationship between two paths.
    print("classify: returns KeyPathRelationship")
    let rootVsDiv = classify(CompanyToHub.self, CompanyToHub.Division.self)
    let divVsHub = classify(CompanyToHub.Division.self, CompanyToHub.Division.Region.Hub.self)
    let hubVsDiv = classify(CompanyToHub.Division.Region.Hub.self, CompanyToHub.Division.self)
    let divVsDiv = classify(CompanyToHub.Division.self, CompanyToHub.Division.self)
    print("  classify(root, Division) = \(rootVsDiv)")
    print("  classify(Division, Hub)  = \(divVsHub)")
    print("  classify(Hub, Division)  = \(hubVsDiv)")
    print("  classify(Division, Division) = \(divVsDiv)")
    print()
    print("  Note: .unrelated applies to sibling paths sharing a Root but diverging at some hop.")
    print()

    // isImmediateParent: compile-time proof of adjacency (no type erasure).
    print("isImmediateParent: compile-time proof of immediate parent-child relationship")
    let rootIsParentOfDiv = CompanyToHub.isImmediateParent(of: CompanyToHub.Division.self)
    let divIsParentOfRegion = CompanyToHub.Division.isImmediateParent(of: CompanyToHub.Division.Region.self)
    let regionIsParentOfHub = CompanyToHub.Division.Region.isImmediateParent(of: CompanyToHub.Division.Region.Hub.self)
    print("  root.isImmediateParent(of: Division) = \(rootIsParentOfDiv)")
    print("  Division.isImmediateParent(of: Region) = \(divIsParentOfRegion)")
    print("  Region.isImmediateParent(of: Hub) = \(regionIsParentOfHub)")
    print()
    print("  Note: root.isImmediateParent(of: Region.self) is a compile error —")
    print("        Region.Predecessor == Division (model), not Company.")
    print()
}
