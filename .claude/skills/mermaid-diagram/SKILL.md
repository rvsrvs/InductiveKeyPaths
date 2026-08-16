---
name: mermaid-diagram
description: This skill should be used when the user asks for a diagram, flowchart, architecture visualization, sequence diagram, or any Mermaid chart to embed in a markdown file.
argument-hint: [diagram description or requirements]
allowed-tools: Bash(*), Read, Write, Edit, Glob, Grep
metadata:
  tier: pack
  pack: knowledge
  invocation: explicit
---

# Mermaid Diagram Generator

Generate Mermaid diagram code, verify it renders, then save or embed.

## Project Notes

Mermaid renders in GitHub-flavored markdown, VS Code, and most markdown editors.
**DocC does not render Mermaid** — diagrams in `.docc` files need a different format (use static images exported from this skill). Use this skill for markdown documents outside DocC: README files, vision/spec documents, anything under `docs/`.

## Constants

- **OUTPUT_DIR** — Default: `figures/` relative to the target document. Override by specifying a path in `$ARGUMENTS`.
- **MAX_ITERATIONS = 3** — Maximum refinement rounds for syntax errors.

## Workflow: EXECUTE ALL STEPS IN ORDER

### Step 0: Pre-flight

```bash
mkdir -p <output-dir>
```

### Step 1: Understand Requirements

Parse: **$ARGUMENTS**

1. Determine the most suitable diagram type — consult `references/diagram-types.md` for the full list and use cases
2. If the content involves math notation (formulas, Greek letters, subscripts), apply rules from `references/math-katex.md`
3. If generating an architecture or academic diagram, apply layout techniques from `references/academic-style.md`
4. Identify all components, connections, and data flow
5. Plan the structure before writing any code

### Step 2: Generate and Save Files

Save two files using a kebab-case name derived from the request:

**`<output-dir>/<name>.mmd`** — raw Mermaid source only (no markdown fences):

```mermaid
flowchart TD
    A[Start] --> B{Decision}
    B -->|Yes| C[Done]
    B -->|No| A
```

**`<output-dir>/<name>.md`** — same code wrapped in a fenced block for preview:

```markdown
# Diagram Title

Brief description.

​```mermaid
flowchart TD
    A[Start] --> B{Decision}
    B -->|Yes| C[Done]
    B -->|No| A
​```
```

Both files must contain **identical** Mermaid code.

### Step 3: Verify Syntax (MANDATORY)

Rendering uses `mmdc`, the Mermaid CLI installed via `brew install mermaid-cli`
(see the CLAUDE.md first-time setup). The `npx` branch is only a fallback when the
brew tool is missing — prefer the installed binary:

```bash
if command -v mmdc &> /dev/null; then
    mmdc -i <output-dir>/<name>.mmd -o <output-dir>/<name>.png -b transparent
    echo "✅ Syntax valid"
else
    npx -y @mermaid-js/mermaid-cli@latest -i <output-dir>/<name>.mmd -o <output-dir>/<name>.png -b transparent
    echo "✅ Syntax valid"
fi
```

If verification fails: read the error, fix both files, retry. Repeat up to MAX_ITERATIONS.

### Step 4: Visual Review and Scoring (MANDATORY)

Read the rendered PNG and score strictly:

**Arrow correctness (CRITICAL — any failure = score ≤ 6):** Verify every arrow points to the correct target.

**Block content (any failure = score ≤ 7):** Verify every node has the correct label and content.

**Completeness:** All requirements present, layout clean and readable, data flow traceable in 5 seconds.

**Score scale:**

- 10: Perfect, publication-ready
- 9: Excellent, minor cosmetic issues only
- 8: Good but noticeable layout/styling issues
- 7: Usable but has clear problems
- ≤ 6: Arrow or block failures — fix required

**Accept only score ≥ 9.** If lower: apply fixes to both `.mmd` and `.md`, re-render, re-score. Loop until accept or MAX_ITERATIONS reached.

### Step 5: Output Summary

```text
✅ Mermaid diagram generated

Files:
  <output-dir>/<name>.mmd  — raw Mermaid source
  <output-dir>/<name>.md   — markdown with embedded diagram
  <output-dir>/<name>.png  — rendered PNG (if mmdc available)

To embed in an existing document, copy the mermaid fenced block from <name>.md.
```

## Code Quality Rules

1. Use semantic node names (`authServer`, `userDB`) — never single letters (`A`, `B`, `C`)
2. Use `<br/>` for line breaks inside node labels — never `\n` (renders as literal text)
3. Quote labels containing special characters or parentheses
4. Prefer clean layout with consistent spacing; avoid crossing arrows

## References

- **`references/diagram-types.md`** — all supported diagram types and their use cases
- **`references/academic-style.md`** — professional style guide; architecture diagram junction layout techniques
- **`references/math-katex.md`** — KaTeX math syntax for formulas, Greek letters, and subscripts in diagrams

---
*Adapted from [wanshuiyin/Auto-claude-code-research-in-sleep](https://github.com/wanshuiyin/Auto-claude-code-research-in-sleep/blob/main/skills/mermaid-diagram/SKILL.md). Restructured for progressive disclosure; `context7` MCP dependency removed; output directory made flexible; DocC note added.*
