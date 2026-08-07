import TypeFamilies

// MARK: - Hop token enums for TestFixtures

//
// Phase 3: zero-byte `XxxHop` token enums for each property on the fixture types. These mirror what
// `@Lens`/`@Prism` would generate on production types. Tests that construct `Leaf`/`Branch` directly
// use `PathHopID(PropertyHop.self)` where the appropriate type is defined here.

// MARK: - Base1 hops

public extension Base1 {
    enum IHop {}
    enum SHop {}
}

// MARK: - Base2 hops

public extension Base2 {
    enum IHop {}
    enum SHop {}
}

// MARK: - Base3 hops

public extension Base3 {
    enum IHop {}
    enum SHop {}
}

// MARK: - Parent1 hops

public extension Parent1 {
    enum Base1Hop {}
    enum Base2Hop {}
    enum IHop {}
}

// MARK: - GrandParent hops

public extension GrandParent {
    enum Base3Hop {}
    enum Parent1Hop {}
    enum IHop {}
}

// MARK: - GreatGrandParent hops

public extension GreatGrandParent {
    enum GrandParentHop {}
}

// MARK: - Ancestor hops

public extension Ancestor {
    enum GreatGrandParentHop {}
}

// MARK: - PrimalAncestor hops

public extension PrimalAncestor {
    enum AncestorHop {}
}

// MARK: - Company / org hops

public extension Company {
    enum DivisionHop {}
}

public extension Division {
    enum RegionHop {}
}

public extension Region {
    enum HubHop {}
}

public extension Hub {
    enum CityHop {}
}
