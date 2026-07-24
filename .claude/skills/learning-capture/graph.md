# Skill Invocation Graph — learning-capture

Invocation relationships reachable from the `learning-capture` skill.

```mermaid
flowchart LR
    learning-capture["Learning Capture"]:::util
    context-review["Context Review"]:::util

    learning-capture --> context-review

    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b

    style learning-capture stroke-width:3px
```
