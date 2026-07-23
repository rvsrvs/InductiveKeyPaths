---
name: x-reader
description: This skill should be used when the user asks to fetch, read, or summarise a post or article from X (Twitter) given a URL or post ID.
allowed-tools: [mcp__xapi__get_posts_by_id]
---

# x-reader

Fetch and return the content of an X post or article from a URL or post ID.

## Steps

0. Extract the post ID.

   The post ID is the numeric segment after the last `/` in the URL path:

   ```
   https://x.com/USER/status/POST_ID  →  POST_ID
   ```

   If the argument is already a bare numeric ID, use it directly.

   Hard stop if the ID cannot be extracted (non-numeric segment, malformed URL):
   report the error and do not proceed.

1. Fetch the post via `mcp__xapi__get_posts_by_id` with:

   ```
   id: <POST_ID>
   post.fields: article,text
   ```

2. Return the content.

   - If the response contains `data.article.plain_text` (or `data.article` with a body field): return the article text.
   - If `data.article` is present but contains only a `title` (no body text accessible): return the title and the post text (`data.text`), and note that the full article body requires X Premium authentication.
   - If no `article` field is present: return `data.text`.
   - If the API returns an error: hard stop and report the error message. Do not fall back silently.

## Arguments

Pass an X post URL or bare post ID:

```
/x-reader https://x.com/0xCodez/status/2079165300625330317
/x-reader 2079165300625330317
```

## References

- `references/graph-engineering-with-claude.md` — principle summary of the graph-engineering article that motivated Plan 2.12; read this for orientation before any graph-engineering implementation work.
