# Testing Requirements — General

## 9.0 Swift Testing Framework

**REQUIRED:** All tests MUST use Swift Testing (`import Testing`). Do not use XCTest unless bridging
to an existing test target that cannot be migrated.

### 9.0.1 Test Declaration

Use the `@Test` attribute. Never prefix function names with `test`.

✅ **REQUIRED:**

```swift
@Test("addition produces correct sum")
func additionResult() {
    #expect(1 + 1 == 2)
}
```

❌ **PROHIBITED:**

```swift
func testAddition() {
    XCTAssertEqual(1 + 1, 2)
}
```

### 9.0.2 Assertions

Use `#expect` for non-fatal assertions and `#require` to stop a test on failure.

```swift
@Test("value is present")
func valuePresent() throws {
    let value = try #require(optionalValue)  // stops test if nil
    #expect(value > 0)                        // continues on failure
}
```

Never use `XCTAssert*` functions. Never use `assert()` or `precondition()` inside tests.

### 9.0.3 Async Tests

Mark `@Test` functions `async` directly. Do not wrap in `Task { }` or use `XCTestExpectation`.

```swift
@Test("fetch succeeds")
func fetchSucceeds() async throws {
    let result = await fetch()
    #expect(result != nil)
}
```

### 9.0.4 Parameterized Tests

Use `@Test(arguments:)` instead of loops inside a single test body.

```swift
@Test("all values round-trip", arguments: [1, 42, 100])
func roundTrip(value: Int) {
    #expect(decode(encode(value)) == value)
}
```

For multi-dimensional cases, use `arguments: zip(inputs, expectations)`.

### 9.0.5 Grouping with @Suite

Any struct containing `@Test` methods is automatically a test suite — `@Suite` is not required for that alone. Use `@Suite` only when you need to name the suite or attach traits (e.g. `.serialized`, `.tags(.networking)`):

```swift
// No @Suite needed — struct with @Test methods is a suite automatically
struct StackTests {
    @Test("push increases count")
    func pushIncreasesCount() { ... }
}

// @Suite required when attaching traits or customizing the display name
@Suite("Stack — network tests", .tags(.networking))
struct StackNetworkTests {
    @Test("fetch succeeds")
    func fetchSucceeds() async throws { ... }
}
```

Nested suites are allowed for sub-feature grouping. Avoid more than two levels.

### 9.0.6 Known Issues

Use `withKnownIssue` for tests that are expected to fail. Never `#if false` or comment out a test
without tracking the failure.

```swift
@Test("feature not yet implemented")
func featureNotYetImplemented() {
    withKnownIssue("tracked in #42") {
        #expect(unimplementedFeature() == expectedResult)
    }
}
```

### 9.0.7 File Length

Split test files that exceed 400 lines. One file per `@Suite` or per logical test group.

### 9.0.8 Test Doubles

Prefer real implementations over mocks. When isolation is necessary, use protocols with concrete
test doubles. Do not use framework-level mocking libraries.

### 9.0.9 Error Path Coverage

Every public function that can fail MUST have at least one test for each documented failure mode.
Use typed throws in production code and `#expect(throws:)` in tests:

```swift
@Test("empty input throws emptyInput")
func emptyInputThrows() {
    #expect(throws: MyError.emptyInput) {
        try parse("")
    }
}
```

### 9.0.10 Compilation Requirements

Test targets compile with the same standards as production code. Zero warnings, zero errors.
`-warnings-as-errors` applies unless the target is explicitly exempted in Package.swift.

---

## 9.1 Assertion Quality — CustomDump

Use `expectNoDifference` (from `CustomDump`) instead of `#expect(lhs == rhs)` for
equality assertions. It prints a structured diff on failure instead of raw `!=` output.

```swift
// ✅ REQUIRED — shows diff on failure
expectNoDifference(result, expected)

// ❌ PROHIBITED — raw equality output on failure
#expect(result == expected)
```

For assertions on mutations, use `expectDifference`:

```swift
// ✅ REQUIRED for mutation tests
expectDifference(model.path) {
    model.doSomething()
} changes: {
    $0.leaf = newValue
}
```

Rules:

- **DO NOT** use the legacy `XCTAssertNoDifference`/`XCTAssertDifference` forms.
- **ONLY** use `expectDifference` with value types.
- **ALWAYS** mutate the minimal fields — not entire structs or array elements.
- **PREFER** `expectDifference` over `expectNoDifference` when asserting the result of an action.

---

## 9.2 Test Target Transitive Dependencies

Test targets inherit all transitive dependencies from the target they test.
**Do NOT re-link any dependency already reachable transitively.** Doing so produces:

> `objc[…]: Class X is implemented in both … and … One of the two must be removed.`

```swift
// ✅ CORRECT — CustomDump not in MyLibrary's deps, link it here
.testTarget(
    name: "MyLibraryTests",
    dependencies: [
        "MyLibrary",
        .product(name: "CustomDump", package: "swift-custom-dump"),
    ]
)

// ❌ WRONG — if MyLibrary already links SnapshotTesting transitively,
//   re-linking it in the test target causes duplicate-symbol warnings
.testTarget(
    name: "MyLibraryTests",
    dependencies: [
        "MyLibrary",
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
    ]
)
```
