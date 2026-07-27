# Skill Invocation Graph — script-extract

Invocation relationships reachable from the `script-extract` skill.

```mermaid
flowchart LR
    script-extract["Script Extract"]:::review
    script-review["Script Review"]:::review

    script-extract --> script-review

    classDef review fill:#fce7f3,stroke:#ec4899,color:#831843

    style script-extract stroke-width:3px
```
