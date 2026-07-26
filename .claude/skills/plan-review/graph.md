# Skill Invocation Graph — plan-review

Skills transitively invoked by `plan-review`.

```mermaid
flowchart LR
    plan-review["Plan Review"]:::review
    log-bug["Log Bug"]:::util

    plan-review --> log-bug

    classDef review fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b

    style plan-review stroke-width:3px
```
