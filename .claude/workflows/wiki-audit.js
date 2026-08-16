// GENERATED FROM wiki-audit.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.2.0   pack: knowledge   spec sha: 9473d93
export const meta = {
  name: 'wiki-audit',
  description: 'Audit the whole wiki vault against wiki-standards — fan one verifier out per page, then synthesize a structural assessment. Report-only: never writes or deletes a page.',
  whenToUse: 'Called by the knowledge:wiki-audit skill. Pass args.vault — the vault root, which defaults to the current directory.',
  phases: [
    { title: 'Discover', detail: 'enumerate every vault page deterministically, excluding generated hyphen-slug aliases' },
    { title: 'Verify', detail: 'one agent per page returns a structured verdict against wiki-standards' },
    { title: 'Synthesize', detail: 'one pass over all verdicts produces the structural + preservation report' },
  ],
}

const vault = (args && args.vault) ?? '.'

const DISCOVER_SCHEMA = {
  properties: {
    excludedAliases: { type: 'integer' },
    pageCount: { type: 'integer' },
    pages: { items: { type: 'string' }, type: 'array' },
    vault: { type: 'string' },
  },
  required: ['vault', 'pages', 'pageCount', 'excludedAliases'],
  type: 'object',
}

const VERIFY_PAGE_SCHEMA = {
  properties: {
    archived: { type: 'boolean' },
    findings: {
      items: {
        properties: {
          detail: { type: 'string' },
          dimension: { enum: ['naming', 'frontmatter', 'links', 'tags', 'type', 'namespace', 'routing'], type: 'string' },
          severity: { enum: ['Must fix', 'Should fix', 'Informational'], type: 'string' },
        },
        required: ['dimension', 'severity', 'detail'],
        type: 'object',
      },
      type: 'array',
    },
    namespace: { type: 'string' },
    page: { type: 'string' },
    routed: { type: 'boolean' },
    type: { type: 'string' },
  },
  required: ['page', 'namespace', 'type', 'routed', 'archived', 'findings'],
  type: 'object',
}

const SYNTHESIZE_SCHEMA = {
  properties: {
    contradictions: { items: { type: 'string' }, type: 'array' },
    indexDrift: { items: { type: 'string' }, type: 'array' },
    namespaceCoverage: {
      items: {
        properties: { hubPresent: { type: 'boolean' }, namespace: { type: 'string' }, pageCount: { type: 'integer' } },
        required: ['namespace', 'hubPresent', 'pageCount'],
        type: 'object',
      },
      type: 'array',
    },
    orphans: { items: { type: 'string' }, type: 'array' },
    preservationNotes: { type: 'string' },
    preservationOk: { type: 'boolean' },
    summary: { type: 'string' },
  },
  required: ['namespaceCoverage', 'orphans', 'indexDrift', 'contradictions', 'preservationOk', 'summary'],
  type: 'object',
}

phase('Discover')

const discover = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'cd "$(git rev-parse --show-toplevel)/.claude" && scripts/wiki-audit-discover.sh "${vault}"'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'discover', phase: 'Discover', schema: DISCOVER_SCHEMA }
)
if (!discover) return { status: 'DISCOVER_ERROR', vault: vault }
if (discover.pageCount === 0) return { excludedAliases: discover.excludedAliases, status: 'EMPTY_VAULT', vault: vault }

log(`Auditing ${discover.pageCount} page(s); excluded ${discover.excludedAliases} generated alias(es).`)

phase('Verify')

const verify_results = (await pipeline(
  discover.pages,
  (page) => agent(
    `You are an independent wiki-page verifier. Read only; never edit, move, or delete any file.
Read the rubric — the \`knowledge:wiki-standards\` skill's SKILL.md and every file under its
references/ directory (schema.md, hub-index-routing.md, access-log.md, github-wiki.md).

Target page (vault-relative to ${vault}): ${page}
Read that page in full. Verify it against wiki-standards on these dimensions:
- naming: Title Case navigable page, filename matches its single H1, kebab-case attachments.
- frontmatter: required keys present (tags, created, type) plus the type-specific required
  properties from schema.md; no unapproved keys.
- links: internal refs use [[wikilinks]]; bare markdown links only for external URLs.
- tags: hierarchical, lowercase, /-separated.
- type: exactly one of the five schema types.
- namespace: parent folder is one of the eight canonical namespaces.
- routing: the page has a routing line in its namespace hub's ### Index (or is intentionally
  in ### Archive with an archived:: marker). A page with neither is an orphan (routed: false).

Return {page, namespace, type, routed, archived, findings}. "routed" is true when a live
### Index routing line references this page; "archived" is true when the page carries an
archived:: marker or sits only in a hub ### Archive. Emit one finding object per violation
with {dimension, severity, detail}; return an empty findings array if the page is clean.`,
    { label: `verify:${page}`, phase: 'Verify', schema: VERIFY_PAGE_SCHEMA }
  )
)).filter(Boolean)
const verify = { results: verify_results, count: verify_results.length }
if (verify.count === 0) return { pages: discover.pageCount, status: 'VERIFY_ERROR', vault: vault }

phase('Synthesize')

const synthesize = await agent(
  `You are synthesizing a whole-wiki structural audit from per-page verdicts (JSON):
${JSON.stringify(verify.results, null, 2)}

The eight canonical namespaces are: Business, Tech, Content, Projects, People, Learning,
Reference, Careers. Each must have exactly one hub page.

Produce a report-only structural assessment. Do NOT propose or perform any deletion or
rewrite — this audit reports; it never mutates a page.
- namespaceCoverage: per canonical namespace, whether a hub page is present and how many
  pages it holds.
- orphans: pages with routed=false and archived=false (findable only via L3 grep).
- indexDrift: pages whose routing status disagrees with schema expectations (e.g. an active
  page missing from ### Index, or a routing line pointing at a page not in the verdict set).
- contradictions: pages whose content conflicts with another page (same subject, opposing claims).
- preservationOk: true only if no source page is missing and no archived:: page was dropped
  from disk. Since this audit only reads, set false only if a verdict itself reports a missing
  or unreadable archived page; explain any concern in preservationNotes.
- summary: two or three sentences on overall wiki health.
Return the report object.`,
  { label: 'synthesize', phase: 'Synthesize', schema: SYNTHESIZE_SCHEMA }
)
if (!synthesize) return { pagesAudited: verify.count, status: 'SYNTHESIZE_ERROR', vault: vault }

return {
  excludedAliases: discover.excludedAliases,
  pagesAudited: verify.count,
  report: synthesize,
  status: 'COMPLETE',
  vault: vault,
  verdicts: verify.results,
}
