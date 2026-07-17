---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-17
confidence: high
source: memory-migration
---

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

---

## Classical get/set laws (Penner / lens library)

In addition to structural P1–P8 (path algebra), a **writable** lens should satisfy the classical three laws from [[Content/Penner-Optics-By-Example-2020]] §3.5:

1. **set-get** — you get back what you set: `view l (set l newValue structure) == newValue`
2. **get-set** — setting back what you got is a no-op: `set l (view l structure) structure == structure`
3. **set-set** — last write wins: `set l v2 (set l v1 structure) == set l v2 structure`

These ensure no hidden counters, dual-writes, or dropped updates. `makeLenses`-generated field lenses are lawful. Virtual fields, clamping, and overlapping products may intentionally fail one or more laws — document them when useful.

P1–P8 are about **path representation** in InductiveKeyPath; the classical trio is about **get/set behaviour** once Plan 3 writable lenses land. Both layers matter.
