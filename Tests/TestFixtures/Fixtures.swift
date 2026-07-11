import KeyPathAlgebra

// MARK: - Shared fixture types

public struct Base1 {
    public var i: Int
    public var s: String
    public init(i: Int = 0, s: String = "0") {
        self.i = i
        self.s = s
    }
}

public struct Base2 {
    public var i: Int
    public var s: String
    public init(i: Int = 1, s: String = "1") {
        self.i = i
        self.s = s
    }
}

public struct Base3 {
    public var i: Int
    public var s: String
    public init(i: Int = 2, s: String = "2") {
        self.i = i
        self.s = s
    }
}

public struct Parent1 {
    public var base1: Base1
    public var base2: Base2
    public var i: Int
    public init(base1: Base1 = Base1(), base2: Base2 = Base2(), i: Int = 3) {
        self.base1 = base1
        self.base2 = base2
        self.i = i
    }
}

public struct GrandParent {
    public var base3: Base3
    public var parent1: Parent1
    public var i: Int
    public init(base3: Base3 = Base3(), parent1: Parent1 = Parent1(), i: Int = 3) {
        self.base3 = base3
        self.parent1 = parent1
        self.i = i
    }
}

public struct GreatGrandParent {
    public var grandParent: GrandParent
    public init(grandParent: GrandParent = GrandParent()) {
        self.grandParent = grandParent
    }
}

public struct Ancestor {
    public var greatGrandParent: GreatGrandParent
    public init(greatGrandParent: GreatGrandParent = GreatGrandParent()) {
        self.greatGrandParent = greatGrandParent
    }
}

public struct PrimalAncestor {
    public var ancestor: Ancestor
    public init(ancestor: Ancestor = Ancestor()) {
        self.ancestor = ancestor
    }
}

/// Org hierarchy for @Inductive(rootKeyPath:) runtime tests
public struct Company {
    public var division: Division
    public init(division: Division) {
        self.division = division
    }
}

public struct Division {
    public var region: Region
    public init(region: Region) {
        self.region = region
    }
}

public struct Region {
    public var hub: Hub
    public init(hub: Hub) {
        self.hub = hub
    }
}

public struct Hub {
    public var city: String
    public init(city: String) {
        self.city = city
    }
}
