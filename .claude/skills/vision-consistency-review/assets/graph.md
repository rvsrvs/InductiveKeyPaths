# Skill Invocation Graph — vision-consistency-review

Local invocation subgraph for `vision-consistency-review`. This skill is a **leaf**: it
makes no outbound skill invocations (it dispatches only to the `Agent` tool). The immediate
caller `verify` is shown for context; the focal node has a thick border.

```mermaid
flowchart LR
    verify["Verify"]:::review
    vision-consistency-review["Vision Consistency Review"]:::review

    verify --> vision-consistency-review

    classDef review fill:#fce7f3,stroke:#ec4899,color:#831843
    style vision-consistency-review stroke-width:3px
```
