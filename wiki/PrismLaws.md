---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-17
confidence: high
source: memory-migration
---

# PrismLaws

Formal properties Q1–Q8 for `InductiveCasePath` (the Kleisli analogues of [[LensLaws]] P1–P8) plus the classical prism round-trip laws. Source: `VisionSupplement.md` §12.

---

## Structural properties Q1–Q8

**Q1 — Kleisli composition invariant**
For every `.branch(caseKeyPath: ck, child: tail)`:
```
cp.preview(root) == ck.extract(root).flatMap { tail.preview($0) }
```
This is the Kleisli functoriality condition — the exact analogue of P1 for [[CategoryTheory#Kleisli(Maybe)]].

**Q2 — Component sequence length**
`cp.componentKeyPaths.count` equals the number of non-identity case hops. Identity hops are cut-eliminated.

**Q3 — Component sequence decomposition**
```
.branch:  cp.componentKeyPaths == [ck] + tail.componentKeyPaths
.leaf:    cp.componentKeyPaths == [ck]
```
Each element is a `CaseKeyPath` erased to `AnyKeyPath`.

**Q4 — Extensional matching (quotient property)**
Equal `componentKeyPaths` → `cp1 ~= cp2` and equal hashValues.
Two paths traversing the same sequence of case projections represent the same morphism in the free Kleisli category.

**Q5–Q8** parallel P5–P8 with case paths and `preview` in place of `keyPath`.

---

## Classical prism round-trip laws

These are the sum-type analogues of lens laws (get-after-set, set-after-get). A path violating either is not a prism in the categorical sense.

**Law 1 — preview-after-review (embed then extract)**
```
cp.preview(cp.review(value)) == value
```
Embedding then extracting always succeeds and returns the original value.

**Law 2 — review-after-preview (extract then re-embed)**
If `cp.preview(root) == .some(value)` then:
```
cp.review(value) == root
```
Extracting then re-embedding reconstructs the original sum.

---

See [[CategoryTheory]] (Q1 as Kleisli functoriality), [[InductiveCasePath]], [[Prism]], [[LensLaws]] (P1–P8: the Swft analogues).

---

## Penner’s three prism laws (naming)

[[Content/Penner-Optics-By-Example-2020]] §9.3 names the classical round-trips and adds a polymorphic third law:

| # | Penner name | Core idea |
|---|---|---|
| 1 | **Review-Preview** | `preview p (review p value) == Just value` — same as Law 1 above |
| 2 | **Prism Complement** | successful preview then review rebuilds `s` — same as Law 2 above |
| 3 | **Pass-through Reversion** | if match fails, type-casting the unmatched structure through the prism and back is identity (`matching`) |

Heart of the laws: a prism is a **reversible pattern match**. `_Show :: Prism' String a` can fail complement law on whitespace normalization while remaining “close enough” for practice. Custom prisms that break Review-Preview are usually wrong.
