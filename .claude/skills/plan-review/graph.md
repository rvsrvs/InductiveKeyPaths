# Skill Invocation Graph — plan-review

Skills transitively invoked by `plan-review`.

```mermaid
flowchart LR
    plan-review["Plan Review"]:::plan
    git-commit["Git Commit"]:::gitpr
    log-bug["Log Bug"]:::util
    markdown-review["Markdown Review"]:::review
    script-review["Script Review"]:::review
    skill-review["Skill Review"]:::orch
    code-review["Code Review"]:::review
    learning-capture["Learning Capture"]:::util
    skill-graph["Skill Graph"]:::orch
    coding-standards["Coding Standards"]:::review
    swift-ownership-expert["Swift Ownership Expert"]:::util
    context-review["Context Review"]:::util

    plan-review --> git-commit
    plan-review --> log-bug
    git-commit --> markdown-review
    git-commit --> script-review
    git-commit --> skill-review
    markdown-review --> code-review
    markdown-review --> learning-capture
    markdown-review --> log-bug
    markdown-review --> script-review
    script-review --> code-review
    skill-review --> skill-graph
    code-review --> coding-standards
    code-review --> learning-capture
    code-review --> log-bug
    code-review --> swift-ownership-expert
    learning-capture --> context-review
    context-review --> code-review

    classDef plan   fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
    classDef gitpr  fill:#fef9c3,stroke:#eab308,color:#713f12
    classDef review fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef orch   fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
    classDef util   fill:#f1f5f9,stroke:#94a3b8,color:#1e293b

    style plan-review stroke-width:3px
```
