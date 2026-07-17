import InductiveCasePath
import TypeFamilies

// Clean-room enum fixtures for #inductive CasePath macro tests.

@Prism
public enum Leaf1: Sendable, Equatable {
    case x(Int)
    case y(String)
    case empty
}

@Prism
public enum Leaf2: Sendable, Equatable {
    case a(Double)
    case b(Bool)
}

@Prism
public enum Branch1: Sendable, Equatable {
    case left(Leaf1)
    case right(Leaf2)
    case top
}

@Prism
public enum Root1: Sendable, Equatable {
    case branch(Branch1)
    case direct(Int)
    case unit
}
