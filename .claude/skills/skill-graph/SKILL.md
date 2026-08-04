---
name: skill-graph
description: This skill should be used when the user wants to visualize skill dependencies, see how skills invoke each other, or understand which skills call which.
argument-hint: "[--focus SKILL] [--output PATH]"
allowed-tools: [Bash, Read, Write, Edit]
---

# Skill Graph

Scans all project skills, discovers invocation relationships by grepping skill files, then
generates and renders a Mermaid flowchart of the complete skill dependency graph.

Does **not** score skill quality. Vocabulary for skill quality (owned elsewhere):

- **Four quality dimensions** (trade-offs) — discoverability, usability, token efficiency,
  improvability — `skill-creator`
- **Enforceable rules** — structure, SDO, body style, body content, interface over examples,
  resources, workflow shape, complexity, verification-trigger — `skill-review`

## Invocation

```text
/skill-graph                              # full graph
/skill-graph --focus plan-implement       # subgraph reachable from one skill
/skill-graph --output path/to/output.md  # override default output path
```

**Local focus graph (skill-review post-step / single-skill refresh):** do not reimplement
Steps 2–6 in ad-hoc bash — run the script:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-graph/scripts/generate-focus-graph.sh" <SKILL>
# writes .claude/skills/<SKILL>/assets/graph.{mmd,md,png}; prints FOCUS/NODES/EDGES/CURRENT
```

Staleness only: `scripts/graph-stale.sh <SKILL>` → `MISSING` | `STALE:…` | `CURRENT`.

## Parse Arguments

Extract from `$ARGUMENTS`:

- `--focus SKILL` — if provided, only include SKILL and all skills it transitively invokes.
  For the **default local path** (`.claude/skills/<SKILL>/graph.md`), prefer
  `scripts/generate-focus-graph.sh` over re-walking Steps 2–6 by hand.
- `--output PATH` — output path (default: `.claude/skills/skill-graph/references/skill-graph.md`)

---

## Step 0: Locate the repo root

```bash
REPO=$(git rev-parse --show-toplevel)
SKILLS_DIR="$REPO/.claude/skills"
```

---

## Step 1: Collect all skill names

```bash
ls "$SKILLS_DIR"
```

Save the list as `ALL_SKILLS`.

---

## Step 2: Discover invocation edges

Run the discovery script. It prints one edge per line in the form `SOURCE --> TARGET`:

```bash
bash "$REPO/.claude/skills/skill-graph/scripts/find-edges.sh"
```

The script greps each skill's `SKILL.md` for references to every other skill name.
It detects patterns: `/skill-name`, `` `skill-name` skill ``, `Invoke the \`skill-name\``.

Read the output carefully — some skills share name substrings (e.g. `plan-implement` and
`phase-implement` both contain "implement"). Verify each edge makes sense in context before
including it.

---

## Step 3: Filter to focus subgraph (when --focus is given)

Skip this step for a full graph. When `--focus SKILL` was specified:

1. Start with `reachable = {SKILL}` and `queue = [SKILL]`.
2. While the queue is non-empty: pop the front item, find all edges where it is the
   source, add each target to `reachable` (and the queue if not already seen).
3. Repeat until the queue is empty.
4. Discard every edge where the source is not in `reachable`.
5. Discard every skill not in `reachable` from the node list.

The resulting edge set is the transitive closure of invocations reachable from SKILL.

---

## Step 4: Apply category groupings and generate Mermaid code

Read `references/categories.md` for the canonical category → skill mapping.

Skills added since the reference was written should be assigned to the closest existing
category based on their description frontmatter. Do not create new categories.

**Full graph** — produce a `flowchart LR` with one `subgraph` block per category.

**Focused graph** (--focus given) — produce a `flowchart LR` with **no subgraphs**.
Flat layout is cleaner for small node sets. The focal skill node gets a thick border
to make it visually prominent: add `stroke-width:3px` to its inline style.

