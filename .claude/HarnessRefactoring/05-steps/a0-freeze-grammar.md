# A0 · Freeze the primitive set and the expression grammar

*Track A, step 0. New — see [SR-B10](../audit/07-second-review.md#b10--step-0-writes-a-spec-in-a-grammar-that-52-says-is-not-frozen).*
Up: [Steps](README.md) · [Map](../README.md)

**Why this is first.** [A1](a1-pilot-eviction.md) writes a spec, and the `when` and `${…}` strings in
[§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec) are written in a grammar that
[Rec H](../03-recommendations/H-spec-format-and-grammar.md) describes in prose and promises as "roughly
25 productions" — the numbered list does not exist yet. Either you write it now or A1's spec gets
rewritten later. The primitive table is already AST-derived and settled
([§5.1](../04-decisions.md#51-settled)); this is a read-through plus one writing task, not research.

**Precondition** — none.

**Action**

1. Read [Rec A's primitive table](../03-recommendations/A-workflows-orchestrate.md#the-primitive-set)
   once. Confirm the three judgements it already makes: `complete` does not exist, the terminal form
   is one top-level `return`, `fragment` keeps exactly one survivor (`stopWithTriage`).
2. In [Rec H](../03-recommendations/H-spec-format-and-grammar.md), replace the prose grammar with a
   **numbered, closed production list** — roughly 25 productions. Enumerate the permitted operators
   explicitly (`== != < > <= >= && || ! + - * / ?:` and field access), so adding one is a deliberate
   edit rather than something that quietly starts working.
3. Write down what is deliberately excluded and why, in the same file. That list is the artifact that
   stops the GitHub Actions failure mode Rec H warns about.
4. Confirm the two lexical rules already recorded there: step ids and arg names match
   `[A-Za-z_][A-Za-z0-9_]*` (no hyphens — `-` is subtraction), and every `${…}` value is quoted.
   Fix [§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec) if it disagrees.
5. Add a row "Expression grammar — frozen (production list in Rec H)" to
   [§5.1 Settled](../04-decisions.md#51-settled).

**Done when**

```bash
cd "$REPO/.claude/HarnessRefactoring"
# the grammar is a numbered, closed list under a heading of its own — Rec H has no such heading today
grep -q '^## Productions' 03-recommendations/H-spec-format-and-grammar.md
awk '/^## Productions/{f=1;next} /^## /{f=0} f' 03-recommendations/H-spec-format-and-grammar.md | grep -cE '^ *[0-9]+\.' # ≥ 20
grep -q '^## Excluded' 03-recommendations/H-spec-format-and-grammar.md
grep -q 'Expression grammar' 04-decisions.md
```

**Back out by** — `git revert`; nothing outside this package changed.

**Size** — half a day.

---

**Reads:** [Rec A](../03-recommendations/A-workflows-orchestrate.md) ·
[Rec H](../03-recommendations/H-spec-format-and-grammar.md)
