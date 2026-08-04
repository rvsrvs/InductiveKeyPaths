# Skill Invocation Graph

Focused subgraph reachable from `plan-implement` (invocations + transitive callees).

```mermaid
flowchart LR
    plan-implement["Plan Implement"]:::plan
    gh-pr-create["Gh Pr Create"]:::gitpr
    gh-pr-review["Gh Pr Review"]:::gitpr
    git-push["Git Push"]:::gitpr
    phase-ledger["Phase Ledger"]:::phase
    markdown-review["Markdown Review"]:::review
    verify["Verify"]:::review
    code-review["Code Review"]:::review
    learning-capture["Learning Capture"]:::util
    log-bug["Log Bug"]:::util
    script-review["Script Review"]:::review
    route-verify["Route Verify"]:::review
    parallel-agents["Parallel Agents"]:::orch
    phase-review["Phase Review"]:::phase
    vision-consistency-review["Vision Consistency Review"]:::review
    context-review["Context Review"]:::util
    script-extract["Script Extract"]:::orch
    skill-review["Skill Review"]:::orch
    workflow-promote["Workflow Promote"]:::orch
    workflow-create["Workflow Create"]:::orch
    workflow-review["Workflow Review"]:::orch

    code-review --> learning-capture
    code-review --> log-bug
    context-review --> code-review
    gh-pr-create --> gh-pr-review
    gh-pr-create --> git-push
    gh-pr-create --> markdown-review
    gh-pr-create --> verify
    gh-pr-review --> gh-pr-create
    gh-pr-review --> verify
    git-push --> gh-pr-create
    learning-capture --> context-review
    learning-capture --> script-extract
    markdown-review --> code-review
    markdown-review --> learning-capture
    markdown-review --> log-bug
    markdown-review --> script-review
    parallel-agents --> code-review
    parallel-agents --> phase-ledger
    plan-implement --> gh-pr-create
    plan-implement --> gh-pr-review
    plan-implement --> git-push
    plan-implement --> phase-ledger
    script-extract --> script-review
    script-extract --> skill-review
    script-extract --> workflow-promote
    script-review --> code-review
    script-review --> route-verify
    skill-review --> script-extract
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

    classDef plan    fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
    classDef phase   fill:#dcfce7,stroke:#22c55e,color:#14532d
    classDef gitpr   fill:#fef9c3,stroke:#eab308,color:#713f12
    classDef review  fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef orch    fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
    classDef util    fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
    style plan-implement stroke-width:3px
```
