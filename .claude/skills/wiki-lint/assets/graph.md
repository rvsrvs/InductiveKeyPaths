# Skill Invocation Graph

Invocation relationships reachable from the `wiki-lint` skill.

```mermaid
flowchart LR
    wiki-lint["Wiki Lint"]:::util
    wiki-maintenance["Wiki Maintenance"]:::util
    wiki-standards["Wiki Standards"]:::util

    wiki-lint --> wiki-maintenance
    wiki-lint --> wiki-standards

    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
    style wiki-lint stroke-width:3px
```
