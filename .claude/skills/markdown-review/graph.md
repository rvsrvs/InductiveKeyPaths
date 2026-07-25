# Skill Invocation Graph — markdown-review

Skills transitively invoked by `markdown-review`.

```mermaid
flowchart LR
    markdown-review["Markdown Review"]:::review
    log-bug["Log Bug"]:::util
    learning-capture["Learning Capture"]:::util
    context-review["Context Review"]:::util

    markdown-review --> log-bug
    markdown-review --> learning-capture
    learning-capture --> context-review

    classDef review fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
    style markdown-review stroke-width:3px
```
