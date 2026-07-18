---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
---

# Homotopy Type Theory (HoTT)

**Homotopy type theory** is Martin-Löf dependent type theory interpreted so that types behave like spaces, terms like points, and **identity types** like path spaces — with higher structure (paths between paths, …) taken seriously. **Univalent foundations** adds universes in which **equivalence of types is equivalent to identity of types** (the univalence axiom).

**Primary source in this wiki:** [[Content/Rijke-Introduction-to-HoTT-2019]] (Egbert Rijke, CMU HoTT Summer School 2019).  
**Canonical book:** Univalent Foundations Program, *Homotopy Type Theory* (IAS, 2013) — cited in Rijke’s bibliography.

## Homotopy interpretation (Rijke Table I.1 sketch)

| Type theory | Homotopy theory |
|---|---|
| Type | Space |
| Term `a : A` | Point of the space |
| Identity type `a =_A b` | Path space from *a* to *b* |
| `p = q` for paths *p*, *q* | Homotopy of paths |
| Dependent type `B(x)` | Fibration over *A* |
| Transport `tr_B(p)` | Transport / path lifting in the fibration |
| Σ-type | Total space of a fibration |
| Π-type | Space of sections |

This is the vocabulary behind synthetic homotopy theory (e.g. the circle in Rijke §§14–15).

## Layers (as taught by Rijke)

```text
MLTT judgments / contexts / Π Σ + inductives
        ↓
Identity types (paths) + groupoid laws + transport
        ↓
Homotopies, equivalences ≃, contractible types & maps
        ↓
Truncation hierarchy: contr ⊃ prop ⊃ set ⊃ k-types
        ↓
Function extensionality + Univalence on universes
        ↓
Univalent algebra (groups, categories) + HITs (S¹)
```

Detail pages:

- [[TypeTheory/Identity-Types]] — Id, path induction, `ap`, transport  
- [[TypeTheory/Contractible-Types]] — `is-contr`, fibers, bi-invertible maps  
- [[TypeTheory/ProductCoproduct]] — product/coproduct; Σ/× as in MLTT  
- [[TypeTheory/Existential-Types]] — classical PL ∃ vs dependent sum Σ  

## What HoTT is *not* (for Swift / IKP readers)

- **Not** a description of Swift’s type checker. Swift equality is mostly judgmental / runtime `Equatable`; there is no user-facing path type or univalence.  
- **Not** required to implement optics. It supplies *names* already used loosely on [[DependentTypes]] (“contractible” zero-size path types) and a precise theory of Σ / Id / equivalence if you want formal analogies.  
- **Univalence is an axiom** (in these notes), not a theorem of bare MLTT — do not expect it “for free” in a programming language.

## Related pages

[[Content/Rijke-Introduction-to-HoTT-2019]] · [[People/Egbert-Rijke]] · [[TypeTheory/Identity-Types]] · [[TypeTheory/Contractible-Types]] · [[DependentTypes]] · [[CategoryTheory]] · [[TypeTheory/Existential-Types]]
