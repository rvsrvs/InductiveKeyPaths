---
name: prism-law-verifier
description: Use after adding or modifying a CasePathable conformance, a PrismTypes node struct, or an InductiveCasePath construction. Verifies prism round-trip laws (Law 1 and Law 2).
metadata:
  type: skill
---

# Prism Law Verifier

Verify the two prism round-trip laws for any `PrismTypes` conformer or
`InductiveCasePath` value.

## The Two Laws

For any case path `cp` with `Root` and `Value`:

**Law 1 — preview-after-review (embed then extract is identity):**
```
cp.preview(cp.review(value)) == value   for all value: Value
```

**Law 2 — review-after-preview (extract then embed is identity on matched cases):**
```
if let v = cp.preview(root) { cp.review(v) == root }   for all root: Root
```

A correct prism satisfies both laws. Law 1 failing means `review` (embed) produces
a value that `preview` (extract) cannot recover. Law 2 failing means `preview` returns
a value but re-embedding it changes the `Root`.

## How to Call `preview` and `review`

### Via `InductiveCasePath` directly

```swift
let cp = OrgUnit.Prisms.division   // InductiveCasePath<OrgUnit, Never, Division>

// Law 1
let div = Division(name: "Eng")
let roundTrip1 = cp.preview(cp.review(div))  // Division?
assert(roundTrip1 == div, "Law 1 failed")

// Law 2
let root: OrgUnit = .division(div)
if let extracted = cp.preview(root) {
    assert(cp.review(extracted) == root, "Law 2 failed")
}

// Wrong case — must return nil
let wrong: OrgUnit = .inactive
assert(cp.preview(wrong) == nil, "Wrong case should be nil")
```

### Via `AnyCasePath` (CasePathable)

```swift
let ackp = OrgUnit.allCasePaths.division   // AnyCasePath<OrgUnit, Division>

// Law 1
assert(ackp.extract(from: ackp.embed(div)) == div)

// Law 2
let root: OrgUnit = .division(div)
assert(ackp.embed(ackp.extract(from: root)!) == root)
```

### Via `PrismTypes` static API

```swift
// PrismTypes provides extract(from:) and embed(_:) as protocol extensions
OrgUnit.Prisms.DivisionNode.extract(from: root)   // Division?
OrgUnit.Prisms.DivisionNode.embed(div)            // OrgUnit
```

## Failure Modes to Watch For

| Symptom | Likely cause |
|---|---|
| Law 1 fails for multi-value case | `review` uses wrong tuple order in `embed` |
| Law 2 fails for zero-value case | `review` returns a different instance (`Void` equality issue) |
| Both laws fail | `caseStep` key path refers to the wrong case |
| Nil for the correct case | `\T.Cases.caseName` expression resolves to wrong key path |
| `components.count == 0` | Forgot to include `caseStep` in `components` |

## Locating the Relevant Tests

- `InductiveCasePath` laws: `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift`
  — `@Suite("Prism Laws")` group with `testPrismLaw1` and `testPrismLaw2`.
- `AnyCasePath` round-trip laws: `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift`
  — `AnyCasePath Round-Trip Laws` suite.
- `PrismTypes` extraction: `PrismProtocolTests.swift` — `PrismTypes Static API` suite.

## Quick Verification via RunCodeSnippet

Use `RunCodeSnippet` in the context of a test file that imports `KeyPathAlgebra`:

```swift
let cp = OrgUnit.Prisms.division
let div = Division(name: "Test")

// Law 1
let rt1 = cp.preview(cp.review(div))
print("Law 1:", rt1 == div ? "✓" : "✗ \(String(describing: rt1))")

// Law 2
let root: OrgUnit = .division(div)
if let v = cp.preview(root) {
    print("Law 2:", cp.review(v) == root ? "✓" : "✗")
} else {
    print("Law 2: preview returned nil for matched case — FAIL")
}
```

## Report format

Report each failing law as actionable side information a fix can consume directly, not as
a bare verdict:

```
FILE:     Sources/InductiveKeyPath/InductiveCasePath.swift:52   (or the RunCodeSnippet context)
LAW:      Law 1 — preview-after-review is identity
EXPECTED: cp.preview(cp.review(div)) == div
ACTUAL:   nil
CAUSE:    review uses wrong tuple order in embed (see Failure Modes)
FIX:      align the embed tuple order with the case's associated-value order
```

If both laws hold: "Both prism laws verified (Law 1, Law 2)."

## Reference

- Q1–Q8 formal properties: `InductiveCasePathTests.swift`
- Kleisli composition law (Q1): `cp.preview(root) == ck.extract(root).flatMap { child.preview($0) }`
- `VisionSupplement.md` §§10–13: Kleisli ambient category and prism semantics
