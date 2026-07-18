---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2020
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0280-enum-cases-as-protocol-witnesses.md
---

# SE-0280: Enum cases as protocol witnesses

**Proposal:** [SE-0280](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0280-enum-cases-as-protocol-witnesses.md)  
**Author:** Suyash Srijan  
**Review manager:** John McCall  
**Status:** **Implemented (Swift 5.3)**  
**Impl:** [apple/swift#28916](https://github.com/apple/swift/pull/28916)  
**Bug:** [SR-3170](https://bugs.swift.org/browse/SR-3170)  
**Acceptance:** [forums](https://forums.swift.org/t/acceepted-se-0280-enum-cases-as-protocol-witnesses/34850)  
**Related:** [Protocol Witness Matching Manifesto](https://forums.swift.org/t/protocol-witness-matching-mini-manifesto/32752)

Lifts the restriction that **enum cases cannot witness static protocol requirements**. Cases already behave like `static var` / `static func` everywhere else; protocol matching is made consistent with that mental model.

Knowledge: [[Prism]], [[Optics/CaseKeyPath]]. Underpins ergonomic enum factories used by error types, TCA-style actions, and prism-related protocols.

## Motivation

Protocol with static “factory” requirements:

```swift
protocol DecodingError {
  static var fileCorrupted: Self { get }
  static func keyNotFound(_ key: String) -> Self
}
```

Pre-SE-0280, matching enum cases **failed** witness matching:

```swift
enum JSONDecodingError: DecodingError {
  case fileCorrupted      // error
  case keyNotFound(_ key: String)  // error
}
```

Even though `Foo.bar` is already a function `(Int) -> Foo` and `Foo.baz` is a value of type `Foo` — same as `static func` / `static var` on a struct.

Workaround polluted namespaces:

```swift
enum JSONDecodingError: DecodingError {
  case _fileCorrupted
  case _keyNotFound(_ key: String)
  static var fileCorrupted: Self { ._fileCorrupted }
  static func keyNotFound(_ key: String) -> Self { ._keyNotFound(key) }
}
```

Also blocked clean conformances like `DispatchTimeInterval: SchedulerTimeIntervalConvertible` where many requirements are already cases.

## Solution

Allow a static protocol requirement to be witnessed by an enum case when:

| Requirement | Case witness |
|---|---|
| `static var r: Self { get }` (or enum type) | Case with **no** associated values |
| `static func r(args…) -> Self` (or enum type) | Case with associated values and the **same argument list** |

```swift
enum JSONDecodingError: DecodingError {
  case fileCorrupted           // OK
  case keyNotFound(_ key: String)  // OK
}
```

### Matching examples (from the proposal)

```swift
protocol Foo {
  static var zero: FooEnum { get }
  static var one: Self { get }
  static func two(arg: Int) -> FooEnum
  static func three(_ arg: Int) -> Self
  static func four(_ arg: String) -> Self
  static var five: Self { get }
  static func six(_: Int) -> Self
  static func seven(_ arg: Int) -> Self
  static func eight() -> Self
}

enum FooEnum: Foo {
  case zero              // OK
  case one               // OK
  case two(arg: Int)     // OK
  case three(_ arg: Int) // OK
  case four(arg: String) // not a match (label mismatch)
  case five(arg: Int)    // not a match (var vs payload case)
  case six(Int)          // OK
  case seven(Int)        // OK
  case eight             // not a match for eight() — prefer static var
}
```

Manual implementations remain allowed; additive only.

## Source / ABI / resilience

| Aspect | Impact |
|---|---|
| Source | Additive — previously illegal code becomes legal |
| ABI / runtime | No new runtime; no ABI break for this feature itself |
| Resilience | **Switching** between case and static method/var is **not** resilient (ABI/mangling differ; pattern matching on cases breaks if you replace a case with a function) |

## Alternatives rejected

1. Declare requirements as `case` — would restrict conformers to enums only.  
2. Only allow no-payload cases without annotation — too restrictive.  
3. Leave as-is.

**Future:** broader witness matching (subtyping, default args) per the witness-matching manifesto.

## Relationship to InductiveKeyPath / prisms

| SE-0280 | Project |
|---|---|
| Cases as static factories returning `Self` | Embed direction of a prism — “construct this case” |
| Argument list of payload cases | Associated value of the case = prism focus type |
| Consistency of case ↔ static function | Mental model for `CaseKeyPath` embed: `(\Enum.Cases.home)(payload)` |
| Not a substitute for case *paths* | Extract still needs pattern match / `CaseKeyPath` / `@CasePathable` — SE-0280 only helps **protocol witness** matching for factories |

[[Reference/swift-case-paths]] / `@CasePathable` generate **key-path-shaped** prisms; SE-0280 makes enums better **protocol citizens** when a protocol demands static constructors that look like cases (errors, actions, schedulers). Both reinforce “enum cases are first-class static members.”

Does **not** by itself synthesise `CaseKeyPath` or `AllCasePaths` — that remains Point-Free macros / IKP `@Prism`.

## Related pages

[[Prism]] · [[Optics/CaseKeyPath]] · [[InductiveCasePath]] · [[Reference/swift-case-paths]] · [[PrismLaws]] · [[MacroSystem]] · [[CategoryTheory]] · [[Optics/What-Are-Optics]]
