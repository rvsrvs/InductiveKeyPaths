export const meta = {
  name: 'wiki-audit',
  description: 'Audit the whole wiki vault against wiki-standards — fan one verifier out per page in parallel, then synthesize a structural assessment. Report-only: never writes or deletes a page.',
  phases: [
    { title: 'Discover', detail: 'enumerate every vault page, excluding generated hyphen-slug aliases' },
    { title: 'Verify', detail: 'one agent per page returns a structured verdict against wiki-standards' },
    { title: 'Synthesize', detail: 'one pass over all verdicts produces the structural + preservation report' },
  ],
}

// Vault root is passed explicitly so a resume reproduces the same target.
const vault = args.vault || '.'

const PAGES_SCHEMA = {
  type: 'object',
  properties: {
    pages: {
      type: 'array',
      items: { type: 'string' },
    },
    excludedAliases: { type: 'integer' },
  },
  required: ['pages', 'excludedAliases'],
}

const VERDICT_SCHEMA = {
  type: 'object',
  properties: {
    page: { type: 'string' },
    namespace: { type: 'string' },
    type: { type: 'string' },
    routed: { type: 'boolean' },
    archived: { type: 'boolean' },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          dimension: {
            type: 'string',
            enum: ['naming', 'frontmatter', 'links', 'tags', 'type', 'namespace', 'routing'],
          },
          severity: { type: 'string', enum: ['Must fix', 'Should fix', 'Informational'] },
          detail: { type: 'string' },
        },
        required: ['dimension', 'severity', 'detail'],
      },
    },
  },
  required: ['page', 'namespace', 'type', 'routed', 'archived', 'findings'],
}

const REPORT_SCHEMA = {
  type: 'object',
  properties: {
    namespaceCoverage: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          namespace: { type: 'string' },
          hubPresent: { type: 'boolean' },
          pageCount: { type: 'integer' },
        },
        required: ['namespace', 'hubPresent', 'pageCount'],
      },
    },
    orphans: { type: 'array', items: { type: 'string' } },
    indexDrift: { type: 'array', items: { type: 'string' } },
    contradictions: { type: 'array', items: { type: 'string' } },
    preservationOk: { type: 'boolean' },
    preservationNotes: { type: 'string' },
    summary: { type: 'string' },
  },
  required: ['namespaceCoverage', 'orphans', 'indexDrift', 'contradictions', 'preservationOk', 'summary'],
}

// Discover: enumerate the vault's source-of-truth pages. Generated GitHub
// hyphen-slug aliases carry a `<!-- github-wiki-slug-of: -->` marker on line 1;
// the nested page is the source of truth, so aliases are excluded here.
phase('Discover')
const discovered = await agent(
  `You are enumerating the source-of-truth pages of a wiki vault. Do not edit any file.\n` +
    `Vault root: ${vault}\n` +
    `Run:\n` +
    `  find "${vault}" -type f -name '*.md' -not -path '*/.git/*'\n` +
    `For each file, read only its FIRST line. Exclude any file whose first line contains\n` +
    `"github-wiki-slug-of:" — those are generated hyphen-slug aliases, not source pages.\n` +
    `Return the surviving vault-relative paths in "pages" (sorted), and the count of\n` +
    `excluded alias files in "excludedAliases". If the vault has no markdown pages,\n` +
    `return pages: [] and excludedAliases: 0.`,
  { schema: PAGES_SCHEMA, label: 'discover', phase: 'Discover' }
)

if (!discovered) {
  return { status: 'DISCOVER_ERROR', vault }
}
if (discovered.pages.length === 0) {
  log(`No source pages found under ${vault}.`)
  return { status: 'EMPTY_VAULT', vault, excludedAliases: discovered.excludedAliases }
}

log(`Auditing ${discovered.pages.length} page(s); excluded ${discovered.excludedAliases} generated alias(es).`)

