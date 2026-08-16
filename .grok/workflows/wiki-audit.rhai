// GENERATED FROM wiki-audit.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.2.0   pack: knowledge   spec sha: 9473d93
// degraded: pipeline → sequential (Rhai has no pipeline primitive)
let meta = #{
    name: "wiki-audit",
    description: "Audit the whole wiki vault against wiki-standards — fan one verifier out per page, then synthesize a structural assessment. Report-only: never writes or deletes a page.",
    whenToUse: "Called by the knowledge:wiki-audit skill. Pass args.vault — the vault root, which defaults to the current directory.",
    phases: [
        #{ title: "Discover", detail: "enumerate every vault page deterministically, excluding generated hyphen-slug aliases" },
        #{ title: "Verify", detail: "one agent per page returns a structured verdict against wiki-standards" },
        #{ title: "Synthesize", detail: "one pass over all verdicts produces the structural + preservation report" },
    ],
};

let vault = if args == () || args.vault == () { "." } else { args.vault };

let discover_schema = #{
    "properties": #{
        "excludedAliases": #{ "type": "integer" },
        "pageCount": #{ "type": "integer" },
        "pages": #{ "items": #{ "type": "string" }, "type": "array" },
        "vault": #{ "type": "string" },
    },
    "required": ["vault", "pages", "pageCount", "excludedAliases"],
    "type": "object",
};

let verify_page_schema = #{
    "properties": #{
        "archived": #{ "type": "boolean" },
        "findings": #{
            "items": #{
                "properties": #{
                    "detail": #{ "type": "string" },
                    "dimension": #{
                        "enum": ["naming", "frontmatter", "links", "tags", "type", "namespace", "routing"],
                        "type": "string",
                    },
                    "severity": #{ "enum": ["Must fix", "Should fix", "Informational"], "type": "string" },
                },
                "required": ["dimension", "severity", "detail"],
                "type": "object",
            },
            "type": "array",
        },
        "namespace": #{ "type": "string" },
        "page": #{ "type": "string" },
        "routed": #{ "type": "boolean" },
        "type": #{ "type": "string" },
    },
    "required": ["page", "namespace", "type", "routed", "archived", "findings"],
    "type": "object",
};

let synthesize_schema = #{
    "properties": #{
        "contradictions": #{ "items": #{ "type": "string" }, "type": "array" },
        "indexDrift": #{ "items": #{ "type": "string" }, "type": "array" },
        "namespaceCoverage": #{
            "items": #{
                "properties": #{
                    "hubPresent": #{ "type": "boolean" },
                    "namespace": #{ "type": "string" },
                    "pageCount": #{ "type": "integer" },
                },
                "required": ["namespace", "hubPresent", "pageCount"],
                "type": "object",
            },
            "type": "array",
        },
        "orphans": #{ "items": #{ "type": "string" }, "type": "array" },
        "preservationNotes": #{ "type": "string" },
        "preservationOk": #{ "type": "boolean" },
        "summary": #{ "type": "string" },
    },
    "required": ["namespaceCoverage", "orphans", "indexDrift", "contradictions", "preservationOk", "summary"],
    "type": "object",
};

phase("Discover");

let discover = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'cd \"$(git rev-parse --show-toplevel)/.claude\" && scripts/wiki-audit-discover.sh \"" + vault + "\"'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "discover",
    phase: "Discover",
    capability_mode: "read",
    output_schema: discover_schema,
});
if discover == () || !discover.success || discover.output == () {
    complete(#{ status: "DISCOVER_ERROR", vault: vault });
}
if discover.output.pageCount == 0 {
    complete(#{ excludedAliases: discover.output.excludedAliases, status: "EMPTY_VAULT", vault: vault });
}

log("Auditing " + discover.output.pageCount + " page(s); excluded " + discover.output.excludedAliases + " generated alias(es).");

phase("Verify");

let verify_results = [];
for page in discover.output.pages {
    let verify_page = agent("You are an independent wiki-page verifier. Read only; never edit, move, or delete any file.\nRead the rubric — the `knowledge:wiki-standards` skill's SKILL.md and every file under its\nreferences/ directory (schema.md, hub-index-routing.md, access-log.md, github-wiki.md).\n\nTarget page (vault-relative to " + vault + "): " + page + "\nRead that page in full. Verify it against wiki-standards on these dimensions:\n- naming: Title Case navigable page, filename matches its single H1, kebab-case attachments.\n- frontmatter: required keys present (tags, created, type) plus the type-specific required\n  properties from schema.md; no unapproved keys.\n- links: internal refs use [[wikilinks]]; bare markdown links only for external URLs.\n- tags: hierarchical, lowercase, /-separated.\n- type: exactly one of the five schema types.\n- namespace: parent folder is one of the eight canonical namespaces.\n- routing: the page has a routing line in its namespace hub's ### Index (or is intentionally\n  in ### Archive with an archived:: marker). A page with neither is an orphan (routed: false).\n\nReturn {page, namespace, type, routed, archived, findings}. \"routed\" is true when a live\n### Index routing line references this page; \"archived\" is true when the page carries an\narchived:: marker or sits only in a hub ### Archive. Emit one finding object per violation\nwith {dimension, severity, detail}; return an empty findings array if the page is clean.", #{
        label: "verify:" + page,
        phase: "Verify",
        capability_mode: "read",
        output_schema: verify_page_schema,
    });
    if !(verify_page == () || !verify_page.success || verify_page.output == ()) {
        verify_results.push(verify_page.output);
    }
}
let verify = #{ results: verify_results, count: verify_results.len() };
if verify.count == 0 {
    complete(#{ pages: discover.output.pageCount, status: "VERIFY_ERROR", vault: vault });
}

phase("Synthesize");

let synthesize = agent("You are synthesizing a whole-wiki structural audit from per-page verdicts (JSON):\n" + to_debug(verify.results) + "\n\nThe eight canonical namespaces are: Business, Tech, Content, Projects, People, Learning,\nReference, Careers. Each must have exactly one hub page.\n\nProduce a report-only structural assessment. Do NOT propose or perform any deletion or\nrewrite — this audit reports; it never mutates a page.\n- namespaceCoverage: per canonical namespace, whether a hub page is present and how many\n  pages it holds.\n- orphans: pages with routed=false and archived=false (findable only via L3 grep).\n- indexDrift: pages whose routing status disagrees with schema expectations (e.g. an active\n  page missing from ### Index, or a routing line pointing at a page not in the verdict set).\n- contradictions: pages whose content conflicts with another page (same subject, opposing claims).\n- preservationOk: true only if no source page is missing and no archived:: page was dropped\n  from disk. Since this audit only reads, set false only if a verdict itself reports a missing\n  or unreadable archived page; explain any concern in preservationNotes.\n- summary: two or three sentences on overall wiki health.\nReturn the report object.", #{
    label: "synthesize",
    phase: "Synthesize",
    capability_mode: "read",
    output_schema: synthesize_schema,
});
if synthesize == () || !synthesize.success || synthesize.output == () {
    complete(#{ pagesAudited: verify.count, status: "SYNTHESIZE_ERROR", vault: vault });
}

complete(#{
    excludedAliases: discover.output.excludedAliases,
    pagesAudited: verify.count,
    report: synthesize.output,
    status: "COMPLETE",
    vault: vault,
    verdicts: verify.results,
});
