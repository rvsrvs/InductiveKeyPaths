# Skill Invocation Graph

Focused subgraph reachable from `plan-create` (invocations + transitive callees).

```mermaid
flowchart LR
    plan-create["Plan Create"]:::plan
    plan-review["Plan Review"]:::plan
    scout["Scout"]:::orch
    git-commit["Git Commit"]:::gitpr
    log-bug["Log Bug"]:::util
    markdown-review["Markdown Review"]:::review
    script-review["Script Review"]:::review
    skill-review["Skill Review"]:::orch
    workflow-review["Workflow Review"]:::orch
    code-review["Code Review"]:::review
    learning-capture["Learning Capture"]:::util
    route-verify["Route Verify"]:::review
    script-extract["Script Extract"]:::orch
    skill-graph["Skill Graph"]:::orch
    workflow-promote["Workflow Promote"]:::orch
    workflow-create["Workflow Create"]:::orch
    coding-standards["Coding Standards"]:::review
    swift-ownership-expert["Swift Ownership Expert"]:::util
    context-review["Context Review"]:::util

    code-review --> coding-standards
    code-review --> learning-capture
    code-review --> log-bug
    code-review --> swift-ownership-expert
    context-review --> code-review
    git-commit --> markdown-review
    git-commit --> script-review
    git-commit --> skill-review
    git-commit --> workflow-review
    learning-capture --> context-review
    learning-capture --> script-extract
    markdown-review --> code-review
    markdown-review --> learning-capture
    markdown-review --> log-bug
    markdown-review --> script-review
    plan-create --> plan-review
    plan-create --> scout
    plan-review --> git-commit
    plan-review --> log-bug
    script-extract --> script-review
    script-extract --> skill-review
    script-extract --> workflow-promote
    script-review --> code-review
    script-review --> route-verify
    skill-review --> script-extract
    skill-review --> skill-graph
    skill-review --> workflow-promote
    workflow-create --> workflow-promote
    workflow-create --> workflow-review
    workflow-promote --> script-extract
    workflow-promote --> skill-review
    workflow-promote --> workflow-create
    workflow-promote --> workflow-review

    classDef plan    fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
    classDef gitpr   fill:#fef9c3,stroke:#eab308,color:#713f12
    classDef review  fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef orch    fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
    classDef util    fill:#f1f5f9,stroke:#94a3b8,color:#1e293b

    style plan-create stroke-width:3px
```
