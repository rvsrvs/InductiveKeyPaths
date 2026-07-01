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

@Inductive(keyPath: \Company.division)
public struct CompanyDivision {}

@Inductive(keyPath: \Company.division.region.hub)
public struct CompanyToHub {
    public typealias Root = Company
    @Inductive(keyPath: \Company.division)
    public struct Division {
        @Inductive(keyPath: \Company.division.region)
        public struct Region {
            @Inductive(keyPath: \Company.division.region.hub)
            public struct Hub {
            }
        }
    }
}

@Inductive(keyPath: \Company.division.region.hub.city)
public struct HubCity {}

@Inductive(keyPath: \Company.division.region.hub.department.team.headcount)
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
    print("=== CompanyToHub.Division.Region.Hub.D.Value.Type = \(CompanyToHub.Division.Region.Hub.D.Value.self)")

    print("=== @Inductive Dependent Type Examples ===")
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
