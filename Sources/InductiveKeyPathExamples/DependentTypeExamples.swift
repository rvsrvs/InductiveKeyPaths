//
//  DependentTypeExamples.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

@_spi(Internals) import InductiveKeyPath

// MARK: - @Inductive examples
//
// The @Inductive macro generates the full DependentTypes conformance from a
// single key-path attribute.  The three declarations that used to be written
// by hand:
//
//   extension HubCity: DependentTypes {
//       #keypath("value", \Company.division.region.hub.city, access: .public, static: true)
//       var next: D.Next.Type { D.Next.self }
//   }
//
// collapse to one annotated, empty struct body.  Note: the conformance is
// added by the macro's generated extension, so the struct body must NOT also
// list DependentTypes (that would be a redundant conformance error).
//
// Two equivalent syntactic forms are accepted:
//
//   Rooted form  — root type written inline in the key path literal:
//       @Inductive(rootKeyPath: \Company.division.region.hub)
//
//   Generic form — root type as a type argument, relative key path:
//       @Inductive<Company>(rootKeyPath: \.division.region.hub)

// Rooted form: root type is explicit in the key path literal.
@Inductive(keyPath: \Company.division)
public struct CompanyDivision {}

// Hand-written CompanyToHubPath conforming to the full OpticTypes protocol stack.
// This serves as the canonical reference for Phase 4's macro output.
public struct CompanyToHubPath: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
    public typealias Root        = Company
    public typealias Predecessor = Company          // root: Predecessor == Root
    public typealias Value       = D.Value          // = Company (identity path)
    public typealias Next        = Division.D.Value // = Division (model type)
    public static let value      = \Root.self
    // Explicit type annotation drives conformance checking for OpticPathTypes.step.
    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value>         = \Root.self
    // root has zero hops: it is a prefix of every path.
    nonisolated(unsafe) public static let components: [AnyKeyPath] = []

    public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
        public typealias Root        = D.Root
        public typealias Predecessor = CompanyToHubPath.Value // = Company (model)
        public typealias Value       = D.Value                // = Division (model)
        public typealias Next        = Region.D.Value         // = Region (model)
        public static let value      = \Root.division
        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value>   = \CompanyToHubPath.Value.division
        nonisolated(unsafe) public static let components: [AnyKeyPath] = [
            \CompanyToHubPath.Value.division,
        ]

        public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
            public typealias Root        = D.Root
            public typealias Predecessor = Division.Value // = Division (model)
            public typealias Value       = D.Value        // = Region (model)
            public typealias Next        = Hub.D.Value    // = Hub (model)
            public static let value      = \Root.division.region
            nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
            nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                \CompanyToHubPath.Value.division,
                \Division.Value.region,
            ]

            public struct Hub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public typealias Root        = D.Root
                public typealias Predecessor = Region.Value // = Region (model)
                public typealias Value       = D.Value      // = Hub (model)
                public typealias Next        = Never        // leaf sentinel
                public static let value      = \Root.division.region.hub
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Region.Value.hub
                nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                    \CompanyToHubPath.Value.division,
                    \Division.Value.region,
                    \Region.Value.hub,
                ]
            }
        }
    }
}

@Inductive(rootKeyPath: \Company.division.region.hub)
public struct CompanyToHub {}

@Inductive(keyPath: \Company.division.region.hub.city)
public struct HubCity {}

// Generic form: root type supplied as a type argument; relative key path used.
@Inductive<Company>(rootKeyPath: \.division.region.hub.department.team.headcount)
public struct TeamHeadcount {}

// MARK: -

public func runDependentTypeExamples() {
    let company = Company(
        name: "Acme Corp",
        division: Division(
            name: "Engineering",
            region: Region(
                name: "APAC",
                hub: Hub(
                    city: "Singapore",
                    department: Department(
                        name: "Platform",
                        team: Team(name: "Core", headcount: 12)
                    )
                )
            )
        )
    )
    print("=== @Inductive Dependent Type Examples ===")
    print()

    // .value is the static InductiveKeyPath the macro generates via #keypath.
    print("CompanyToHub.Next: \(CompanyToHubPath.Next.self)")
    print()

    // .value is the static InductiveKeyPath the macro generates via #keypath.
    print("Key-path reads via macro-generated .value:")
    print("  1-hop  CompanyDivision → \(company[keyPath: CompanyDivision.value.keyPath].name)")
    print("  3-hop  RegionHub       → \(company[keyPath: CompanyToHub.value.keyPath].city)")
    print("  4-hop  HubCity         → \(company[keyPath: HubCity.value.keyPath])")
    print("  6-hop  TeamHeadcount   → \(company[keyPath: TeamHeadcount.value.keyPath])")
    print()

    // D is the type of .value; D.Next is its inductive tail type.
    print("Inductive structure (D and D.Next):")
    print("  CompanyDivision.D      = \(CompanyDivision.D.self)")
    print("  CompanyDivision.D.Next = \(CompanyDivision.D.Next.self)")
    print()
    print("  HubCity.D      = \(HubCity.D.self)")
    print("  HubCity.D.Next = \(HubCity.D.Next.self)")
    print()

    // Static and instance .value are identical.
    let p = HubCity()
    print("Static and instance .value are equal: \(HubCity.value == p.value)")
    print()
}

