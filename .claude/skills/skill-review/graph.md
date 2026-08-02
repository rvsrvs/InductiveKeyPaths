# Skill Invocation Graph

Focused subgraph reachable from `skill-review` (invocations + transitive callees).

```mermaid
flowchart LR
    skill-review["Skill Review"]:::orch
    script-extract["Script Extract"]:::orch
    workflow-promote["Workflow Promote"]:::orch
    workflow-create["Workflow Create"]:::orch
    workflow-review["Workflow Review"]:::orch
    script-review["Script Review"]:::review
    code-review["Code Review"]:::review
    route-verify["Route Verify"]:::review
    coding-standards["Coding Standards"]:::review
    learning-capture["Learning Capture"]:::util
    log-bug["Log Bug"]:::util
    swift-ownership-expert["Swift Ownership Expert"]:::util
    context-review["Context Review"]:::util

    code-review --> coding-standards
    code-review --> learning-capture
    code-review --> log-bug
    code-review --> swift-ownership-expert
    context-review --> code-review
    learning-capture --> context-review
    learning-capture --> script-extract
    script-extract --> script-review
    script-extract --> skill-review
    script-extract --> workflow-promote
    script-review --> code-review
    script-review --> route-verify
    skill-review --> script-extract
    skill-review --> workflow-promote
    workflow-create --> workflow-promote
    workflow-create --> workflow-review
    workflow-promote --> script-extract
    workflow-promote --> skill-review
    workflow-promote --> workflow-create
    workflow-promote --> workflow-review

    classDef plan    fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
    classDef phase   fill:#dcfce7,stroke:#22c55e,color:#14532d
    classDef gitpr   fill:#fef9c3,stroke:#eab308,color:#713f12
    classDef review  fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef orch    fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
    classDef util    fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
    style skill-review stroke-width:3px
```
