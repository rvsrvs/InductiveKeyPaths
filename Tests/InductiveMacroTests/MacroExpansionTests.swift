import Foundation
import MacroTesting
import MacroTestUtils
import OpticsMacros
import SnapshotTesting
import Testing

@Suite(
    "InductiveMacro expansion",
    .macros([InductiveMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveMacroExpansionTests {
    @Test
    func leaf() {
        assertMacro {
            "#inductive(\\Base1.i)"
        } expansion: {
            """
            {
                struct _H0 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<Base1, _> = \\Base1.i
                }
                return InductiveKeyPath.leaf(_H0.self)
            }()
            """
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            """
            {
                struct _H0 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<Parent1, _> = \\Parent1.base1
                }
                struct _H1 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \\_H0.Value.i
                }
                return InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.leaf(_H1.self))
            }()
            """
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            """
            {
                struct _H0 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<GrandParent, _> = \\GrandParent.parent1
                }
                struct _H1 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \\_H0.Value.base1
                }
                struct _H2 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \\_H1.Value.i
                }
                return InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.branch(_H1.self, tail: InductiveKeyPath.leaf(_H2.self)))
            }()
            """
        }
    }

    /// 6 components: previously crashed assertMacro on the old hop-token IIFE form (bug 1a36a0a).
    /// Re-enabled after switching to the _H{n}.self metatype factory form, which eliminates the
    /// deep _Hn.Value associated-type chain in the spine that caused the type-checker crash.
    @Test
    func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            """
            {
                struct _H0 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<PrimalAncestor, _> = \\PrimalAncestor.ancestor
                }
                struct _H1 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \\_H0.Value.greatGrandParent
                }
                struct _H2 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \\_H1.Value.grandParent
                }
                struct _H3 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H2.Value, _> = \\_H2.Value.parent1
                }
                struct _H4 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H3.Value, _> = \\_H3.Value.base1
                }
                struct _H5 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H4.Value, _> = \\_H4.Value.i
                }
                return InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.branch(_H1.self, tail: InductiveKeyPath.branch(_H2.self, tail: InductiveKeyPath.branch(_H3.self, tail: InductiveKeyPath.branch(_H4.self, tail: InductiveKeyPath.leaf(_H5.self))))))
            }()
            """
        }
    }

    /// 7 components: six nested levels, the deepest terminating in a leaf.
    /// Re-enabled after switching to the _H{n}.self metatype factory form (bug 1a36a0a fixed).
    @Test
    func sevenComponents_deepLeaf() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            """
            {
                struct _H0 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<PrimalAncestor, _> = \\PrimalAncestor.ancestor
                }
                struct _H1 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \\_H0.Value.greatGrandParent
                }
                struct _H2 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \\_H1.Value.grandParent
                }
                struct _H3 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H2.Value, _> = \\_H2.Value.parent1
                }
                struct _H4 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H3.Value, _> = \\_H3.Value.base1
                }
                struct _H5 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H4.Value, _> = \\_H4.Value.s
                }
                struct _H6 : DependentHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: KeyPath<_H5.Value, _> = \\_H5.Value.dummy
                }
                return InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.branch(_H1.self, tail: InductiveKeyPath.branch(_H2.self, tail: InductiveKeyPath.branch(_H3.self, tail: InductiveKeyPath.branch(_H4.self, tail: InductiveKeyPath.branch(_H5.self, tail: InductiveKeyPath.leaf(_H6.self)))))))
            }()
            """
        }
    }

    /// Run once with MACRO_TESTING_RECORD=missing to capture the exact visual
    /// diagnostic string (source line + arrow markers + 🛑 message).
    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            "#inductive(\\.parent1.base1.i)"
        } diagnostics: {
            """
            #inductive(\\.parent1.base1.i)
            ╰─ 🛑 #inductive requires an explicit root type, e.g. \\GrandParent.parent1 not \\.parent1
            """
        }
    }
}

// MARK: - #inductiveWritable expansion (the writable lens term-former)

