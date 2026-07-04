@_spi(Internals) import InductiveKeyPath

// MARK: - Generated type hierarchy
//
// @Inductive(rootKeyPath:) synthesises one named nested struct per key path
// hop.  Each struct gets a static `value` property — an InductiveKeyPath
// encoding the prefix up to that hop — so the entire struct hierarchy doubles
// as a lattice of typed prefix paths:
//
//   CompanyToDept.Division                            value: Company → Division  (1 hop)
//   CompanyToDept.Division.Region                     value: Company → Region    (2 hops)
//   CompanyToDept.Division.Region.Hub                 value: Company → Hub       (3 hops)
//   CompanyToDept.Division.Region.Hub.Department      value: Company → Department(4 hops)
//   CompanyToDept                                     value: Company → Department(4 hops, = leaf)
//
// Under the prefix (superpath) partial order:
//
//   Division ≥ Region ≥ Hub ≥ Department ≡ CompanyToDept
//
// Every path is reflexively its own superpath and subpath.
// Paths from different branches of the same root (e.g. \Company.name vs
// \Company.division) are unrelated — neither is a prefix of the other.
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

    // Aliases for the five .value paths produced by CompanyToDept.
    // Each has Root = Company; they differ in Next and Value.
    let div  = CompanyToDept.Division.value                         // InductiveKeyPath<Company, Never,    Division>
    let reg  = CompanyToDept.Division.Region.value                  // InductiveKeyPath<Company, Division, Region>
    let hub  = CompanyToDept.Division.Region.Hub.value              // InductiveKeyPath<Company, Division, Hub>
    let dept = CompanyToDept.Division.Region.Hub.Department.value   // InductiveKeyPath<Company, Division, Department>
    let full = CompanyToDept.value                                  // InductiveKeyPath<Company, Division, Department> — same morphism as dept

    // A path to a different first-level property on Company.
    // This path shares Root = Company but its first hop (\Company.name) diverges
    // from the division branch immediately, making it unrelated to all paths above.
    let name: InductiveKeyPath<Company, Never, String> = #inductive(\Company.name)

    // ─────────────────────────────────────────────────────────────────────────
    // 1. classify(_:_:) — determine the relationship between two types
    //
    // The primary entry point.  Pass the static `.value` paths of any two
    // structs in the generated hierarchy (or any two InductiveKeyPaths with
    // a shared Root) to get a clear verdict.
    // ─────────────────────────────────────────────────────────────────────────
    print("1. classify(_:_:) — determine the relationship between two types")
    print()
    print("   classify(div,  reg)  → \(classify(div,  reg))")   // superpath
    print("   classify(div,  dept) → \(classify(div,  dept))")  // superpath
    print("   classify(dept, reg)  → \(classify(dept, reg))")   // subpath
    print("   classify(reg,  hub)  → \(classify(reg,  hub))")   // superpath
    print("   classify(dept, full) → \(classify(dept, full))")  // equal (same morphism)
    print("   classify(div,  name) → \(classify(div,  name))")  // unrelated (different branch)
    print("   classify(reg,  name) → \(classify(reg,  name))")  // unrelated
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 2. Extensional superpath  >=~  (is lhs an ancestor of rhs?)
    //
    // P >=~ Q is true when every component of P's cut-eliminated sequence
    // is an initial prefix of Q's.  Shorter paths (fewer hops) are superpaths
    // of longer paths that extend them.  >=~ accepts different Next and Value
    // types — the only requirement is a shared Root.
    // ─────────────────────────────────────────────────────────────────────────
    print("2. Superpath / ancestor — >=~")
    print()
    print("   div  >=~ reg  : \(div  >=~ reg)")    // true  — div is a 1-hop prefix of reg
    print("   div  >=~ hub  : \(div  >=~ hub)")    // true  — transitive through Region
    print("   div  >=~ dept : \(div  >=~ dept)")   // true  — transitive through Region, Hub
    print("   reg  >=~ hub  : \(reg  >=~ hub)")    // true
    print("   reg  >=~ div  : \(reg  >=~ div)")    // false — reg is NOT a prefix of div
    print("   hub  >=~ dept : \(hub  >=~ dept)")   // true
    print("   div  >=~ div  : \(div  >=~ div)")    // true  — every path is its own superpath
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 3. Extensional subpath  <=~  (is lhs a descendant of rhs?)
    //
    // P <=~ Q is the mirror of >=~: true when Q is a superpath of P.
    // Longer paths (more hops) are subpaths of the shorter prefixes above them.
    // ─────────────────────────────────────────────────────────────────────────
    print("3. Subpath / descendant — <=~")
    print()
    print("   dept <=~ hub  : \(dept <=~ hub)")    // true
    print("   dept <=~ reg  : \(dept <=~ reg)")    // true
    print("   dept <=~ div  : \(dept <=~ div)")    // true
    print("   hub  <=~ reg  : \(hub  <=~ reg)")    // true
    print("   div  <=~ dept : \(div  <=~ dept)")   // false — div is not a descendant of dept
    print("   dept <=~ dept : \(dept <=~ dept)")   // true  — reflexive
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 4. Strict ordering  >~  and  <~  (proper ancestor / proper descendant)
    //
    // Exclude the reflexive case: P >~ Q is true only when P is a superpath
    // of Q AND Q is not a superpath of P (i.e. they are not equal).
    // Use these when "same path" must not count as ancestor or descendant.
    // ─────────────────────────────────────────────────────────────────────────
    print("4. Strict ordering — >~ (proper ancestor) and <~ (proper descendant)")
    print()
    print("   div  >~ dept  : \(div  >~ dept)")   // true  — strictly shorter prefix
    print("   div  >~ div   : \(div  >~ div)")    // false — excluded by strictness
    print("   dept >~ dept  : \(dept >~ dept)")   // false
    print("   dept <~ div   : \(dept <~ div)")    // true  — proper descendant
    print("   dept <~ dept  : \(dept <~ dept)")   // false
    print("   reg  >~ hub   : \(reg  >~ hub)")    // true
    print("   hub  <~ div   : \(hub  <~ div)")    // true
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 5. Unrelated paths — same root, different branch
    //
    // \Company.name and \Company.division share the root but their first hops
    // go to different properties.  All ordering operators return false in both
    // directions, and classify returns .unrelated.
    // ─────────────────────────────────────────────────────────────────────────
    print("5. Unrelated paths — neither ancestor nor descendant")
    print()
    print("   name >=~ div : \(name >=~ div)")    // false
    print("   name <=~ div : \(name <=~ div)")    // false
    print("   div  >=~ name: \(div  >=~ name)")   // false
    print("   div  <=~ name: \(div  <=~ name)")   // false
    print("   classify(div, name) → \(classify(div, name))")
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 6. Intensional equality (==) — same Swift type required
    //
    // dept and full are both InductiveKeyPath<Company, Division, Department>,
    // so == compiles and confirms they encode the same morphism.  Cross-type
    // equality requires ~= (see below).
    // ─────────────────────────────────────────────────────────────────────────
    print("6. Intensional equality (==) — same Swift type required")
    print()
    print("   dept == full : \(dept == full)")    // true — same concrete type, same morphism
    print("   // div == reg would not compile: InductiveKeyPath<…,Never,Division> ≠ <…,Division,Region>")
    print("   // Use ~= or >=~ for cross-type comparisons.")
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 7. Extensional equality (~=) — same morphism, any Next type
    //
    // ~= compares cut-eliminated component sequences, ignoring the Next type
    // parameter.  A hand-built path with the same hops compares as ~= equal
    // to a macro-generated one, even if the intermediate types differ.
    // ─────────────────────────────────────────────────────────────────────────
    print("7. Extensional equality (~=) — same morphism across any construction")
    print()
    // ~= requires the same Root AND the same Value; Next may differ.
    // handBuilt encodes the same 4-hop Company → Department morphism as dept/full.
    let handBuilt = InductiveKeyPath(
        \Company.division,
        InductiveKeyPath(
            \Division.region,
            InductiveKeyPath(\Region.hub, \Hub.department)
        )
    )
    print("   dept ~= handBuilt : \(dept ~= handBuilt)")   // true — same 4-hop morphism

    // A path with an identity hop inserted has a different Next type but the
    // same cut-eliminated morphism as div.  ~= sees through the identity hop.
    let divWithIdentity: InductiveKeyPath<Company, Company, Division> =
        #inductive(\Company.self.division)
    print("   div  ~= divWithIdentity : \(div ~= divWithIdentity)")  // true — identity eliminated
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 8. Intensional partial order (>=, <=, >, <)
    //
    // These mirror the extensional >=~ family but compare the raw structural
    // (branch/leaf) representation instead of going through cut-elimination.
    // They accept cross-Next pairs (same Root; any Next, any Value), just like
    // their extensional counterparts.  Prefer >=~ when identity hops may be
    // present; use >= when paths are known to have no identity hops.
    // ─────────────────────────────────────────────────────────────────────────
    print("8. Intensional partial order — >=, <=, >, <")
    print()
    print("   div  >= reg  : \(div  >= reg)")    // true
    print("   div  >= dept : \(div  >= dept)")   // true
    print("   dept <= reg  : \(dept <= reg)")    // true
    print("   dept <= div  : \(dept <= div)")    // true
    print("   div  >  div  : \(div  >  div)")    // false — not strict
    print("   dept <  div  : \(dept <  div)")    // true
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 9. Pairwise relationship table
    //
    // classify all ordered pairs from the five generated types, plus the
    // unrelated name path.
    // ─────────────────────────────────────────────────────────────────────────
    print("9. Full pairwise relationship table")
    print()

    let labeled: [(String, any _InductiveKeyPathComponents)] = [
        ("Division",   div),
        ("Region",     reg),
        ("Hub",        hub),
        ("Department", dept),
        ("CompanyToDept (outer)", full),
        ("name",       name),
    ]

    func rel(_ l: any _InductiveKeyPathComponents, _ r: any _InductiveKeyPathComponents) -> KeyPathRelationship {
        let lc = l.componentKeyPaths
        let rc = r.componentKeyPaths
        let lIsSuper = lc.count <= rc.count && zip(lc, rc).allSatisfy { $0 == $1 }
        let rIsSuper = rc.count <= lc.count && zip(rc, lc).allSatisfy { $0 == $1 }
        switch (lIsSuper, rIsSuper) {
        case (true,  true):  return .equal
        case (true,  false): return .superpath
        case (false, true):  return .subpath
        default:             return .unrelated
        }
    }

    for (lLabel, lPath) in labeled {
        for (rLabel, rPath) in labeled where rLabel != lLabel {
            let r = rel(lPath, rPath)
            let marker: String
            switch r {
            case .superpath:  marker = ">"
            case .subpath:    marker = "<"
            case .equal:      marker = "="
            case .unrelated:  marker = "⊥"
            }
            print("   \(marker)  \(lLabel) → \(rLabel): \(r)")
        }
    }
    print()

    // ─────────────────────────────────────────────────────────────────────────
    // 10. names: [...] variant — custom struct names
    //
    // OrgToRegion uses the generic form @Inductive<Company> with names: ["Div", "Reg"],
    // so the nested types are OrgToRegion.Div and OrgToRegion.Div.Reg instead of
    // the auto-generated UpperCamelCase names.  The same operators apply unchanged.
    // ─────────────────────────────────────────────────────────────────────────
    print("10. Custom names: OrgToRegion.Div vs OrgToRegion.Div.Reg")
    print()
    let divNamed = OrgToRegion.Div.value
    let regNamed = OrgToRegion.Div.Reg.value
    print("    classify(divNamed, regNamed) → \(classify(divNamed, regNamed))")  // superpath
    print("    divNamed >=~ regNamed : \(divNamed >=~ regNamed)")                // true
    print("    regNamed <~  divNamed : \(regNamed <~  divNamed)")                // true
    print()
}
