# Context Engineering

## Purpose

`18-ContextEngineering.md` is the canonical vocabulary for **rightsizing** this project's
standing context — CLAUDE.md, the `coding-standards` references, skill bodies, and plan
templates. It sharpens the CLAUDE.md Repeatable-process principle in a second direction from
`17-WorkflowRouteDiscipline.md`: where `17` governs *where deterministic branching lives*, `18`
governs *how much standing instruction a newer model actually needs*, so every skill and later
plan phase links here rather than restating the rule.

The through-line is one claim, bounded by one guardrail:

> Newer models are over-constrained; unhobble them by trusting judgment where judgment is safe,
> and by making interfaces expressive rather than exhaustively documented — **but never soften a
> load-bearing invariant**.

The terms are derived from Anthropic's *"The new rules of context engineering for Claude
5-generation models"* (claude.com/blog); the transferable claims are ingested as a wiki
provenance note (Plan 3.4 Phase 0) and filed as a git-bug, mirroring `17`'s external-source
handling. The recommendations transfer; the project's non-negotiable correctness invariants
bound them.

## Table of Contents

- 18.1. [Load-Bearing Rule](#181-load-bearing-rule)
- 18.2. [Soften-To-Principle](#182-soften-to-principle)
- 18.3. [Delete-As-Obvious](#183-delete-as-obvious)
- 18.4. [Rightsizing / 80%-Cut](#184-rightsizing--80-cut)
- 18.5. [Rich Reference](#185-rich-reference)
- 18.6. [Interface-Over-Examples](#186-interface-over-examples)
- 18.7. [Protected-Invariants Allowlist](#187-protected-invariants-allowlist)
- 18.8. [Related Documents](#188-related-documents)

---

## 18.1. Load-Bearing Rule

A **load-bearing rule** is a standing instruction whose removal or softening would break
correctness, safety, or reproducibility — the model would produce a materially worse or unsafe
result without it. Load-bearing rules are kept verbatim; they are never candidates for
softening or deletion. The 3-way rule taxonomy (used by the `context-review` rule-classification
audit) classifies every standing rule as exactly one of load-bearing, `soften-to-principle`, or
`delete-as-obvious`.

Example: *"`Package.swift` treats warnings as errors; fix all before marking a phase complete."*
This is load-bearing — the build fails without compliance, so the rule reproduces a hard gate,
not a stylistic preference.

## 18.2. Soften-To-Principle

A **soften-to-principle** rule is a prescriptive rule that a newer model would follow more
reliably if it were stated as a *principle* rather than an exhaustive prohibition. The rule is
not wrong; it is over-specified, spending standing-context tokens enumerating cases a principle
would cover. Softening replaces the enumeration with the underlying intent.

Example: a long list of "do not name a variable `tmp`, `data`, `foo`, …" softens to the
principle *"write code that reads like the surrounding code; names describe intent."* The
classification is advisory — a human decides whether to apply it.

## 18.3. Delete-As-Obvious

A **delete-as-obvious** rule is a standing instruction the model would follow without being
told — it restates default good behavior and earns no tokens. Deleting it shrinks standing
context with no behavioral change.

Example: *"Write valid syntax."* or *"Do not introduce compiler errors."* — a newer model does
this by default, so the instruction is pure overhead. As with softening, the classification is
advisory; a human applies the cut.

## 18.4. Rightsizing / 80%-Cut

**Rightsizing** is the process of estimating, per removable item, the standing-context cost it
carries and proposing a ranked cut list — the `/doctor` analog for context, run inside
`context-review`. The **80%-cut** is a stress-test framing (from the paper's headline result:
80% of Claude Code's system prompt removed with no regression): *"if forced to cut 80% of
standing context, what goes first?"* It forces a ranking, surfacing the lowest-value
instructions first.

Size estimates are produced by a bash script (`context-review/scripts/context-size.sh`,
Repeatable-process principle) as **advisory wc-based estimates** — line counts plus a rough
token estimate (chars ÷ 4). They are labeled estimates, quoted by the verdict, and never a
blocking gate.

## 18.5. Rich Reference

A **rich reference** is an executable acceptance criterion — a `law-verify` property, a snapshot
suite, or a `Vision.md` example function — cited in place of prose that merely restates a
testable property. It is an unusually strong fit for a project whose whole thesis is "specs
expressed in Swift's type system": the type-checker and the test suite *are* the specification,
so re-narrating them in prose duplicates a maintained artifact.

The convention is **advisory** (Plan 3.4 D4): prefer a rich reference *where a testable property
exists*; prose stays valid where no executable form fits. A plan phase whose acceptance criterion
is "the round-trip law holds" cites the `law-verify` case rather than restating the law in words.

## 18.6. Interface-Over-Examples

**Interface-over-examples** is the preference for an expressive, self-documenting interface —
enumerated cases, precise field and parameter names, structural type hints, a WHEN-only skill
`description:` — over embedded usage examples that must be maintained in lockstep with the code.
The principle applies to skill authoring (a clear `description:` and parameter naming beats an
example block) and to library-API design (self-guiding public signatures and macro-generated
interfaces reduce the need for usage examples in doc comments).

It is a **preference signal, not a ban** (Plan 3.4 D5): an example that conveys non-redundant
structure earns its tokens and is kept. `skill-review` flags only example blocks a clearer
interface or description would replace.

## 18.7. Protected-Invariants Allowlist

The whole risk of "trust judgment" is that a model relaxes a rule that was load-bearing. The
**protected-invariants allowlist** enumerates the rules that may *only* ever be classified
`load-bearing` — proposing `soften-to-principle` or `delete-as-obvious` for any of them is itself
a Must-fix finding against the audit:

```markdown
Protected invariants (never "soften"/"delete"): zero-warnings mandate;
Package.swift-dependency-approval; session/worktree branch discipline + worktree→branch table;
worktree path discipline; Evolution.md migration hard-errors; bash-only scripting mandate.
```

These are correctness-, safety-, and reproducibility-critical: each maps to a hard gate (a
failing build, a blocked merge, an unrunnable script, a broken migration) rather than a stylistic
preference. The `context-review` rule-classification agent embeds this list so it needs no
separate read.

## 18.8. Related Documents

- `references/workflow/01-WorkflowRouteDiscipline.md` — the sibling rightsizing/discipline reference:
  where `18` governs *how much* standing instruction is needed, `17` governs *where*
  deterministic branching lives (route functions vs. agents). Both are derived from external
  sources and sharpen the same Repeatable-process principle.
- `references/context/02-VerificationLoops.md` — where a verification loop *fires* (standalone / embedded
  / chained / PR-wide). Its verification-trigger finding mirrors `18`'s advisory-signal shape
  (reported, never blocking), and it extends the same escalation ladder `18`'s rightsizing bounds.
- `references/bash/01-ScriptDevelopment.md` — script organization and the bash-only mechanism-scripting
  mandate (a protected invariant, §18.7).
- `CLAUDE.md` → Repeatable-process principle — the one-line pointer this reference expands.
