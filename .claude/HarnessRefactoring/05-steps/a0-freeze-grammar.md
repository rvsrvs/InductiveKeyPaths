# A0 · Freeze the primitive set and the expression grammar

*Track A, step 0. New — see [SR-B10](../audit/07-second-review.md#b10--step-0-writes-a-spec-in-a-grammar-that-52-says-is-not-frozen).*
Up: [Steps](README.md) · [Map](../README.md)

**Why this is first.** [A1](a1-pilot-eviction.md) writes a spec, and the `when` and `${…}` strings in
[§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec) are exactly what
[§5.2 open #1](../04-decisions.md#52-open) says is not yet frozen. Either you freeze it now or A1's
spec gets rewritten later. The table is already AST-derived; this is a read-through, not research.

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
4. Move [§5.2 open #1](../04-decisions.md#52-open) into [§5.1 Settled](../04-decisions.md#51-settled).

**Done when**

```bash
# the grammar is a closed list, not prose
grep -c '^| ' 03-recommendations/H-spec-format-and-grammar.md   # an enumerated operator table exists
grep -c 'Primitive set' 04-decisions.md                         # the row has left §5.2
```

**Back out by** — `git revert`; nothing outside this package changed.

**Size** — half a day.

---

**Reads:** [Rec A](../03-recommendations/A-workflows-orchestrate.md) ·
[Rec H](../03-recommendations/H-spec-format-and-grammar.md)
