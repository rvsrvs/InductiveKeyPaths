# `swift/testing/` — Swift testing standards

Standards for `.swift` test code: the Swift Testing framework requirements, CustomDump
assertion rules, transitive dependency linking, and — co-located here (D8) — macro-testing and
snapshot-recording configuration.

Consult this subtree when editing `.swift` tests. The macro-testing files apply only to macro
targets; the capability-detection step in `SKILL.md` routes to them when macro targets are
declared.

## Contents

| # | File | Covers |
|---|---|---|
| 01 | [`01-General.md`](01-General.md) | Swift Testing framework requirements, `#expect`/`#require`, parameterized tests, `@Suite`, CustomDump assertions, and test-target transitive dependencies |
| 02 | [`02-MacroTesting.md`](02-MacroTesting.md) | Macro test coverage: happy-path, type-parameter, input-validation, and diagnostic-message testing; routes to the nested recording standards |

The nested [`02-MacroTesting/`](02-MacroTesting) subtree carries the snapshot-recording
standards, co-located with the macro-testing rules:

| # | File | Covers |
|---|---|---|
| 10 | [`02-MacroTesting/10-Recording.md`](02-MacroTesting/10-Recording.md) | Recording configuration, modes, the mandatory re-recording procedure, and inline-snapshot content rules |

Files are numbered locally from `01` inside this subtree.