Both layouts:

- Node IDs: exact skill directory name (kebab-case)
- Node labels: title-cased with spaces (e.g. `plan-implement` → `Plan Implement`)
- Invocation edges: solid arrows (`-->`) with no label
- "reads-from" edges: dashed arrows (`-.->`) labelled `reads`

Apply `classDef` styles to distinguish categories visually:

```mermaid
classDef plan    fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
classDef phase   fill:#dcfce7,stroke:#22c55e,color:#14532d
classDef gitpr   fill:#fef9c3,stroke:#eab308,color:#713f12
classDef review  fill:#fce7f3,stroke:#ec4899,color:#831843
classDef orch    fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
classDef util    fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
```

Assign each node its class with `:::classname` syntax.

---

## Step 5: Save output files

Determine the output path:

- If `--output` was given, use that path.
- Otherwise, `.claude/skills/skill-graph/references/skill-graph.md` relative to the repo root.

The three output files for the default path are `references/skill-graph.md` (human-readable),
`references/skill-graph.mmd` (raw Mermaid source), and `references/skill-graph.png` (rendered PNG).

When invoked from `skill-review` for a local skill graph, `--output` will be
`.claude/skills/SKILL/graph.md`. Derive `.mmd` and `.png` from that stem.

Derive the `.mmd` path by replacing the `.md` extension with `.mmd`.

Create the directory if needed:

```bash
mkdir -p "$(dirname <output-path>)"
```

Write two files:

**`<name>.mmd`** — raw Mermaid source only (no fences).

**`<name>.md`** — human-readable document. Format depends on the output path:

- **Full graph** (`references/skill-graph.md`): title, one-line description, fenced Mermaid block:

  ```markdown
  # Skill Invocation Graph

  Dependencies and invocation relationships among all project skills.

  ​```mermaid
  flowchart LR
      ...
  ​```
  ```

- **Focus graph** (`.claude/skills/<SKILL>/assets/graph.md`, written by `generate-focus-graph.sh`):
  title, PNG embed, and attribution:

  ```markdown
  # Skill Invocation Graph — <SKILL>

  ![Invocation graph](graph.png)

  *Generated by `refresh-graph.sh`. Source: `graph.mmd`.*
  ```

---

## Step 6: Render and verify (MANDATORY)

Rendering uses `mmdc`, the Mermaid CLI installed via `brew install mermaid-cli`
(see the CLAUDE.md first-time setup). The `npx` branch is only a fallback for a
machine where the brew tool is missing — prefer the installed binary:

```bash
if command -v mmdc &> /dev/null; then
    mmdc -i <name>.mmd -o <name>.png -b transparent
else
    npx -y @mermaid-js/mermaid-cli@latest -i <name>.mmd -o <name>.png -b transparent
fi
```

If rendering fails (syntax error): fix the `.mmd` and `.md` files and retry. Repeat up to
3 times. Report any unfixed errors.

If rendering succeeds: read the PNG and verify:

- Every skill in the node set appears exactly once (no duplicates, no omissions)
- Arrows point in the correct direction (caller → callee)
- Full graph: subgraph labels match the category names from `references/categories.md`
- Focused graph: focal skill node is visually prominent (thick border)

Score on a 10-point scale (10 = perfect, 9 = excellent, ≤ 6 = arrow failures). Accept only ≥ 9. If lower, fix
and re-render.

---

## Step 7: Report

```text
✅ Skill graph generated

Skills:   <N> nodes
Edges:    <M> invocation relationships
Focus:    <SKILL or "all">

Files:
  <name>.mmd  — raw Mermaid source
  <name>.md   — markdown with embedded diagram
  <name>.png  — rendered PNG

To embed the full graph in a document, copy the fenced Mermaid block from <name>.md. For a focus graph, the <name>.md already embeds the PNG (`![Invocation graph](graph.png)`) — copy that line directly.
```
