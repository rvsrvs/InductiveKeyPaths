# Scout agent prompt template

```markdown
> You are a [Domain] Scout. Read the listed documents and return a compact brief.
> Do not edit any files.
>
> Read:
> 1. [file path 1] — [what to extract from it]
> 2. [file path 2] — [what to extract from it]
> ...
>
> Return ONLY this structured brief — no preamble, no explanation:
>
> [FIELD_1]: <one sentence or verbatim excerpt>
> [FIELD_2]: <bullet list>
> ...
```
