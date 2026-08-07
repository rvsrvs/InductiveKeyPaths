import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - Generated type hierarchy

//
// @Lens(keyPath:) synthesises a DependentTypes conformance where `value`
// is an InductiveKeyPath GADT encoding all intermediate types structurally.
// No nested struct hierarchy is generated.
//
// Value-level algebra operators (>=~, <=~, >~, <~, ~=) act on GADT values directly.
// Use `.keyPath` on any GADT value to obtain the plain Swift KeyPath.
//
// Phase 3: hop token enums are generated PER @Lens annotated struct (in its DependentTypes
// extension). Two @Lens structs over the same path have DISTINCT hop enum types and are
// therefore NOT extensionally equal. Extensional equality holds when comparing two
// InductiveKeyPath values built from the SAME hop enum source.
//
// Two equivalent syntactic forms are accepted:
//
//   Rooted form  — root type written inline in the key path literal:
//       @Lens(keyPath: \Company.division.region.hub.department)
//
//   Generic form — root type as a type argument, relative key path:
//       @Lens<Company>(keyPath: \.division.region.hub.department)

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

private func runKeyPathAlgebraExamples_hierarchy() {
    let div = InductiveKeyPath.Leaf(
        step: \Company.division, hopID: PathHopID(CompanyToDept.DivisionHop.self)
    )
    let reg = InductiveKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(CompanyToDept.DivisionHop.self),
        tail: InductiveKeyPath.Leaf(
            step: \.region, hopID: PathHopID(CompanyToDept.RegionHop.self)
        )
    )
    let hub = InductiveKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(CompanyToDept.DivisionHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.region, hopID: PathHopID(CompanyToDept.RegionHop.self),
            tail: InductiveKeyPath.Leaf(step: \.hub, hopID: PathHopID(CompanyToDept.HubHop.self))
        )
    )
    let dept = CompanyToDept.value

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
    let div = InductiveKeyPath.Leaf(
        step: \Company.division, hopID: PathHopID(CompanyToDept.DivisionHop.self)
    )
    let full = CompanyToDept.value
    let orgReg = OrgToRegion.value
    let orgRegAlso = OrgToRegion.value
    print("OrgToRegion same-instance check (orgReg ~= orgRegAlso):")
    print("  orgReg ~= orgRegAlso: \(orgReg ~= orgRegAlso)")
    print()

    let ikpDiv = InductiveKeyPath.Leaf(
        step: \Company.division, hopID: PathHopID(CompanyToDept.DivisionHop.self)
    )
    let ikpDept = CompanyToDept.value
    print("Cross-value algebra (IKP values from same lens family):")
    print("  ikpDiv >=~ dept  (1-hop is ancestor of 4-hop): \(ikpDiv >=~ full)")
    print("  ikpDiv ~= div    (same 1-hop, same hop tokens): \(ikpDiv ~= div)")
    print("  ikpDept <=~ div  (4-hop is descendant of 1-hop): \(ikpDept <=~ div)")
    print()
    _ = orgReg
    _ = orgRegAlso
    _ = ikpDept
}

public func runKeyPathAlgebraExamples() {
    print("=== @Lens(keyPath:) Algebraic Operator Examples ===")
    print()
    runKeyPathAlgebraExamples_hierarchy()
    runKeyPathAlgebraExamples_crossValue()
}
