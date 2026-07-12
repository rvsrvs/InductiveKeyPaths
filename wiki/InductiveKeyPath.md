# InductiveKeyPath

Recursive enum that preserves the first intermediate type (`Next`) in a multi-hop key path — the type information that Swift's `KeyPath<Root, Value>` erases.

```swift
public enum InductiveKeyPath<Root, Next, Value>: InductiveTypes {
    case leaf(KeyPath<Root, Value>)      // Next == Never: single-hop path
    case branch(
        keyPath: KeyPath<Root, Next>,    // first hop
        child:   any InductiveKeyPathElement<Next, Value>  // remaining hops
    )
}
```

**Three type parameters:**
- `Root` — source type
- `Next` — first intermediate type; `Never` for leaf (single-hop sentinel)
- `Value` — target type

**The GADT limitation:** `.branch` uses `any InductiveKeyPathElement<Next, Value>` for `child` because Swift enum cases cannot introduce per-case type parameters. The child's own inner intermediate type is erased. See [[GADT]].

**Key invariant (P1 — Functoriality):**
For every `.branch(keyPath: kp, child: tail)`:
```
p.keyPath == kp.appending(path: tail.keyPath)!
```
This is the statement that the forgetful functor **U : FreeKeyPath → Swft** is a functor. See [[CategoryTheory]].

**Normal form:** `componentKeyPaths: [AnyKeyPath]` — the cut-eliminated sequence of single-hop key paths. Two `InductiveKeyPath` values are the same morphism iff their component sequences are equal. Identity hops (`\.self`) are omitted.

**Algebra:** extensional equality `~=`, prefix ordering `>=~`/`<=~`, `classify`. See [[OpticAlgebra]].

**Macros:** `#inductive`, `@Inductive(keyPath:)`, `@Inductive(rootKeyPath:)`. See [[MacroSystem]].

**Formal properties:** [[LensLaws]] (P1–P8).

**Sum-type parallel:** [[InductiveCasePath]].
