---
type: hub
namespace: "Content"
updated: "2026-07-18"
---

# Content

### Index

Routing lines, one per child page. `query` Phase 0 reads only this list to route to the right pages — the wiki's page table. Keep descriptions terse and distinctive.

- [[Content/Rocca-Lenses-Prisms-Swift-2017]] -- Elviro Rocca 2017 pragmatic intro to Lens/Prism/Affine in Swift with laws and composition #optics #lens #prism #swift
- [[Content/Rocca-ADTs-Swift-2018]] -- Elviro Rocca 2018: Product/Coproduct ADTs as comonad, Writer monad, Either monad; railway programming in Swift #adt #monad #swift
- [[Content/Rocca-Why-Monads-2018]] -- Elviro Rocca 2018: monoids → monads, Effect/State monads, Swift HKT limitation #monad #hkt #swift
- [[Content/Inami-Functional-iOS-Architecture-2020]] -- Yasuhiro Inami iOSDC 2020: Harvest/TCA/Bow Arch comparison; contravariant Lens/Prism reducer composition; comonadic UI theory #optics #lens #prism #swift #architecture
- [[Content/Penner-Optics-By-Example-2020]] -- Chris Penner Leanpub book: practical Haskell lens guide; chapter map; IKP mapping #optics #lens #haskell #book
- [[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] -- Pickering/Gibbons/Wu ASEP paper: profunctor optics; concrete↔P equivalence; composition lattice #profunctor #optics #haskell #paper
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] -- TSPL chapter: some (opaque) vs any (boxed existential); Shape examples; IKP branch cost #swift #opaque #existential
- [[Content/Swift-Generics-Manifesto]] -- Gregor 2016 Generics Manifesto hub: complete generics + existential roadmap #swift #generics #manifesto
- [[Content/Generics-Manifesto-Removing-Restrictions]] -- Manifesto: recursive ATs, nested generics, concrete same-type extensions #swift #generics #manifesto
- [[Content/Generics-Manifesto-Parameterized-Declarations]] -- Manifesto: generic typealias/AT/subscript/let; parameterized extensions #swift #generics #manifesto
- [[Content/Generics-Manifesto-Minor-Extensions]] -- Manifesto: SE-0142-style where, protocol typealias, class bounds #swift #generics #manifesto
- [[Content/Generics-Manifesto-Major-Extensions]] -- Manifesto: conditional conformances, variadic generics, structural ext #swift #generics #manifesto
- [[Content/Generics-Manifesto-Syntactic-Improvements]] -- Manifesto: where placement, protocol<> composition, defaults in protocol #swift #generics #manifesto
- [[Content/Generics-Manifesto-Maybe]] -- Manifesto Maybe: HKT, value params, named generic args, f<T> #swift #generics #hkt
- [[Content/Generics-Manifesto-Unlikely]] -- Manifesto Unlikely: generic protocols, private conformances, retroactive #swift #generics #manifesto
- [[Content/Generics-Manifesto-Associated-Type-Inference]] -- Manifesto: AT inference complexity; SE-0108 reject keep #swift #generics #manifesto
- [[Content/SE-0244-Opaque-Result-Types]] -- SE-0244 (Swift 5.1): some P returns; reverse generics; dual of any #swift #se #opaque
- [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] -- SE-0283: tuple EHC via runtime magic; accepted then revised/reverted #swift #se #tuple
- [[Content/SE-0393-Parameter-Packs]] -- SE-0393 (Swift 5.9): each/repeat packs on functions; packs ≠ tuples #swift #se #packs
- [[Content/SE-0398-Variadic-Generic-Types]] -- SE-0398 (Swift 5.9): struct Tuple/ZipSequence<each T>; nominal pack lift #swift #se #packs
- [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] -- SE-0399 (Swift 5.9): expand abstract tuple values as packs #swift #se #packs #tuple
- [[Content/SE-0408-Pack-Iteration]] -- SE-0408 (Swift 6): for-in over packs; elementwise == #swift #se #packs
- [[Content/Parameter-Packs-Future-Directions]] -- Open pack work: enums, stored packs, concrete expand, projection #swift #packs #future
- [[Content/SE-0157-Recursive-Protocol-Constraints]] -- SE-0157 (Swift 4.1): SubSequence: Sequence recursive ATs; stdlib Collection cleanup #swift #se #generics
- [[Content/SE-0233-AdditiveArithmetic]] -- SE-0233 (Swift 5): AdditiveArithmetic under Numeric; vectors share +/zero without * #swift #se #numeric
- [[Content/SE-0280-Enum-Cases-as-Protocol-Witnesses]] -- SE-0280 (Swift 5.3): enum cases witness static var/func; prism embed mental model #swift #se #enum #prism
- [[Content/SE-0309-Unlock-Existentials]] -- SE-0309 (Swift 5.7): PAT protocols as existential types; per-member Self/assoc access rules #swift #se #existential
- [[Content/SE-0335-Existential-Any]] -- SE-0335 (Swift 5.6): explicit any spelling; dual of some; ExistentialAny migration #swift #se #existential
- [[Content/SE-0346-Primary-Associated-Types]] -- SE-0346 (Swift 5.7): protocol P<A>; some/T:P angle-bracket same-type; IKP Root,Value #swift #se #generics
- [[Content/SE-0352-Implicit-Open-Existentials]] -- SE-0352 (Swift 5.7): open any P into generic T:P at calls; re-erase results #swift #se #existential
- [[Content/SE-0353-Constrained-Existentials]] -- SE-0353 (Swift 5.7): any P<Args>; PAT same-type on existentials; IKP <Next,Value> #swift #se #existential
- [[Content/Wikipedia-Existential-Types]] -- Wikipedia Type system § Existential types (∃ vs ∀; ADT slogan; redirect note) #typetheory #existential #wikipedia
- [[Content/nLab-Existential-Type]] -- nLab existential type URL 404; Σ + logic ∃ (‖Σ‖); vs PL any #typetheory #nlab #existential
- [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] -- TOPLAS 1988: ADTs are ∃ types; SOL pack/abstype; System F + ∃ #typetheory #existential #paper
- [[Content/Rijke-Introduction-to-HoTT-2019]] -- Rijke CMU 2019 notes: MLTT + HoTT; Id, contr, univalence, circle #hott #typetheory #notes
- [[Content/Debusmann-Existential-Types-Slides]] -- Saarland 2002 TAPL slides: pack/open rules, ∃ via ∀ encoding, ADT vs objects #typetheory #existential #slides
- [[Content/Groff-Improving-UI-of-Generics-2019]] -- Joe Groff 2019 full OP: type/value matrix; reverse generics; some/any; SE roadmap #swift #generics #vision
- [[Content/WWDC22-Embrace-Swift-Generics]] -- WWDC22 110352 Holly Borla: some vs any; box/erasure; unbox; prefer some #swift #generics #wwdc
- [[Content/WWDC22-Design-Protocol-Interfaces]] -- WWDC22 110353 Slava Pestov: PAT produce/consume; constrained some/any; same-type #swift #generics #wwdc

### Archive

Cold pages demoted by `/wiki prune` land here — out of routing, file still on disk and greppable (L3).
