# Skill Invocation Graph — Git Push

Invocation relationships reachable from the `git-push` skill.

```mermaid
flowchart LR
    git-push["Git Push"]:::gitpr
    gh-pr-create["Gh Pr Create"]:::gitpr

    git-push --> gh-pr-create
    gh-pr-create --> git-push

    classDef gitpr fill:#fef9c3,stroke:#eab308,color:#713f12
    style git-push stroke-width:3px
```
