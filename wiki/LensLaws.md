# LensLaws

Formal properties P1–P8 that any correct `InductiveKeyPath` implementation must satisfy. These are consequences of the [[CategoryTheory]] definitions, not design choices. Source: `VisionSupplement.md` §9.

`p`, `q` denote `InductiveKeyPath` values; types may differ in `Next` but must share `Root` and `Value` for cross-type properties.

---

**P1 — Functoriality (composition invariant)**
For every `.branch(keyPath: kp, child: tail)`:
```
p.keyPath == kp.appending(path: tail.keyPath)!
```
This is the statement that the forgetful functor **U** is a functor. Any path violating it fails to represent a morphism in the free category.

**P2 — Component sequence length**
`p.componentKeyPaths.count` equals the number of hops whose key path is not `\.self`. Identity hops are cut-eliminated and contribute zero.

**P3 — Component sequence decomposition**
```
.branch, non-identity kp:  [kp] + tail.componentKeyPaths
.branch, identity kp:       tail.componentKeyPaths
.leaf, non-identity kp:    [kp]
.leaf, identity kp:        []
```

**P4 — Extensional matching (quotient property)**
If `p.componentKeyPaths == q.componentKeyPaths` (any `Next` types):
```
p ~= q                      // extensional match
p.hashValue == q.hashValue  // hash aligned with ~=
```
Note: `AnyHashable(p) == AnyHashable(q)` is NOT guaranteed for values of different types — `AnyHashable` uses `==` (intensional, same-type only).

**P5 — Partial order reflexivity**
```
p.isSuperpath(of: p)    // true
p.isSubpath(of: p)      // true
```

**P6 — Proper prefix implies strict superpath**
If `p.componentKeyPaths` is a proper prefix of `q.componentKeyPaths`:
```
p.isSuperpath(of: q)    // true
q.isSubpath(of: p)      // true
q.isSuperpath(of: p)    // false
p.isSubpath(of: q)      // false
```

**P7 — Value coherence with component application**
For any `root: Root`, applying each component key path in sequence yields the same result as `root[keyPath: p.keyPath]`.

**P8 — Leaf termination coincides with one syntactic hop**
`Next == Never` iff `p` was constructed from a single generating morphism. Independent of cut elimination: identity leaf has `Next == Never` and `componentKeyPaths.count == 0`; non-identity leaf has `Next == Never` and count `== 1`.

---

See [[OpticsAlgebra]] (P4–P6 as algebra laws), [[CategoryTheory]] (P1 as functoriality), [[PrismLaws]] (Q1–Q8: the Kleisli analogues).
