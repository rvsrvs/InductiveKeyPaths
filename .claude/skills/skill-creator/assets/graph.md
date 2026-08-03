# Skill Invocation Graph

Focused subgraph reachable from `skill-creator` (invocations + transitive callees).

```mermaid
flowchart LR
    skill-creator["Skill Creator"]:::orch
    parallel-agents["Parallel Agents"]:::orch
    script-extract["Script Extract"]:::orch
    skill-graph["Skill Graph"]:::orch
    skill-review["Skill Review"]:::orch
    workflow-create["Workflow Create"]:::orch
    workflow-promote["Workflow Promote"]:::orch
    workflow-review["Workflow Review"]:::orch
    verify["Verify"]:::review
    code-review["Code Review"]:::review
    coding-standards["Coding Standards"]:::review
    route-verify["Route Verify"]:::review
    script-review["Script Review"]:::review
    vision-consistency-review["Vision Consistency Review"]:::review
    phase-ledger["Phase Ledger"]:::phase
    phase-review["Phase Review"]:::phase
    context-review["Context Review"]:::util
    learning-capture["Learning Capture"]:::util
    log-bug["Log Bug"]:::util
    swift-ownership-expert["Swift Ownership Expert"]:::util

    code-review --> coding-standards
    code-review --> learning-capture
    code-review --> log-bug
    code-review --> swift-ownership-expert
    context-review --> code-review
    learning-capture --> context-review
    learning-capture --> script-extract
    parallel-agents --> code-review
    parallel-agents --> phase-ledger
    script-extract --> script-review
    script-extract --> skill-review
    script-extract --> workflow-promote
    script-review --> code-review
    script-review --> route-verify
    skill-creator --> skill-review
    skill-creator --> verify
    skill-review --> script-extract
    skill-review --> skill-graph
    skill-review --> workflow-promote
    verify --> code-review
    verify --> log-bug
    verify --> parallel-agents
    verify --> phase-review
    verify --> vision-consistency-review
    workflow-create --> workflow-promote
    workflow-create --> workflow-review
    workflow-promote --> script-extract
    workflow-promote --> skill-review
    workflow-promote --> workflow-create
    workflow-promote --> workflow-review

    classDef phase   fill:#dcfce7,stroke:#22c55e,color:#14532d
    classDef review  fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef orch    fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
    classDef util    fill:#f1f5f9,stroke:#94a3b8,color:#1e293b

    style skill-creator stroke-width:3px
```