@Suite(
    "InductiveWritableMacro expansion",
    .macros(["inductiveWritable": InductiveWritableMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveWritableMacroExpansionTests {
    // Phase 4 re-record: all snapshots updated to the IIFE form emitted by Phase 3.
    // `DependentWritableHop` / `WritableKeyPath<Root, _>` replace the old flat form.

    @Test
    func leaf() {
        assertMacro {
            "#inductiveWritable(\\Base1.i)"
        } expansion: {
            """
            {
                struct _H0 : DependentWritableHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: WritableKeyPath<Base1, _> = \\Base1.i
                }
                return InductiveWritableKeyPath.leaf(_H0.self)
            }()
            """
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductiveWritable(\\Parent1.base1.i)"
        } expansion: {
            """
            {
                struct _H0 : DependentWritableHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: WritableKeyPath<Parent1, _> = \\Parent1.base1
                }
                struct _H1 : DependentWritableHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: WritableKeyPath<_H0.Value, _> = \\_H0.Value.i
                }
                return InductiveWritableKeyPath.branch(_H0.self, tail: InductiveWritableKeyPath.leaf(_H1.self))
            }()
            """
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductiveWritable(\\GrandParent.parent1.base1.i)"
        } expansion: {
            """
            {
                struct _H0 : DependentWritableHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: WritableKeyPath<GrandParent, _> = \\GrandParent.parent1
                }
                struct _H1 : DependentWritableHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: WritableKeyPath<_H0.Value, _> = \\_H0.Value.base1
                }
                struct _H2 : DependentWritableHop, @unchecked Sendable {
                    nonisolated(unsafe) static let value: WritableKeyPath<_H1.Value, _> = \\_H1.Value.i
                }
                return InductiveWritableKeyPath.branch(_H0.self, tail: InductiveWritableKeyPath.branch(_H1.self, tail: InductiveWritableKeyPath.leaf(_H2.self)))
            }()
            """
        }
    }

    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            "#inductiveWritable(\\.parent1.base1.i)"
        } diagnostics: {
            """
            #inductiveWritable(\\.parent1.base1.i)
            ╰─ 🛑 #inductive requires an explicit root type, e.g. \\GrandParent.parent1 not \\.parent1
            """
        }
    }
}

// MARK: - RecordingUtilities.recordMode env-var routing

/// Regression guard for bug a303cc77: the `default` branch of `recordMode` used
/// to return `.missing`, which silently records new snapshots in CI when the env
/// var is absent.  After the fix it returns `.never` (CI-safe default).
///
/// These tests exercise `RecordingUtilities.recordMode` by temporarily setting
/// the `MACRO_TESTING_RECORD` environment variable via `setenv`/`unsetenv` and
/// then reading back the computed value.  They do NOT call `assertMacro`; the
/// record-mode logic lives entirely in `RecordingUtilities` and can be tested
/// in isolation.
@Suite("RecordingUtilities.recordMode env-var routing")
struct RecordingUtilitiesRecordModeTests {
    // MARK: Explicit values

    @Test("MACRO_TESTING_RECORD=all → .all")
    func envAll_returnsAll() {
        withEnv("MACRO_TESTING_RECORD", value: "all") {
            #expect(RecordingUtilities.recordMode == .all)
        }
    }

    @Test("MACRO_TESTING_RECORD=ALL → .all (case-insensitive)")
    func envAllUppercase_returnsAll() {
        withEnv("MACRO_TESTING_RECORD", value: "ALL") {
            #expect(RecordingUtilities.recordMode == .all)
        }
    }

    @Test("MACRO_TESTING_RECORD=missing → .missing")
    func envMissing_returnsMissing() {
        withEnv("MACRO_TESTING_RECORD", value: "missing") {
            #expect(RecordingUtilities.recordMode == .missing)
        }
    }

    @Test("MACRO_TESTING_RECORD=never → .never")
    func envNever_returnsNever() {
        withEnv("MACRO_TESTING_RECORD", value: "never") {
            #expect(RecordingUtilities.recordMode == .never)
        }
    }

    // MARK: Default / absent cases

    /// Bug a303cc77: before the fix `default: .missing` would silently record
    /// new snapshots in CI.  After the fix `default: .never` makes a missing
    /// env var a hard test failure rather than silent recording.
    @Test("absent MACRO_TESTING_RECORD → .never (not .missing — CI-safe default)")
    func envAbsent_returnsNever() {
        withoutEnv("MACRO_TESTING_RECORD") {
            #expect(RecordingUtilities.recordMode == .never)
        }
    }

    @Test("unrecognised MACRO_TESTING_RECORD value → .never (CI-safe default)")
    func envUnrecognised_returnsNever() {
        withEnv("MACRO_TESTING_RECORD", value: "bogus") {
            #expect(RecordingUtilities.recordMode == .never)
        }
    }

    // MARK: Helpers

    /// Runs `body` with `key` set to `value` in the process environment,
    /// restoring the previous value (or removing the variable) afterwards.
    private func withEnv(_ key: String, value: String, body: () -> Void) {
        let previous = ProcessInfo.processInfo.environment[key]
        setenv(key, value, 1)
        body()
        if let previous {
            setenv(key, previous, 1)
        } else {
            unsetenv(key)
        }
    }

    /// Runs `body` with `key` absent from the process environment,
    /// restoring the previous value afterwards.
    private func withoutEnv(_ key: String, body: () -> Void) {
        let previous = ProcessInfo.processInfo.environment[key]
        unsetenv(key)
        body()
        if let previous {
            setenv(key, previous, 1)
        }
    }
}
