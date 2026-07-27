// MARK: - Product-family conformances to the optic hierarchy

//
// `InductiveKeyPath`'s family is read-only, so its case structs conform ``Getter`` — the `get`
// witness lives in `InductiveKeyPath+Conformances.swift`. `InductiveWritableKeyPath`'s family is a
// full read-write lens, so its case structs conform ``Lens`` (`Getter` + `Setter`) — the
// `get`/`set`/`modify` witnesses live in `InductiveWritableKeyPath+Conformances.swift`. Only the
// conformance declarations live here; the requirement implementations sit beside each family's other
// domain operations.

extension InductiveKeyPath.Leaf: Getter {}
extension InductiveKeyPath.Branch: Getter {}

extension InductiveWritableKeyPath.Leaf: Lens {}
extension InductiveWritableKeyPath.Branch: Lens {}
