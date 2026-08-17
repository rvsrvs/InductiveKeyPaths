# B1 · Break the nine cross-pack edges

*Track B, step 1. Was the first half of sequence step 1; the `cc-harness exec` half became
[B0](b0-harness-exec.md).* Up: [Steps](README.md) · [Map](../README.md)

[Rec B's target graph](../03-recommendations/B-pack-repos.md#the-target-graph) is a **target**, not a
description. [F9](../02-findings/09-not-a-dag.md) records nine cross-pack edges, three cycles, and
`core` calling out to two packs above it. Nothing below is safe until the graph is actually true.

**Precondition** — [B0](b0-harness-exec.md), because the fix for six of the nine edges is
`cc-harness exec`.

**Action**

1. **The two inverted edges — move the scripts into `core`.** `check-portability.sh`,
   `decision-signals.sh`, `skill-signals.sh` move from `skills/skill-review/scripts/` (i.e. `meta`)
   into `core/scripts/` — which, before extraction, **means `.claude/scripts/`**: that directory *is*
   `core/scripts/` in the working tree ([§9.6](../09-target-state.md#96-scripts--the-derived-assignment)),
   and `cc-harness exec` arm 2 already searches it. This single move kills `core → meta` twice over and
   is why [F3](../02-findings/03-portability-classifier.md) also asks for it.
2. **`core → plan-archive`.** Either move `plan-index.sh` into `core`, or make `script-review` call
   `cc-harness exec plan-index.sh` only when `plan-lifecycle` is installed. Prefer the second: it keeps
   `core` free of methodology.
3. **The remaining six** are legitimate upward or sibling calls, of three kinds, each with its own
   rewrite:
   - *executable* (`vcs → meta`: `git-commit` → `skill-signals.sh`; `knowledge → vcs`:
     `wiki-ingest` → `markdown-gate.sh`) → `cc-harness exec <script>`;
   - *reference doc* (`meta → swift`: `workflow-review` → `coding-standards/references/workflow/…`)
     → `cc-harness exec resolve-coding-standard.sh <name>`, the resolver the `standards` pack ships
     ([Rec E](../03-recommendations/E-harness-cli.md));
   - *prose* ("see skill X" — `session-audit` → `issue-create`, `plan-review` → `skill-review`,
     `phase-implement` ↔ `swift-project-rules`, `code-review` → `issue-create`) → the qualified name
     `<pack>:<skill>` in [B3](b3-frontmatter-axes.md)'s sweep. Nothing to execute; the edge stays,
     legitimately, as a name.
4. **Reissue the dual-dispatch template** in `.grok/workflows/README.md`, adopted by 10 skills:
   `HARNESS=$(cc-harness exec detect-agent-harness --print)`.
5. **Fix the one dangling reference** — `skill-creator/SKILL.md` points at
   `.claude/skills/skill-name`, which does not exist ([C6](../audit/03-corrected-facts.md#c6--one-dead-reference-and-one-false-alarm-i-raised)).
6. **Rewrite the two `xcode-build-expert` prose cross-references** (`swift-macro-expert:33`,
   `swift-syntax-expert:30`) to point at the MCP path, or
   [B6](b6-doctor-and-split.md)'s dangling-reference sweep produces two permanent false positives.

**Done when**

```bash
# the edge enumerator from §2 returns no edge whose source pack is 'core'
cd .claude/skills
for f in */SKILL.md; do src="${f%/SKILL.md}"
  grep -ohE '\.claude/skills/[a-z0-9-]+' "$f" | sed 's|.*/||' | sort -u \
    | while read t; do [ "$t" != "$src" ] && echo "$src -> $t"; done
done | sort -u > /tmp/edges.txt
grep -E '^(script-review|script-extract|verify|scout|for-each|parallel-agents|bash-length|route-verify) ->' /tmp/edges.txt
# expect: no output
```

**Back out by** — `git revert`. The scripts moved inside one repo; no history was rewritten.

**Size** — 1–2 days.

---

**Reads:** [F9](../02-findings/09-not-a-dag.md) ·
[H2 — the full edge list](../audit/02-design-holes.md#h2--the-pack-decomposition-is-not-a-dag-blocker) ·
[F3](../02-findings/03-portability-classifier.md)
