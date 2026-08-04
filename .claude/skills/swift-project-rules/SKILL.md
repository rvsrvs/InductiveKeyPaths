---
name: swift-project-rules
description: This skill should be used when a custom Swift AST lint rule in the SwiftProjectRules package needs to be added or modified, or when the existing project-rule set is being audited for correctness or coverage.
---

# Swift Project Rules

Manages the project's custom AST-based lint enforcement — the `SwiftProjectRules` Swift
package at `.claude/skills/swift-project-rules/SwiftProjectRules/`. These rules sit above
the community `swiftlint` layer and enforce project-specific constraints that swiftlint
cannot express (no-Any, no-@escaping, no-untyped-throws, no-DispatchQueue, etc.).

**Running the rules** is a deterministic step handled by `.claude/scripts/run-project-rules.sh`
and the pre-commit gate (`cli-preflight.sh`). This skill covers the judgment-heavy work:
adding new rules and auditing the existing rule set.

---

## Invocation

```text
/swift-project-rules create   # add a new AST lint rule
/swift-project-rules review   # audit existing rules for correctness and coverage
```

---

## Package layout

```text
SwiftProjectRules/
  Package.swift               # depends on swift-syntax
  .lintignore                 # path-substring exclusions with rationale comments
  Sources/SwiftProjectRules/
    LintRule.swift            # LintRule protocol
    LintRunner.swift          # runner: visits files, collects violations
    BaseVisitor.swift         # base SyntaxVisitor helper
    Violation.swift           # Violation type (file, line, col, message)
    AllRules.swift            # canonical rule registry — add new rules here
    main.swift                # CLI entry point
    rules/                   # one file per rule
```

Each rule conforms to `LintRule` and is registered in `AllRules.swift`.

---

## Create — adding a new rule

### Step 1 — Confirm the prohibition is documented

Before writing code, verify the rule has a corresponding prohibition in the coding-standards
prose (`coding-standards → references/swift/`). If only implied, add the prose first.

### Step 2 — Write the rule file

Create `Sources/SwiftProjectRules/rules/No<Thing>Rule.swift`. Pattern from existing rules:

```swift
import SwiftSyntax

struct NoXxxRule: LintRule {
    func violations(
        in tree: SourceFileSyntax,
        file: URL,
        converter: SourceLocationConverter
    ) -> [Violation] {
        let visitor = Visitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }

    private final class Visitor: BaseVisitor {
        override func visit(_ node: SomeNodeType) -> SyntaxVisitorContinueKind {
            violations.append(Violation(
                file: file,
                line: converter.location(for: node.position).line,
                column: converter.location(for: node.position).column,
                message: "Prohibited: <reason>. See coding-standards §X.Y."
            ))
            return .visitChildren
        }
    }
}
```

Prefer specific node types over broad pattern matching. Browse existing rules for the
right `visit(_:)` overload.

### Step 3 — Register in AllRules.swift

Add a runner entry:

```swift
{ NoXxxRule().violations(in: $0, file: $1, converter: $2) },
```

### Step 4 — Verify the rule fires

Test against a synthetic violating file and a known-clean file:

```bash
RULES="$(git rev-parse --show-toplevel)/.claude/skills/swift-project-rules/SwiftProjectRules"

# Must exit nonzero (violation detected):
swift run --package-path "$RULES" SwiftProjectRules /tmp/violating-snippet.swift

# Must exit zero (no violations):
swift run --package-path "$RULES" SwiftProjectRules /tmp/clean-snippet.swift
```

### Step 5 — Update .lintignore if needed

If any existing source files use the prohibited pattern for a principled, Vision.md-endorsed
reason, add an exclusion to `.lintignore` with a comment citing the rationale document and
section.

---

## Review — auditing the existing rule set

### Step 1 — Run against the full source tree

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/run-project-rules.sh" \
  $(git -C "$(git rev-parse --show-toplevel)" ls-files 'Sources/**/*.swift')
```

### Step 2 — Check each rule for correctness

For each rule file in `rules/`:

| Check | What to verify |
|---|---|
| Fires on the intended pattern | The visitor overrides the right `SyntaxVisitor` method |
| Does not fire on valid look-alikes | Common false-positive forms are excluded or handled |
| Message cites the standard | The violation message references the coding-standards document or section |
| .lintignore exclusions are principled | Every production exclusion has a rationale comment |

### Step 3 — Coverage gap check

Cross-reference each prohibition in `coding-standards → references/swift/core/` against the
rules registered in `AllRules.swift`. Prohibitions that could be expressed as an AST rule
but are not yet encoded are **Should add** gaps.

---

## Integration points

| File | Role |
|---|---|
| `.claude/scripts/run-project-rules.sh` | Runs the package on explicit or staged Swift files |
| `.claude/scripts/cli-preflight.sh` | Invokes `run-project-rules.sh` as part of the pre-commit gate |
| `.claude/skills/code-review/references/agent-brief.md` | Runs the linter as Step 1 before LLM review |
| `.claude/skills/phase-implement/SKILL.md` | Runs the linter per-file during implementation |
