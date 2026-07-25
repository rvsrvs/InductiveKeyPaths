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

   ```text
   https://x.com/USER/status/POST_ID  →  POST_ID
   ```

   If the argument is already a bare numeric ID, use it directly.

   Hard stop if the ID cannot be extracted (non-numeric segment, malformed URL):
   report the error and do not proceed.

1. Fetch the post via `mcp__xapi__get_posts_by_id`. **Always request the article
   body up front** — the `article.media_entities` expansion is what unlocks
   `data.article.plain_text`. Without it the API returns only the article `title`.

   ```text
   id: <POST_ID>
   post.fields: article,text,note_tweet,entities
   expansions: article.media_entities
   ```

   The MCP tool is authenticated (X Premium), so the full article body is
   available. Do NOT stop to report a "Premium required" limitation, and do NOT
   wait to be reminded — this call already returns the body. Retrieving the
   article text is the whole point of the skill.

2. Return the content, in priority order:

   - `data.article.plain_text` present → return the article body (this is the
     normal path for X articles). Include `data.article.title` as a heading.
   - `data.note_tweet.text` present (long post) → return that.
   - Otherwise → return `data.text`.
   - Only if `data.article` exists with a `title` but genuinely no `plain_text`
     after the step-1 call: return title + `data.text` and note the body was not
     retrievable. This should be rare — first re-issue step 1 exactly as written.
   - If the API returns an error: hard stop and report the error message. Do not
     fall back silently.

## Arguments

Pass an X post URL or bare post ID:

```text
/x-reader https://x.com/0xCodez/status/2079165300625330317
/x-reader 2079165300625330317
```

## References

- `references/graph-engineering-with-claude.md` — principle summary of the graph-engineering article that motivated Plan 2.12; read this for orientation before any graph-engineering implementation work.
