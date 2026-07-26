# Mermaid Diagram Types Reference

Load this file when selecting a diagram type in Step 1.

## Type Selection Guide

| Type | Best Use Cases |
|------|---------------|
| Flowchart | Processes, decisions, step sequences, algorithm flow |
| Sequence Diagram | API interactions, message passing, protocol handshakes |
| Class Diagram | Type hierarchies, protocol conformances, associations |
| State Diagram | State machines, lifecycle transitions, mode switches |
| ER Diagram | Data model relationships, schema design |
| Gantt Chart | Project timelines, phase planning |
| Pie Chart | Proportions, distributions, coverage breakdowns |
| Mindmap | Concept hierarchies, knowledge graphs, feature trees |
| Timeline | Historical events, version milestones |
| Git Graph | Branch strategies, merge histories |
| Quadrant Chart | Priority matrices, four-quadrant analysis |
| Requirement Diagram | Requirements traceability |
| C4 Diagram | System architecture (C4 model: context, container, component) |
| Sankey Diagram | Flow volumes, data conversions, resource allocation |
| XY Chart | Line charts, bar charts, trend visualization |
| Block Diagram | System components, module boundaries |
| Packet Diagram | Network protocols, data structure layouts |
| Kanban | Task workflows, work-in-progress tracking |
| Architecture Diagram | System architecture (architecture-beta) |
| Radar Chart | Multi-dimensional comparisons |
| Treemap | Hierarchical data size visualization |
| User Journey | UX flows, user experience mapping |
| ZenUML | Sequence diagrams in code style |

## For This Project

Common diagram types for InductiveKeyPath documentation:

| Use Case | Recommended Type |
|----------|-----------------|
| Protocol hierarchy (Lens, Prism, Traversal) | Class Diagram |
| Macro expansion flow | Flowchart |
| Operator algebra composition | Flowchart or XY Chart |
| Phase dependencies in a plan | Flowchart |
| Optic path composition | Sequence Diagram or Flowchart |
| Type family relationships | Class Diagram |

## Syntax Resources

Mermaid documentation is available at https://mermaid.js.org/intro/. Use `mmdc` (from `brew install mermaid-cli`) for local rendering. Key syntax notes:

- **Flowchart direction:** `TD` (top-down), `LR` (left-right), `RL`, `BT`
- **Node shapes:** `[rect]`, `(rounded)`, `{diamond}`, `((circle))`, `>flag]`, `[/parallelogram/]`
- **Arrow types:** `-->` (arrow), `---` (line), `-.->` (dotted arrow), `==>` (thick arrow)
- **Subgraphs:** `subgraph Title ... end` for grouping related nodes
