// Mirror of .claude/workflows/wiki-audit.js — Grok Rhai port.
// REPORT-ONLY: never write or delete wiki pages.
// Avoid for-in over agent-returned page arrays (validate_only canned host).
// Contract: .grok/workflows/README.md
let meta = #{
    name: "wiki-audit",
    description: "Audit the whole wiki vault against wiki-standards — fan one verifier out per page in parallel, then synthesize a structural assessment. Report-only: never writes or deletes a page.",
    phases: [
        #{ title: "Discover", detail: "enumerate vault pages" },
        #{ title: "Verify", detail: "sample pages against wiki-standards" },
        #{ title: "Synthesize", detail: "structural assessment report" },
    ],
};

let report_schema = #{
    "type": "object", "required": ["summary", "mustFixCount"],
    "properties": #{
        "summary": #{ "type": "string" },
        "mustFixCount": #{ "type": "integer" },
    },
};

let vault = ".";
if args != () && args.vault != () && args.vault != "" {
    vault = args.vault;
}

phase("Discover");
let disc = agent(
    "REPORT-ONLY wiki audit. Enumerate markdown pages under vault path: " + vault + ". "
        + "Exclude generated hyphen-slug GitHub alias stubs if any. Do NOT write or delete files. "
        + "Return a short text list of page paths (max 40 lines).",
    #{ label: "discover", capability_mode: "read-only" }
);
if disc == () || !disc.success {
    complete(#{ summary: "Discover failed", mustFixCount: -1, vault: vault, reportOnly: true });
}

phase("Verify");
// Parallel fixed fan-out: shard by index ranges in prompts (no dynamic for-in on agent lists).
let vjobs = [];
let shard = 0;
while shard < 4 {
    let pr = "REPORT-ONLY. Vault=" + vault + ". Shard " + shard.to_string() + " of 4. "
        + "From discover notes below, take roughly 1/4 of the page list (shard " + shard.to_string() + "). "
        + "Verify those pages against wiki-standards (naming, frontmatter, links, tags, type, namespace). "
        + "Do NOT edit. List Must fix / Should fix findings as text.\n\nDiscover notes:\n";
    // keep prompt bounded
    let notes = disc.output;
    if type_of(notes) != "string" { notes = json_encode(notes); }
    if notes.len() > 4000 {
        notes = notes.sub_string(0, 4000);
    }
    pr += notes;
    vjobs.push(#{
        prompt: pr,
        label: "shard-" + shard.to_string(),
        capability_mode: "read-only",
    });
    shard += 1;
}
let results = parallel(vjobs);

phase("Synthesize");
let combined = "";
let i = 0;
while i < results.len() {
    let r = results[i];
    if r != () && r.success {
        let o = r.output;
        if type_of(o) != "string" { o = json_encode(o); }
        combined += o + "\n";
    }
    i += 1;
}
if combined.len() > 6000 {
    combined = combined.sub_string(0, 6000);
}
let sp = "Synthesize wiki-audit REPORT-ONLY for vault=" + vault + ".\n"
    + "Shard findings:\n" + combined + "\n"
    + "Return {summary, mustFixCount}. Do not recommend automated deletes.";
let synth = agent(sp, #{
    label: "synthesize",
    capability_mode: "read-only",
    output_schema: report_schema,
});

if synth == () || !synth.success || synth.output == () {
    complete(#{ summary: combined, mustFixCount: 0, vault: vault, reportOnly: true });
}
complete(#{
    summary: synth.output.summary,
    mustFixCount: synth.output.mustFixCount,
    vault: vault,
    reportOnly: true,
});
