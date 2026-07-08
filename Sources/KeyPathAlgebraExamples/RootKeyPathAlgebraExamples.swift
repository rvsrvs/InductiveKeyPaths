import ExampleModels
import KeyPathAlgebra

// MARK: - Generated type hierarchy
//
// @Inductive(rootKeyPath:) synthesises one named nested struct per key path
// hop.  Each struct gets a static `value` property — a plain KeyPath encoding
// the prefix up to that hop — so the entire struct hierarchy doubles as a
// lattice of typed prefix paths:
//
//   CompanyToDept.Division                            value: Company → Division  (1 hop)
//   CompanyToDept.Division.Region                     value: Company → Region    (2 hops)
//   CompanyToDept.Division.Region.Hub                 value: Company → Hub       (3 hops)
//   CompanyToDept.Division.Region.Hub.Department      value: Company → Department(4 hops)
//   CompanyToDept                                     value: Company → Company   (identity, root node)
//
// Algebra operators act on LensTypes METATYPES (e.g. CompanyToDept.Division.self),
// not on .value properties (which are now plain KeyPath values after Phase 4).
//
// Under the prefix (superpath) partial order:
//
//   CompanyToDept ≥ Division ≥ Region ≥ Hub ≥ Department
//
// Two equivalent syntactic forms are accepted:
//
//   Rooted form  — root type written inline in the key path literal:
//       @Inductive(rootKeyPath: \Company.division.region.hub.department)
//
//   Generic form — root type as a type argument, relative key path:
//       @Inductive<Company>(rootKeyPath: \.division.region.hub.department)

// Rooted form: root type is explicit in the key path literal.
@Inductive(rootKeyPath: \Company.division.region.hub.department)
public struct CompanyToDept {}

// Generic form: root type supplied as a type argument; relative key path used.
// The names: overload is supported in both forms — one name per hop, leaf last.
@Inductive<Company>(rootKeyPath: \.division.region, names: ["Div", "Reg"])
public struct OrgToRegion {}

// MARK: - Examples

public func runRootKeyPathAlgebraExamples() {
    print("=== @Inductive(rootKeyPath:) Algebraic Operator Examples ===")
    print()

    // Metatype aliases — algebra acts on types, not keypath values.
    let full = CompanyToDept.self
    let div  = CompanyToDept.Division.self
    let reg  = CompanyToDept.Division.Region.self
    let hub  = CompanyToDept.Division.Region.Hub.self
    let dept = CompanyToDept.Division.Region.Hub.Department.self

    print("Hierarchy: CompanyToDept ≥ Division ≥ Region ≥ Hub ≥ Department")
    print()

    print("Superpath (>=~): L's components are a prefix of R's")
    print("  full >=~ div  : \(full >=~ div)")    // true
    print("  full >=~ dept : \(full >=~ dept)")   // true (transitive)
    print("  div  >=~ dept : \(div  >=~ dept)")   // true (transitive)
    print("  dept >=~ div  : \(dept >=~ div)")    // false
    print("  div  >=~ div  : \(div  >=~ div)")    // true (reflexive)
    print()

    print("Subpath (<=~): L's components extend R's")
    print("  dept <=~ full : \(dept <=~ full)")   // true
    print("  reg  <=~ div  : \(reg  <=~ div)")    // true
    print("  div  <=~ dept : \(div  <=~ dept)")   // false
    print()

    print("Strict ordering (>~, <~): excludes reflexive case")
    print("  div >~ reg  : \(div >~ reg)")        // true
    print("  div >~ div  : \(div >~ div)")        // false
    print("  hub <~ div  : \(hub <~ div)")        // true
    print("  hub <~ hub  : \(hub <~ hub)")        // false
    print()

    print("classify: returns KeyPathRelationship")
    print("  classify(full, dept) = \(classify(full, dept))")   // superpath
    print("  classify(dept, full) = \(classify(dept, full))")   // subpath
    print("  classify(div,  div)  = \(classify(div,  div))")    // equal
    print()

    print("Custom names (OrgToRegion.Div ≥ OrgToRegion.Div.Reg):")
    let divNamed = OrgToRegion.Div.self
    let regNamed = OrgToRegion.Div.Reg.self
    print("  Div >=~ Reg : \(divNamed >=~ regNamed)")   // true
    print("  Reg <=~ Div : \(regNamed <=~ divNamed)")   // true
    print("  classify(Div, Reg) = \(classify(divNamed, regNamed))")  // superpath
    print()

    // Cross-type algebra — InductiveKeyPath values compare directly with LensTypes metatypes.
    // Both sides reduce to [AnyKeyPath] component sequences; Root must match.
    // Next must be annotated explicitly for #inductive; Root and Value are inferred via _.
    print("Cross-type algebra (InductiveKeyPath ↔ LensTypes):")
    let ikpDiv: InductiveKeyPath<_, Never, _>    = #inductive(\Company.division)
    let ikpDept: InductiveKeyPath<_, Division, _> = #inductive(\Company.division.region.hub.department)
    print("  ikpDiv >=~ dept (IKP is ancestor of LensType) : \(ikpDiv >=~ dept)")    // true
    print("  ikpDiv ~= div   (same 1-hop path)             : \(ikpDiv ~= div)")      // true
    print("  ikpDept <=~ div (IKP is descendant of LensType): \(ikpDept <=~ div)")   // true
    print("  div >=~ ikpDept (LensType is ancestor of IKP)  : \(div >=~ ikpDept)")   // true
    print("  classify(ikpDiv, dept) = \(classify(ikpDiv, dept))")   // superpath
    print("  classify(dept, ikpDiv) = \(classify(dept, ikpDiv))")   // subpath
    print()
}
