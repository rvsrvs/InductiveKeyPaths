# Skill Invocation Graph — gh-pr-merge

Skills transitively invoked by `gh-pr-merge`.

```mermaid
flowchart LR
    gh_pr_merge["GitHub PR Merge"]:::gitpr
    gh_pr_review["GitHub PR Review"]:::gitpr
    code_review["Code Review"]:::review

    gh_pr_merge --> gh_pr_review
    gh_pr_review --> code_review

    classDef gitpr fill:#dbeafe,stroke:#3b82f6,color:#1e3a8a
    classDef review fill:#fce7f3,stroke:#ec4899,color:#831843
    style gh_pr_merge stroke-width:3px
```
