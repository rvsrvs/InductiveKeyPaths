import ExampleModels
import KeyPathAlgebra

// MARK: - Generated type hierarchy

//
// @Lens(keyPath:) synthesises a DependentTypes conformance where `value`
// is an InductiveKeyPath GADT encoding all intermediate types structurally.
// No nested struct hierarchy is generated.
//
// Value-level algebra operators (>=~, <=~, >~, <~, ~=) act on GADT values directly.
// Use `.keyPath` on any GADT value to obtain the plain Swift KeyPath.
//
// #inductive returns a concrete InductiveKeyPathElement (Leaf or Branch); use the
// extensional free-function operators (>=~, <=~, >~, <~) when the lhs is
// an #inductive result. For ~= with an #inductive rhs, compare componentKeyPaths.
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

public func runKeyPathAlgebraExamples() {
    print("=== @Lens(keyPath:) Algebraic Operator Examples ===")
    print()

    // GADT values — algebra acts on values, not metatypes.
    let full = CompanyToDept.value // \Company.division.region.hub.department (4 hops)
    let div = #inductive(\Company.division) // 1 hop
    let reg = #inductive(\Company.division.region) // 2 hops
    let hub = #inductive(\Company.division.region.hub) // 3 hops
    let dept = CompanyToDept.value // 4 hops

    print("Hierarchy components:")
    print("  div  = \(div.componentKeyPaths)")
    print("  reg  = \(reg.componentKeyPaths)")
    print("  hub  = \(hub.componentKeyPaths)")
    print("  dept = \(dept.componentKeyPaths)")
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

    // OrgToRegion uses 2-hop path \Company.division.region.
    let orgReg = OrgToRegion.value
    let orgRegComponents = orgReg.componentKeyPaths
    let regComponents = reg.componentKeyPaths
    print("OrgToRegion components: \(orgRegComponents)")
    print("  orgReg ~= reg (same 2-hop path): \(orgRegComponents == regComponents)")
    print()

    // Cross-type comparison — InductiveKeyPath values compare via componentKeyPaths.
    let ikpDiv = #inductive(\Company.division)
    let ikpDept = #inductive(\Company.division.region.hub.department)
    print("Cross-value algebra (IKP values):")
    print("  ikpDiv >=~ dept  (1-hop is ancestor of 4-hop): \(ikpDiv >=~ full)")
    print("  ikpDiv ~= div    (same 1-hop path)           : \(ikpDiv.componentKeyPaths == div.componentKeyPaths)")
    print("  ikpDept <=~ div  (4-hop is descendant of 1-hop): \(ikpDept <=~ div)")
    print()

    _ = full
    _ = reg
    _ = hub
    _ = div
    _ = dept
    _ = orgReg
    _ = ikpDiv
    _ = ikpDept
}
