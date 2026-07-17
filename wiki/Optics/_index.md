---
type: hub
namespace: "Optics"
updated: "2026-07-17"
---

# Optics

### Index

Routing lines, one per child page. `query` Phase 0 reads only this list to route to the right pages — the wiki's page table. Keep descriptions terse and distinctive.

- [[Optics/CaseKeyPath]] -- CaseKeyPath<Root,Value> as Swift's compiler-native prism; IS-A KeyPath/AnyKeyPath; @CasePathable macro; legacy AnyCasePath #prism #swift #optics
- [[Optics/Iso]] -- Isomorphism optic: lossless bidirectional total; get+reverseGet; Adapter in profunctor paper; not yet in InductiveKeyPath #iso #optics
- [[Optics/What-Are-Optics]] -- Swift-first intro: nested-data problem; KeyPath limits; enum gap; Bow + Point-Free history; what InductiveKeyPath adds; no Haskell required #intro #swift #optics
- [[Optics/Composition]] -- How to compose optics in Swift: InductiveTypes+DependentTypes+OpticsTypes; VL hierarchy mapped to Swift; full Penner/Monocle composition table #swift #composition #optics
- [[Optics/Van-Laarhoven]] -- The VL encoding: all optics as `(a -> f b) -> s -> f t`; functor constraint determines tier; free composition via (.) #van-laarhoven #haskell #optics
- [[Optics/Profunctor-Optics]] -- Profunctor encoding: Optic p a b s t = p a b → p s t; Cartesian/Cocartesian/Monoidal lattice; Pickering–Gibbons–Wu #profunctor #optics #haskell
- [[Optics/Traversal]] -- Traversal optic: 0-or-more foci; Applicative / FunList; generalises Lens and Prism; partsOf; future plan for Swift #traversal #optics
- [[Optics/Fold]] -- Fold optic: 0+ read-only foci; folded/toListOf/both/each; read-only half of Traversal #fold #optics #haskell
- [[Optics/Polymorphic-Optics]] -- Simple Lens' s a vs polymorphic Lens s t a b; type-changing focuses; Bow PLens mapping #polymorphic #lens #optics
- [[Optics/Observer-Pattern]] -- Observer/invalidation registry: isSuperpath dispatch via componentKeyPaths; why plain KeyPath fails; paths as dictionary keys #observer #swift #optics

### Archive

Cold pages demoted by `/wiki prune` land here — out of routing, file still on disk and greppable (L3).
