# Appendices

## Appendix A: Tracking violations

Do **not** keep a stale file-by-file violation list in this skill. Live constraints live in:

- `Evolution.md` — plan-to-plan hard errors
- Root `.swiftlint.yml` / `Tests/.swiftlint.yml` — mechanical lint
- Open git-bugs for multi-phase remediations

When a standards exception is temporary, file a git-bug and cite it at the call site (see
`01-ExceptionProcess.md`).

## Appendix B: Macro / syntax target layout (InductiveKeyPath)

| Target | Role |
|---|---|
| `OpticsMacros` | Macro implementations (compile-time only; Embedded exemptions apply) |
| `InductiveKeyPathSyntax` | Shared SwiftSyntax helpers for lens-side macros |
| `InductiveCasePathSyntax` | SwiftSyntax helpers for case-path macros (depends on `InductiveKeyPathSyntax`) |
| `InductiveKeyPath`, algebras, examples | Runtime / product code — **must** obey Embedded-oriented rules |

Place SwiftSyntax extensions in the syntax targets, not in `OpticsMacros`.

## Appendix C: Historical note

Earlier drafts of these standards used foreign product and target names. Those names are
**removed**. Apply rules only to InductiveKeyPath package targets and paths under this repo.
