// MARK: - Shared fixture types

struct Base1 { var i: Int = 0; var s: String = "0" }
struct Base2 { var i: Int = 1; var s: String = "1" }
struct Base3 { var i: Int = 2; var s: String = "2" }
struct Parent1 { var base1: Base1; var base2: Base2; var i: Int = 3 }
struct GrandParent { var base3: Base3; var parent1: Parent1; var i: Int = 3 }
struct GreatGrandParent { var grandParent: GrandParent }
struct Ancestor { var greatGrandParent: GreatGrandParent }
struct PrimalAncestor { var ancestor: Ancestor }