// MARK: - Optic Algebra Examples

public func runOpticAlgebraExamples() {
    print("=== OpticTypes Path Algebra Examples ===")
    print()

    // Superpath (>=~): L's components are a prefix of R's — L is an ancestor of R.
    print("Superpath (>=~): L is an ancestor of R")
    print("  root >=~ Division : \(CompanyToHubPath.self >=~ CompanyToHubPath.Division.self)")                          // true
    print("  root >=~ Hub      : \(CompanyToHubPath.self >=~ CompanyToHubPath.Division.Region.Hub.self)")               // true (transitive)
    print("  Division >=~ root : \(CompanyToHubPath.Division.self >=~ CompanyToHubPath.self)")                          // false
    print("  Division >=~ Hub  : \(CompanyToHubPath.Division.self >=~ CompanyToHubPath.Division.Region.Hub.self)")      // true (transitive)
    print("  Division >=~ Division : \(CompanyToHubPath.Division.self >=~ CompanyToHubPath.Division.self)")             // true (reflexive)
    print()

    // Subpath (<=~): L's components extend R's — L is a descendant of R.
    print("Subpath (<=~): L is a descendant of R")
    print("  Region <=~ Division : \(CompanyToHubPath.Division.Region.self <=~ CompanyToHubPath.Division.self)")        // true
    print("  Hub    <=~ root     : \(CompanyToHubPath.Division.Region.Hub.self <=~ CompanyToHubPath.self)")             // true
    print("  Division <=~ Hub    : \(CompanyToHubPath.Division.self <=~ CompanyToHubPath.Division.Region.Hub.self)")    // false
    print()

    // Strict ordering (>~, <~): exclude the reflexive case.
    print("Strict ordering (>~, <~)")
    print("  Division >~ Region   : \(CompanyToHubPath.Division.self >~ CompanyToHubPath.Division.Region.self)")        // true
    print("  Division >~ Division : \(CompanyToHubPath.Division.self >~ CompanyToHubPath.Division.self)")               // false (strict)
    print("  Hub <~ Division      : \(CompanyToHubPath.Division.Region.Hub.self <~ CompanyToHubPath.Division.self)")    // true
    print("  Hub <~ Hub           : \(CompanyToHubPath.Division.Region.Hub.self <~ CompanyToHubPath.Division.Region.Hub.self)") // false
    print()

    // classify: returns the KeyPathRelationship between two paths.
    print("classify: returns KeyPathRelationship")
    let rootVsDiv = classify(CompanyToHubPath.self, CompanyToHubPath.Division.self)
    let divVsHub  = classify(CompanyToHubPath.Division.self, CompanyToHubPath.Division.Region.Hub.self)
    let hubVsDiv  = classify(CompanyToHubPath.Division.Region.Hub.self, CompanyToHubPath.Division.self)
    let divVsDiv  = classify(CompanyToHubPath.Division.self, CompanyToHubPath.Division.self)
    print("  classify(root, Division) = \(rootVsDiv)")    // superpath
    print("  classify(Division, Hub)  = \(divVsHub)")     // superpath
    print("  classify(Hub, Division)  = \(hubVsDiv)")     // subpath
    print("  classify(Division, Division) = \(divVsDiv)") // equal
    print()
    print("  Note: .unrelated applies to sibling paths sharing a Root but diverging at some hop.")
    print()

    // isImmediateParent: compile-time proof of adjacency (no type erasure).
    print("isImmediateParent: compile-time proof of immediate parent-child relationship")
    let rootIsParentOfDiv   = CompanyToHubPath.isImmediateParent(of: CompanyToHubPath.Division.self)
    let divIsParentOfRegion = CompanyToHubPath.Division.isImmediateParent(of: CompanyToHubPath.Division.Region.self)
    let regionIsParentOfHub = CompanyToHubPath.Division.Region.isImmediateParent(of: CompanyToHubPath.Division.Region.Hub.self)
    print("  root.isImmediateParent(of: Division) = \(rootIsParentOfDiv)")      // true
    print("  Division.isImmediateParent(of: Region) = \(divIsParentOfRegion)")  // true
    print("  Region.isImmediateParent(of: Hub) = \(regionIsParentOfHub)")       // true
    print()
    print("  Note: root.isImmediateParent(of: Region.self) is a compile error —")
    print("        Region.Predecessor == Division (model), not Company.")
    print()
}
