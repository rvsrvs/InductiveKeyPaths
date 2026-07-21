# Skill Invocation Graph — x-reader

Focused graph: skills transitively invoked by `x-reader`.
`x-reader` calls only `mcp__xapi__get_posts_by_id` (an MCP tool, not a skill), so there are no skill-to-skill edges.

```mermaid
flowchart LR
    x-reader["X Reader"]:::util
    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
```
