# Learnings

Action-oriented one-liners captured with `/learning-capture`. Read this at the
start of implementation work. When a lesson recurs it is escalated to a hard
rule in CLAUDE.md and pruned from here — this file stays small on purpose.

Format: `- YYYY-MM-DD [tag] lesson`

## Lessons

- 2026-07-25 [tooling] Markdown closing code fences must be bare with NO info string; a closing fence labeled like text is parsed as a new OPENING fence and swallows the following headings, breaking their in-page anchors (root cause of MD051 failures).
- 2026-07-25 [tooling] Always give OPENING code fences a language (MD040): use text for ASCII diagrams, decision trees, and plain console output; bash/swift for code.
- 2026-07-25 [tooling] In-page TOC anchors for numbered headings need the number prefix: "## 5.2. Title" slugifies to #52-title, not #title; prefer splitting large docs into file-linked sections over fragile in-page anchor TOCs.
- 2026-07-25 [tooling] Author markdown with blank lines around lists (MD032), headings (MD022), and fenced blocks (MD031), plus 2-space nested-list indentation (MD007), to avoid mass lint churn.
- 2026-07-25 [tooling] markdownlint-cli2 summary "Summary: 0 issues in 0 files" means CLEAN, not skipped: it counts files-that-had-issues, and the "Linting: N files" line above is the true linted count (0 only when a file is actually ignored). A worktree file linted from within its worktree is NOT hit by the config's ".worktrees/**" ignore (its path starts .claude/..., not .worktrees/...), so the gate lints correctly in worktrees — there is no worktree false pass. (Corrects an earlier misreading.)
- 2026-07-25 [design] A @GADT recursive slot needs at least one index (Inductive<Value>); Inductive<> is unspellable, so a monomorphic recursive ADT cannot be written — the family must be generic. See GADTImplementationNotes.md §11.1
- 2026-07-25 [design] A @GADT base case must carry the family's type parameters; a nullary case (e.g. case empty in Signature<Element>) generates a non-generic struct that cannot conform to the generated Induction. See GADTImplementationNotes.md §11.2
- 2026-07-26 [tooling] Do not wrap Bash calls in 'cd "$(git rev-parse --show-toplevel)" && ...'; the tool's working dir persists across calls, and the cd-compound plus $(...) interpolation defeats permission allow-rules (which prefix-match the literal command), causing prompt storms. Run bare commands (git/gh/bash) so rules like Bash(git commit*) match.
- 2026-07-26 [design] Overloading a @freestanding(expression) macro name defeats Swift type-directed re-expansion: the front-end type-checks each call at the macro's DECLARED return type instead of expanding-then-inlining the concrete result, so a macro declared -> any P stops satisfying some P / generic params (#ProtocolTypeNonConformance); give a variant term-former a DISTINCT macro name (e.g. #inductiveWritable), not a labeled overload of an existing one.
- 2026-07-27 [tooling] Under set -o pipefail, a command substitution whose pipeline ends in grep (e.g. git tag | grep ... | sort -V | tail -1) aborts the script via set -e when grep matches nothing, making any following empty-value fallback unreachable; append '|| true' to the substitution so the empty result reaches the fallback.
- 2026-07-27 [design] A compile-gate that tests a type shape in ISOLATION does not prove backward compatibility: the same type embedded in an existing Copyable aggregate (a shipping enum case payload) forces the whole aggregate ~Copyable and breaks it. Gate the shape AS USED (inside its real embedding), not standalone.
- 2026-07-27 [design] The @GADT `.borrowed` witness mode ALREADY emits `~Copyable` case structs + `~Copyable & ~Escapable` borrowed read/write witnesses; a non-copyable sibling of a shipping `.none` optic family is produced by reapplying `.borrowed` to that family's Signature — NO new generator mode/`noncopyable:` argument is needed. The only cost: a fresh `~Copyable & ~Escapable` operations marker per sibling, because the shipping `operations:` protocol (e.g. KeyPathOperations) refines Hashable/Equatable/Sendable and so pins itself to Copyable and cannot be reused. Reach the variant by naming the sibling namespace's Leaf/Branch directly, not via `#inductive` (its `any …Element` existential return type requires Copyable).
