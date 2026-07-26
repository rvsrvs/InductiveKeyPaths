# Skill Invocation Graph

Invocation relationships reachable from the `wiki-query` skill.

```mermaid
flowchart LR
    wiki-query["Wiki Query"]:::util
    wiki-ingest["Wiki Ingest"]:::util
    wiki-standards["Wiki Standards"]:::util
    obsidian-defuddle["Obsidian Defuddle"]:::util
    obsidian-markdown["Obsidian Markdown"]:::util
    wiki-maintenance["Wiki Maintenance"]:::util
    mermaid-diagram["Mermaid Diagram"]:::util

    wiki-query --> wiki-ingest
    wiki-query --> wiki-standards
    wiki-ingest --> obsidian-defuddle
    wiki-ingest --> obsidian-markdown
    wiki-ingest --> wiki-maintenance
    wiki-ingest --> wiki-standards
    obsidian-markdown --> mermaid-diagram

    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
    style wiki-query stroke-width:3px
```
