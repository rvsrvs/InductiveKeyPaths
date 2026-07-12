# Recording Standards

## Table of Contents

- [10.1 Recording Configuration Requirements](#101-recording-configuration-requirements)
- [10.2 Test Suite Recording Standards](#102-test-suite-recording-standards)
- [10.3 Recording Integration Standards](#103-recording-integration-standards)
- [10.4 Recording Best Practices](#104-recording-best-practices)
- [10.5 Rerecording Procedure (MANDATORY)](#105-rerecording-procedure-mandatory)

---

## 10.1 Recording Configuration Requirements

**CRITICAL:** All macro test suites MUST use recording configuration for snapshot testing integration.

### 10.1.1 @Suite Configuration

**REQUIRED:** All macro test suites MUST include recording configuration in @Suite declarations:

```swift
@Suite("StructuralProductMacroTests", .macros(recording: RecordingConfiguration.current()))
struct StructuralProductMacroTests {
    // Test cases
}
```

**Configuration Requirements:**

- Use `.macros()` trait with recording configuration
- Use `RecordingConfiguration.current()` for dynamic configuration
- Configure appropriate macro mappings for each test suite
- Ensure environment variable integration works correctly

## 10.1.2 Environment Variable Integration

**REQUIRED:** All recording configuration MUST support environment variable control:

```swift
// Environment variable: SNAPSHOT_TESTING_RECORD
// Values: "disabled", "missing", "all"
// Default: "disabled" (safe default)

let config = RecordingConfiguration.current()
```

**Environment Variable Standards:**

- Support case-insensitive parsing
- Provide clear error messages for invalid values
- Fall back to safe defaults when environment variable is missing
- Log configuration decisions for debugging

## 10.1.3 Recording Modes

**REQUIRED:** Support all three recording modes:

1. **`.disabled` (default):** No recording, tests fail if snapshots missing
2. **`.missing`:** Record only missing snapshots
3. **`.all`:** Record all snapshots (overwrites existing)

**Usage Guidelines:**

- Use `.disabled` for CI/CD and regression testing
- Use `.missing` for initial test migration
- Use `.all` only during development when macro output changes

## 10.1.4 Managing Snapshot Directories in SwiftPM

**MANDATORY:** When a test target stores snapshots under a `__Snapshots__` directory, that directory **MUST** be
excluded in `Package.swift`:

- Add `exclude: ["__Snapshots__"]` to the corresponding `.testTarget` entry.
- Do **NOT** declare snapshot directories as processed resources (`.process`/`.copy`) because the files contain
  duplicate names across subdirectories
  (e.g., `buildZip…1.txt`), which causes SwiftPM to emit “multiple resources named …” build errors.
- After updating the manifest, run `swift build -Xswiftc -warnings-as-errors` to verify
  SwiftPM no longer issues “unhandled resource” warnings for that target.
- Apply this rule consistently for every snapshot-backed test target (e.g., `DependentTypeSyntaxTests`,
  `StructuralProductSyntaxTests`, `StructuralSumSyntaxTests`, `CainsSyntaxTests`, `UnsafeParallelZipTests`) and any
  new suites that introduce snapshots.

**Rationale:** Excluding the `__Snapshots__` directory prevents SwiftPM from trying to bundle the snapshot files
(which are already managed directly by SnapshotTesting) while keeping the build output free of warnings or manifest
errors.

## 10.2 Test Suite Recording Standards

### 10.2.1 Macro Test File Requirements

**REQUIRED:** All macro test files MUST have recording configuration:

```swift
// Required imports
import MacroTesting
import Testing

// Required @Suite configuration
@Suite("MyMacroTests", .macros(recording: RecordingConfiguration.current()))
struct MyMacroTests {
    // Test cases using assertMacro with recording
}
```

**File Requirements:**

- Import MacroTesting and Testing frameworks
- Use @Suite with .macros() trait
- Configure recording with RecordingConfiguration.current()
- All assertMacro calls work with recording enabled

#### 10.2.2 Unit Test Recording Requirements

**REQUIRED:** Unit tests using SnapshotTesting MUST integrate with RecordingConfiguration:

**File Requirements:**

- Import SnapshotTesting library
- Import TestUtils for RecordingConfiguration
- Use RecordingConfiguration.current() for recording mode detection
- Document recording workflow in test file headers

**Recording Configuration Integration:**

```swift
import SnapshotTesting
import TestUtils

// In test file header:
// To re-record snapshots when Syntax elements change:
// 1. Set SNAPSHOT_TESTING_RECORD=all environment variable
// 2. Run tests: swift test
// OR use script: AIPrompts/Roles/Coder/scripts/rerecord-test.sh --file TestFile.swift

@Suite("WidthAwareFormattingTests")
struct WidthAwareFormattingTests {
    func checkRecordingConfiguration() {
        let config = RecordingConfiguration.current()
        if config != .disabled {
            print("Recording mode: \(config)")
        }
    }

    @Test("Width-aware parameters with 8 elements")
    func testWidthAwareParameters_8Elements() {
        // ... test implementation
        assertSnapshot(matching: result.debugDescription, as: .lines)
    }
}
```

**Recording Script Integration:**

- Unit tests using SnapshotTesting work with `rerecord-test.sh` script
- Script recognizes SnapshotTesting test files (not just MacroTesting)
- Use `--file`, `--suite`, `--target`, or `--all` flags
- Script handles file-based configuration for xcodebuild compatibility

**Re-recording Workflow:**

```bash
# Re-record all unit test snapshots
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --all

# Re-record specific test suite
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --target CainsSyntaxTests

# Re-record specific test file
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --file WidthAwareFormattingTests.swift

# Re-record with specific mode
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --mode missing --file TestFile.swift
```

## 10.2.3 Snapshot File Management

**REQUIRED:** Snapshot files MUST be properly managed:

**File Organization:**

- Snapshot files generated in correct location relative to test files
- Snapshot files included in version control for regression testing
- Snapshot files reviewed like code changes in pull requests

**Naming Conventions:**

- Use descriptive snapshot names for easy identification
- Follow consistent naming patterns across test suites
- Include test context in snapshot names when helpful

## 10.2.4 Recording Validation

**REQUIRED:** All recording functionality MUST be validated:

**Test Coverage:**

- Test all recording modes (disabled, missing, all)
- Test environment variable integration
- Test macro mapping configuration
- Test snapshot file generation and loading

**Quality Assurance:**

- Recording configuration is part of code review
- Snapshot changes are reviewed like code changes
- Recording mode is verified in CI/CD
- Documentation is updated with recording guidance

## 10.3 Recording Integration Standards

### 10.3.1 Plan Implementation Integration

**REQUIRED:** Recording MUST be integrated with plan implementation workflows:

**Phase-Specific Usage:**

- Phase 1-3: Use recording during test migration
- Phase 4: Document recording usage (this phase)
- Phase 5: Test recording functionality comprehensively
- Phase 6: Finalize recording integration

**Development Workflow:**

- Enable recording when developing new macro features
- Use `missing` mode when migrating existing tests
- Verify recording works before committing changes
- Disable recording before phase completion

#### 10.3.2 CI/CD Integration

**REQUIRED:** Recording MUST be properly integrated with CI/CD:

**CI/CD Standards:**

- Always use `disabled` mode in CI/CD pipelines
- Set `SNAPSHOT_TESTING_RECORD=disabled` in CI configuration
- Verify recording mode is disabled in automated testing
- Test recording functionality in development environments only

**Environment Configuration:**

- Document environment variable usage
- Provide clear instructions for enabling recording locally
- Ensure CI/CD never accidentally enables recording

#### 10.3.3 Quality Assurance Integration

**REQUIRED:** Recording MUST be part of quality assurance processes:

**Code Review Requirements:**

- Recording configuration is reviewed like other code
- Snapshot changes are reviewed for correctness
- Recording mode is verified in pull requests
- Documentation updates include recording guidance

**Testing Requirements:**

- Recording functionality is tested comprehensively
- All recording modes are validated
- Environment variable integration is tested
- Snapshot file management is verified

## 10.4 Recording Best Practices

### 10.4.1 Development Practices

**RECOMMENDED:** Follow these practices for recording usage:

1. **Start with missing mode** when migrating existing tests
2. **Use all mode sparingly** - only when output changes significantly
3. **Always test with disabled mode** before committing
4. **Document recording decisions** in commit messages
5. **Keep snapshots in version control** for regression testing
6. **Review snapshot changes** before committing
7. **Use descriptive snapshot names** for easy identification

#### 10.4.2 Troubleshooting Practices

**RECOMMENDED:** Follow these practices for recording issues:

**Common Issues:**

- Tests fail with "snapshot not found" → Use `missing` mode
- Snapshots not updating when macro changes → Use `all` mode
- CI tests failing due to recording mode → Ensure CI uses `disabled` mode
- Recording configuration not working → Verify @Suite has .macros() trait

**Prevention:**

- Always record snapshots during initial test development
- Use `missing` mode for incremental updates
- Set environment variable in CI configuration
- Follow recording configuration checklist

#### 10.4.3 Documentation Practices

**REQUIRED:** Recording usage MUST be documented:

**Documentation Requirements:**

- Document environment variable usage
- Provide examples of different recording modes
- Include troubleshooting guide for common issues
- Update documentation when recording behavior changes

**Integration Documentation:**

- Document integration with existing workflows
- Explain CI/CD integration considerations
- Provide migration guide for existing tests
- Include performance considerations

---

## 10.5 Rerecording Procedure (MANDATORY)

**ALL snapshot re-recording MUST be performed via the script below. Do NOT run `xcodebuild` directly.**

```bash
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --file MacroTests.swift
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --suite SIMDVectorStorage
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --test testBasic
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --file BasicThreeTypesTest.swift
AIPrompts/Roles/Coder/scripts/rerecord-test.sh --all
```

Requirements:

- Always use the script with the appropriate selector flags: `--file`, `--suite`, `--test`, or `--all`.
- Ensure `SNAPSHOT_TESTING_RECORD` is managed by the script; do not set it manually unless troubleshooting.
- Verify updated snapshots and include them in commits; review diffs like code changes.
- Reference the exact command(s) used in the plan or commit message when recording is performed.
