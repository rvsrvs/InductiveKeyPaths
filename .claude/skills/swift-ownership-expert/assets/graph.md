# Skill Invocation Graph — swift-ownership-expert

Invocation subgraph reachable from `swift-ownership-expert`. It is a leaf
reference skill: it invokes no other skill (it is consulted by `code-review`
and `coding-standards`, which point inward to it).

```mermaid
flowchart LR
    swift-ownership-expert["Swift Ownership Expert"]:::util
    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
    style swift-ownership-expert stroke-width:3px
```
