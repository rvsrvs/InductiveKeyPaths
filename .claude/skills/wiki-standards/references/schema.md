# Wiki Schema — Page Types and Namespaces

The wiki's canonical schema: the page types every page belongs to and the
namespaces (folders) it lives under. Obsidian only — properties are YAML
frontmatter, namespaces are folders on disk, cross-references are `[[wikilinks]]`.

## Page types

Every page declares exactly one `type` in its frontmatter. The five types and
their required properties:

| Type | Purpose | Required properties |
| --- | --- | --- |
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

Namespaces are top-level folders; the page's namespace is its parent folder.
**This vault's canonical namespaces** (do not invent others without explicit
approval; do not use the generic Business/Tech/Projects/Careers set from other
wikis):

| Namespace | Holds |
| --- | --- |
| `Optics` | Optic kinds, composition, package core types (Lens, Prism, IKP, macros, algebra, laws) |
| `TypeTheory` | Category theory, GADTs, existentials, monads, type-system background |
| `Content` | Source notes: papers, SE proposals, talks, books, external articles |
| `People` | Individuals (authors, Swift contributors, contacts) |
| `Learning` | Study paths and captured lessons |
| `Reference` | Cross-cutting reference (libraries, Access-Log, Schema) |
| `Tooling` | Vault/tooling notes specific to this project |

**Root meta (not namespaces):** `Home.md` (root catalog — Obsidian entry and
GitHub `/wiki` landing; see [github-wiki.md](github-wiki.md)), `index.md`
(**generated** mirror of `Home` for historical GitHub `[[index]]` — hidden from
the Obsidian working tree; do not author), `log.md`. **Never** create knowledge
pages at the vault root (`Lens.md`, `GADT.md`, …). Put them under a namespace;
GitHub flat URLs come from generated `Namespace-Page.md` aliases only.
Library plan/phase status lives in the parent package (`plans/`, CHANGELOG), not
as a root wiki page.

Each namespace has one `hub` page (`_index.md`). A page is reached via its
namespace hub's `### Index` routing line; a page with no routing line is
unroutable and findable only through the L3 grep fallback.

### Placement guide (ingest)

| Knowledge kind | Namespace |
| --- | --- |
| Optic / path / macro / algebra / laws | `Optics` |
| Type theory, categories, GADT, Swift generics theory | `TypeTheory` |
| Paper, SE, talk, book, external article capture | `Content` |
| Person | `People` |
| Curriculum / study path | `Learning` |
| Library card, schema, access log | `Reference` |
| Wiki/Claude tooling notes | `Tooling` |

## Knowledge preservation

The wiki preserves every piece of knowledge it gathers — nothing is ever deleted.
The canonical statement of this invariant lives once in [../SKILL.md](../SKILL.md).
`prune` demotes a page from a hub's `### Index` into its `### Archive`; the file,
its content, and its incoming `[[links]]` all stay in place.
