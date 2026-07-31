# Skill Invocation Graph — coding-standards

`coding-standards` is a hub skill (navigation map only). It does not invoke other
skills; consumers load its per-format reference hierarchies under `references/`.

```mermaid
flowchart LR
    coding_standards["Coding Standards"]:::review
    swift_core["swift/core"]:::util
    swift_embedded["swift/embedded"]:::util
    swift_ui["swift/ui"]:::util
    swift_macros["swift/macros"]:::util
    swift_testing["swift/testing"]:::util
    bash_refs["bash/"]:::util
    workflow_refs["workflow/"]:::util
    context_refs["context/"]:::util
    governance_refs["governance/"]:::util

    coding_standards --> swift_core
    coding_standards --> swift_embedded
    coding_standards --> swift_ui
    coding_standards --> swift_macros
    coding_standards --> swift_testing
    coding_standards --> bash_refs
    coding_standards --> workflow_refs
    coding_standards --> context_refs
    coding_standards --> governance_refs

    classDef review fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef util fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
    style coding_standards stroke-width:3px
```
