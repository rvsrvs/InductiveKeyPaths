# Skill Invocation Graph

Invocation relationships reachable from `gh-pr-review`.

```mermaid
flowchart LR
    gh-pr-review["Gh Pr Review"]:::gitpr
    gh-pr-create["Gh Pr Create"]:::gitpr
    gh-pr-merge["Gh Pr Merge"]:::gitpr
    verify["Verify"]:::review
    git-push["Git Push"]:::gitpr
    plan-archive["Plan Archive"]:::plan
    code-review["Code Review"]:::review
    log-bug["Log Bug"]:::util
    parallel-agents["Parallel Agents"]:::orch
    phase-review["Phase Review"]:::phase
    vision-consistency-review["Vision Consistency Review"]:::review
    coding-standards["Coding Standards"]:::util
    phase-ledger["Phase Ledger"]:::phase
    git-commit["Git Commit"]:::gitpr
    script-review["Script Review"]:::review
    skill-review["Skill Review"]:::review
    skill-graph["Skill Graph"]:::util

    gh-pr-review --> gh-pr-create
    gh-pr-review --> gh-pr-merge
    gh-pr-review --> verify
    gh-pr-create --> git-push
    gh-pr-merge --> gh-pr-review
    gh-pr-merge --> plan-archive
    verify --> code-review
    verify --> log-bug
    verify --> parallel-agents
    verify --> phase-review
    verify --> vision-consistency-review
    git-push --> gh-pr-create
    plan-archive --> gh-pr-merge
    plan-archive --> git-commit
    code-review --> coding-standards
    code-review --> log-bug
    parallel-agents --> code-review
    parallel-agents --> phase-ledger
    git-commit --> script-review
    git-commit --> skill-review
    script-review --> code-review
    skill-review --> skill-graph

    style gh-pr-review stroke-width:3px

    classDef plan    fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
    classDef phase   fill:#dcfce7,stroke:#22c55e,color:#14532d
    classDef gitpr   fill:#fef9c3,stroke:#eab308,color:#713f12
    classDef review  fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef orch    fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
    classDef util    fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
```
