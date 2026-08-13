import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - Generated type hierarchy

//
// @Lens(keyPath:) synthesises a DependentTypes conformance where `value`
// is an InductiveKeyPath GADT encoding all intermediate types structurally.
// Prefix paths used in the algebra demo are built with `leaf(_:)`/`branch(_:tail:)`.

/// Rooted form: root type is explicit in the key path literal.
/// Read-only intent — these fixtures feed the path-algebra operators, so they opt out of the
/// writable default with `readOnly: true`.
@Lens(keyPath: \Company.division.region.hub.department, readOnly: true)
public struct CompanyToDept {}

/// Generic form: root type supplied as a type argument; relative key path used.
@Lens<Company>(keyPath: \.division.region, readOnly: true)
public struct OrgToRegion {}

// MARK: - Examples

// MARK: - KeyPathAlgebraExamples helpers

private func makeDeptPath() -> InductiveKeyPath.Branch<
    Company, Division,
    InductiveKeyPath.Branch<
        Division, Region,
        InductiveKeyPath.Branch<Region, Hub, InductiveKeyPath.Leaf<Hub, Department>>
    >
> {
    InductiveKeyPath.branch(
        CompanyHops.DivisionHop.self,
        tail: InductiveKeyPath.branch(
            CompanyHops.RegionHop.self,
            tail: InductiveKeyPath.branch(
                CompanyHops.HubHop.self,
                tail: InductiveKeyPath.leaf(CompanyHops.DepartmentHop.self)
            )
        )
    )
}

private func runKeyPathAlgebraExamples_hierarchy() {
    let div = InductiveKeyPath.leaf(CompanyHops.DivisionHop.self)
    let reg = InductiveKeyPath.branch(
        CompanyHops.DivisionHop.self,
        tail: InductiveKeyPath.leaf(CompanyHops.RegionHop.self)
    )
    let hub = InductiveKeyPath.branch(
        CompanyHops.DivisionHop.self,
        tail: InductiveKeyPath.branch(
            CompanyHops.RegionHop.self,
            tail: InductiveKeyPath.leaf(CompanyHops.HubHop.self)
        )
    )
    let dept = makeDeptPath()

    print("Hierarchy components (reflexive prefix check):")
    print("  div  components.isPrefixOf(self): \(div.components.isPrefixOf(div.components))")
    print("  reg  components.isPrefixOf(self): \(reg.components.isPrefixOf(reg.components))")
    print("  hub  components.isPrefixOf(self): \(hub.components.isPrefixOf(hub.components))")
    print("  dept components.isPrefixOf(self): \(dept.components.isPrefixOf(dept.components))")
    print()

    print("Superpath (>=~): L's components are a prefix of R's")
    print("  div >=~ reg  : \(div >=~ reg)")
    print("  div >=~ dept : \(div >=~ dept)")
    print("  div >=~ div  : \(div >=~ div)")
    print("  dept >=~ div : \(dept >=~ div)")
    print()

    print("Subpath (<=~): L's components extend R's")
    print("  dept <=~ div : \(dept <=~ div)")
    print("  reg  <=~ div : \(reg <=~ div)")
    print("  div  <=~ dept: \(div <=~ dept)")
    print()

    print("Strict ordering (>~, <~): excludes reflexive case")
    print("  div >~ reg  : \(div >~ reg)")
    print("  div >~ div  : \(div >~ div)")
    print("  hub <~ div  : \(hub <~ div)")
    print("  hub <~ hub  : \(hub <~ hub)")
    print()
}

private func runKeyPathAlgebraExamples_crossValue() {
    let div = InductiveKeyPath.leaf(CompanyHops.DivisionHop.self)
    let full = makeDeptPath()
    let orgReg = OrgToRegion.value
    let orgRegAlso = OrgToRegion.value
    print("OrgToRegion same-instance check (orgReg ~= orgRegAlso):")
    print("  orgReg ~= orgRegAlso: \(orgReg ~= orgRegAlso)")
    print()

    let ikpDiv = InductiveKeyPath.leaf(CompanyHops.DivisionHop.self)
    let ikpDept = makeDeptPath()
    print("Cross-value algebra (IKP values from same factory family):")
    print("  ikpDiv >=~ dept  (1-hop is ancestor of 4-hop): \(ikpDiv >=~ full)")
    print("  ikpDiv ~= div    (same 1-hop, interned hop IDs): \(ikpDiv ~= div)")
    print("  ikpDept <=~ div  (4-hop is descendant of 1-hop): \(ikpDept <=~ div)")
    print()
    _ = orgReg
    _ = orgRegAlso
    _ = ikpDept
    _ = CompanyToDept.value
}

public func runKeyPathAlgebraExamples() {
    print("=== @Lens(keyPath:) Algebraic Operator Examples ===")
    print()
    runKeyPathAlgebraExamples_hierarchy()
    runKeyPathAlgebraExamples_crossValue()
}
