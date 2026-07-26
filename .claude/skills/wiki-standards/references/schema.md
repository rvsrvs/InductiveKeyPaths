# Wiki Schema — Page Types and Namespaces

The wiki's canonical schema: the page types every page belongs to and the
namespaces (folders) it lives under. Obsidian only — properties are YAML
frontmatter, namespaces are folders on disk, cross-references are `[[wikilinks]]`.

## Page types

Every page declares exactly one `type` in its frontmatter. The five types and
their required properties:

| Type | Purpose | Required properties |
|---|---|---|
| `entity` | A concrete thing tracked over time (a person, product, service, tool) | `type`, `created`, `updated`, `status` |
| `project` | An in-flight or completed body of work | `type`, `created`, `updated`, `status` |
| `knowledge` | Deep, reusable knowledge — research, workflows, gotchas | `type`, `created`, `updated`, `confidence` |
| `feedback` | A captured correction or lesson about the wiki's own subject | `type`, `created`, `updated` |
| `hub` | A namespace landing page carrying the routing index | `type`, `created` |

Property semantics:

- `type` — one of the five values above.
- `created` / `updated` — ISO 8601 dates (`YYYY-MM-DD`). Never rewrite `created`.
- `status` — an enum. For `entity`: `active`, `archived`, `deprecated`. For
  `project`: `active`, `done`, `paused`. Do **not** set an out-of-enum status
  value on a `project` or `knowledge` page; use the `archived::` marker instead
  (see [access-log.md](access-log.md) and the prune rules).
- `confidence` — `high`, `medium`, `stale` on `knowledge` pages; drives the lint
  staleness rule.
- `tags` — always present; hierarchical, lowercase, `/`-separated (see
  [../SKILL.md](../SKILL.md) tag taxonomy).

Only `hub` pages carry the two routing sections `### Index` and `### Archive`
(see [hub-index-routing.md](hub-index-routing.md)).

## Namespaces

Namespaces are top-level folders; the page's namespace is its parent folder. The
eight canonical namespaces:

| Namespace | Holds |
|---|---|
| `Business` | Business context, org, market |
| `Tech` | Technical knowledge, stacks, tooling |
| `Content` | Written content, articles, drafts |
| `Projects` | Bodies of work |
| `People` | Individuals and contacts |
| `Learning` | Study material and captured lessons |
| `Reference` | Cross-cutting reference (incl. `Reference/Access-Log`) |
| `Careers` | Career and role knowledge |

Each namespace has one `hub` page. A page is reached via its namespace hub's
`### Index` routing line; a page with no routing line is unroutable and findable
only through the L3 grep fallback.

## Knowledge preservation

The wiki preserves every piece of knowledge it gathers — nothing is ever deleted.
The canonical statement of this invariant lives once in [../SKILL.md](../SKILL.md).
`prune` demotes a page from a hub's `### Index` into its `### Archive`; the file,
its content, and its incoming `[[links]]` all stay in place.
