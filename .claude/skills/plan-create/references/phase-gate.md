# Standard Phase Gate Checklist

Copy these items verbatim at the end of every phase checklist that writes Swift code.
Phases that only touch markdown/docs omit the first two items but keep the rest.

```markdown
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed
```

Phases that touch **only bash scripts** (no Swift, no markdown) omit categories 1–2 but must include 3–5, substituting `/script-review` for `/code-review` at category 5.

Phases that touch **only JS workflow files** (`.claude/workflows/*.js`, no Swift, no bash) omit categories 1–4 entirely and substitute the following for category 5:

```markdown
- [ ] `node --check` passes on every changed `.js` file (via `.claude/scripts/js-syntax-gate.sh`)
- [ ] `/script-review` (or `/workflow-review` if a full workflow review is warranted) run; violations fixed
```

The bespoke workflow dialect (top-level `return`/`await`, harness-injected globals) is not parseable by standard JS linters; `node --check` is the only valid syntax gate. See the `workflow-js-testing` memory entry for rationale.

## Notes

**`XcodeRefreshCodeIssuesInFile` + `BuildProject`** are both required:

- `XcodeRefreshCodeIssuesInFile` is fast but incomplete (type errors, missing imports)
- `BuildProject` is slow but authoritative (linking, warnings-as-errors, all targets)

**`-warnings-as-errors`** is on for all targets in `Package.swift`. A warning IS a build failure.
Do not use `nonisolated(unsafe)` or `@unchecked Sendable` to suppress warnings unless the plan explicitly calls for it and documents why.

**`swiftformat .`** rewrites files in place. Stage any reformatted files as part of this phase's commit — do not let formatting diffs bleed into the next phase.

**`swiftlint`** must report zero violations. Fix all violations before marking the phase complete; do not `// swiftlint:disable` unless the rule genuinely does not apply and the suppression is documented.

**`code-review` skill** checks migration constraints (`no deinit`, `no weak self in stored closures`, `no inheritance`) in addition to invoking `coding-standards`.
