# A3 · Write the emitters

*Track A, step 3. New — the plan's central thesis previously had no step. See
[SR-B3](../audit/07-second-review.md#b3--no-emitter-appears-anywhere-in-the-sequence-largest-incompleteness).*
Up: [Steps](README.md) · [Map](../README.md)

**Why this exists.** [§5.1](../04-decisions.md#51-settled) settles "spec origin: **authored** — JS
*and* Rhai both generated". [Rec G](../03-recommendations/G-repo-and-marketplace-topology.md)'s tree
has `emitters/claude.sh` and `emitters/grok.sh`. The old fifteen steps built neither, and
[A1](a1-pilot-eviction.md) re-ports the Rhai *by hand* — the exact practice
[F2](../02-findings/02-divergent-hand-ports.md) exists to end. Without this step the refactor
reorganises the defect instead of fixing it.

**The design is [Rec J](../03-recommendations/J-emitter-implementation.md)** — read it before
starting; it fixes the language, the shape, the test strategy and what "degradation" means.

**Precondition** — [A2](a2-schema-and-gate.md): the schema exists, so the emitter parses a validated
tree rather than defending itself.

**Action**

1. Finish the `WorkflowSpec` library [A2](a2-schema-and-gate.md) started at `.claude/WorkflowSpec/`
   — parse, validate, grammar check, resolve step ids
   ([Rec J](../03-recommendations/J-emitter-implementation.md#the-language-is-swift)). The same
   library becomes QuillCode's spec runner, so this is not emitter-only code.
2. Extend the `workflow-emit` executable with `--host claude|grok`.
3. Write `.claude/emitters/claude.sh`; make it reproduce [A1](a1-pilot-eviction.md)'s hand-cut JS.
   The wrapper locates the binary at `$(dirname "$0")/../WorkflowSpec/.build/release/workflow-emit`
   and runs `swift build -c release --package-path …` if it is missing or older than the sources.
4. Write `.claude/emitters/grok.sh`; make it reproduce A1's hand-ported Rhai, including the
   `pipeline → sequential` degradation note in the generated header.
5. Golden-file both: `.claude/WorkflowSpec/Tests/golden/issue-compliance-check.{js,rhai}`.

**Done when**

```bash
cd "$REPO/.claude"
bash emitters/claude.sh workflows/issue-compliance-check.workflow.yaml \
  | diff - WorkflowSpec/Tests/golden/issue-compliance-check.js      # empty
bash emitters/grok.sh   workflows/issue-compliance-check.workflow.yaml \
  | diff - WorkflowSpec/Tests/golden/issue-compliance-check.rhai    # empty
swift test --package-path WorkflowSpec                              # goldens + unit tests pass
```

And the real acceptance test: regenerate A1's two dialects from the spec, and the workflow still
behaves identically on a live bug.

**Back out by** — the emitters are new files with no callers until [A4](a4-migrate-workflows.md).
Delete them.

**Size** — 3–5 days. This is the largest single piece of new code in either track.

---

**Reads:** [Rec J — emitter implementation](../03-recommendations/J-emitter-implementation.md) ·
[Rec A, Move 2](../03-recommendations/A-workflows-orchestrate.md) ·
[Rec H](../03-recommendations/H-spec-format-and-grammar.md)
**Joins track B at** [B9](b9-extract-knowledge.md) — `wiki-audit` must emit before `knowledge` extracts.
