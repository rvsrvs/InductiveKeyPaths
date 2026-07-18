---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
---

# Contractible Types

A type is **contractible** when it has a point and a continuous contraction of the whole type onto that point — in type theory: a center and a path from the center to every point. Source: Rijke 2019 §8 — [[Content/Rijke-Introduction-to-HoTT-2019]]; context: [[TypeTheory/Homotopy-Type-Theory]].

## Definition

```text
is-contr(A) ≔ ∑(c:A) ∏(x:A) c = x
```

- **Center of contraction** `c : A`  
- **Contraction** `C : ∏(x:A) c = x` — a homotopy from the constant map at *c* to `id_A`

## Standard facts (Rijke)

| Fact | Content |
|---|---|
| Unit type | `1` is contractible (center `★`, induction gives paths) |
| Based path space | For any `a : A`, `∑(x:A) a = x` is contractible (center `(a, refl)`) |
| Singleton induction | Contractible ⇔ pointed + “induction like unit” (with propositional computation) |
| Fibers | `fib_f(b) ≔ ∑(a:A) f(a) = b`; equivalences ↔ maps with **contractible fibers** (§8.2–8.3) |

## Equivalences (adjacent §7)

A map `f : A → B` is an **equivalence** when it is bi-invertible:

```text
sec(f)  ≔ ∑(g:B→A) f ∘ g ∼ id_B
retr(f) ≔ ∑(h:B→A) h ∘ f ∼ id_A
is-equiv(f) ≔ sec(f) × retr(f)
A ≃ B ≔ ∑(f:A→B) is-equiv(f)
```

Homotopy of functions: `f ∼ g ≔ ∏(x:A) f(x) = g(x)`. Section and retraction can be different; one proves they are homotopic and upgrades to a two-sided inverse.

## Truncation ladder (next level §10)

Contractible types sit at the bottom of the homotopical hierarchy:

```text
is-contr(A)          -- (-2)-truncated
is-prop(A) ≔ ∏(x,y) is-contr(x = y)   -- proposition / proof-irrelevant
is-set(A)  ≔ ∏(x,y) is-prop(x = y)    -- sets / axiom K
```

Empty type is a proposition (not contractible). Inhabited propositions are contractible.

## Map to InductiveKeyPath

[[DependentTypes]] already records the intended analogy:

> Two values of the same `DependentTypes` witness type are always equal; the type identity encodes the path value; zero stored properties → **contractible** in the HoTT sense applied to Swift.

More carefully:

| HoTT | IKP approximation |
|---|---|
| `is-contr(A)` with center *c* | Zero-size struct conforming to `DependentTypes`; only one value of that type |
| Path `c = x` as data | Erased: Swift does not store the contraction; uniqueness is by type identity / no fields |
| Based path space contractible | “The type *is* the path” — not a Σ of value + proof |
| Contractible *map* / fiber | Closer to “unique focus” intuitions; not encoded as `is-equiv` in the library |

Univalence and higher paths are **out of scope** for the implementation; the word “contractible” on the DependentTypes page is a *design metaphor* grounded in this definition, not a checked HoTT proof.

## Related pages

[[TypeTheory/Homotopy-Type-Theory]] · [[TypeTheory/Identity-Types]] · [[DependentTypes]] · [[Content/Rijke-Introduction-to-HoTT-2019]] · [[People/Egbert-Rijke]] · [[TypeTheory/Existential-Types]]