// Verify: one independent verifier per page. No cross-page dependency here, so
// this is a pipeline, not a barrier — pages flow through the single verify stage.
phase('Verify')
const verdicts = await pipeline(
  discovered.pages,
  (page) =>
    agent(
      `You are an independent wiki-page verifier. Read only; never edit, move, or delete any file.\n` +
        `Run \`git rev-parse --show-toplevel\` for ROOT.\n` +
        `Read the rubric — <ROOT>/.claude/skills/wiki-standards/SKILL.md and every file under\n` +
        `<ROOT>/.claude/skills/wiki-standards/references/ (schema.md, hub-index-routing.md,\n` +
        `access-log.md, github-wiki.md).\n\n` +
        `Target page (vault-relative to ${vault}): ${page}\n` +
        `Read that page in full. Verify it against wiki-standards on these dimensions:\n` +
        `- naming: Title Case navigable page, filename matches its single H1, kebab-case attachments.\n` +
        `- frontmatter: required keys present (tags, created, type) plus the type-specific required\n` +
        `  properties from schema.md; no unapproved keys.\n` +
        `- links: internal refs use [[wikilinks]]; bare markdown links only for external URLs.\n` +
        `- tags: hierarchical, lowercase, /-separated.\n` +
        `- type: exactly one of the five schema types.\n` +
        `- namespace: parent folder is one of the eight canonical namespaces.\n` +
        `- routing: the page has a routing line in its namespace hub's ### Index (or is intentionally\n` +
        `  in ### Archive with an archived:: marker). A page with neither is an orphan (routed: false).\n\n` +
        `Return {page, namespace, type, routed, archived, findings}. "routed" is true when a live\n` +
        `### Index routing line references this page; "archived" is true when the page carries an\n` +
        `archived:: marker or sits only in a hub ### Archive. Emit one finding object per violation\n` +
        `with {dimension, severity, detail}; return an empty findings array if the page is clean.`,
      { schema: VERDICT_SCHEMA, label: `verify:${page}`, phase: 'Verify' }
    ).then((v) => {
      if (!v) { log(`verify: no result for ${page}`); return v }
      const blocking = v.findings.filter((f) => f.severity === 'Must fix').length
      const advisory = v.findings.filter((f) => f.severity === 'Should fix').length
      const status = blocking ? `${blocking} Must fix` : advisory ? `${advisory} Should fix` : 'clean'
      log(`verify:${page} — ${status}`)
      return v
    })
)

const clean = verdicts.filter(Boolean)
if (clean.length === 0) {
  return { status: 'VERIFY_ERROR', vault, pages: discovered.pages.length }
}

// Synthesize: one pass over every verdict. This is the barrier — the structural
// assessment (coverage, orphans, drift, contradictions, preservation) needs the
// full verdict set at once.
phase('Synthesize')
log(`Synthesizing audit of ${clean.length} page${clean.length === 1 ? '' : 's'}…`)
const report = await agent(
  `You are synthesizing a whole-wiki structural audit from per-page verdicts (JSON):\n` +
    `${JSON.stringify(clean, null, 2)}\n\n` +
    `The eight canonical namespaces are: Business, Tech, Content, Projects, People, Learning,\n` +
    `Reference, Careers. Each must have exactly one hub page.\n\n` +
    `Produce a report-only structural assessment. Do NOT propose or perform any deletion or\n` +
    `rewrite — this audit reports; it never mutates a page.\n` +
    `- namespaceCoverage: per canonical namespace, whether a hub page is present and how many\n` +
    `  pages it holds.\n` +
    `- orphans: pages with routed=false and archived=false (findable only via L3 grep).\n` +
    `- indexDrift: pages whose routing status disagrees with schema expectations (e.g. an active\n` +
    `  page missing from ### Index, or a routing line pointing at a page not in the verdict set).\n` +
    `- contradictions: pages whose content conflicts with another page (same subject, opposing claims).\n` +
    `- preservationOk: true only if no source page is missing and no archived:: page was dropped\n` +
    `  from disk. Since this audit only reads, set false only if a verdict itself reports a missing\n` +
    `  or unreadable archived page; explain any concern in preservationNotes.\n` +
    `- summary: two or three sentences on overall wiki health.\n` +
    `Return the report object.`,
  { schema: REPORT_SCHEMA, label: 'synthesize', phase: 'Synthesize' }
)

if (!report) {
  return { status: 'SYNTHESIZE_ERROR', vault, verdicts: clean }
}

// Post-completion audit (optional): /opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" --since-minutes 90 --sidechains
return {
  status: 'COMPLETE',
  vault,
  pagesAudited: clean.length,
  excludedAliases: discovered.excludedAliases,
  report,
  verdicts: clean,
}
