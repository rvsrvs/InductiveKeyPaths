// Mirror of .claude/workflows/issue-fix-sweep.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
//
// Host N/A: pipeline() fan-out maps to sequential agents (Grok has no concurrency primitive).
// Classification agents run sequentially per component group.
// This workflow is called by the /issue-fix-sweep skill to get a priority-sorted bug list;
// the skill then drives the per-bug fix loop from the conversation.
let meta = #{
    name: "issue-fix-sweep",
    description: "When the /issue-fix-sweep skill needs a priority-sorted bug list: enumerate open kind:bug entries, classify P0-P3, return sorted list for the conversation-driven fix loop.",
    whenToUse: "Called by the /issue-fix-sweep skill before it drives the serial fix loop. Returns bugs[] sorted P0-P3 and totalCount.",
    phases: [
        #{ title: "Triage", detail: "enumerate + classify open bugs into P0-P3 priority order" },
    ],
};

let bugs_schema = #{
    "type": "object", "required": ["bugs"],
    "properties": #{ "bugs": #{ "type": "array" } },
};

let group_schema = #{
    "type": "object", "required": ["groups"],
    "properties": #{ "groups": #{ "type": "array" } },
};

let classified_schema = #{
    "type": "object", "required": ["component", "classified"],
    "properties": #{
        "component":  #{ "type": "string" },
        "classified": #{ "type": "array" },
    },
};

// ─── Phase 1: Triage ─────────────────────────────────────────────────────────

let enumerated = agent(
    `Run this command and parse its tab-separated output:\n\n` +
    `/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug\n\n` +
    `Each output line is: id\tstatus\tlabels\ttitle\n` +
    `Return all bugs in the "bugs" array. If no output, return bugs: [].`,
    #{ label: "enumerate", schema: bugs_schema }
);

if enumerated == () || enumerated.bugs.len() == 0 {
    return #{ bugs: [], totalCount: 0 };
}

let total_count = enumerated.bugs.len();

let grouped = agent(
    `Group these ${total_count} bugs by component into AT MOST 10 groups. ` +
    `Use label prefixes and title keywords. Merge small components. Use "Uncategorized" as catch-all.\n\n` +
    `Bugs:\n` + enumerated.bugs.map(|b| b.id + "\t" + (b.labels ?? "") + "\t" + b.title).join("\n") +
    `\n\nReturn groups with "component" name and "bugIds" array. Total groups ≤ 10.`,
    #{ label: "group", schema: group_schema }
);

if grouped == () || grouped.groups.len() == 0 {
    return #{ bugs: [], totalCount: total_count };
}

if grouped.groups.len() >= 10 {
    log(`group cap hit — ${grouped.groups.len()}/10 groups; some components were merged`);
}

// Build bug map for lookup
let bug_map = #{};
for b in enumerated.bugs { bug_map[b.id] = b; }

let p_signals = "P0-P3 Severity:\n" +
    "- P0: Blocking with no workaround; data-loss risk; CI/land path broken\n" +
    "- P1: Performance regression with measured numbers; hard workflow stall\n" +
    "- P2: Design-question bug; deferred with known resolution path; soft workflow degradation\n" +
    "- P3: Out-of-scope; accepted residual; cosmetic or doc-only";

// Host N/A: pipeline() → sequential agents (Grok has no concurrency primitive)
let all_bugs = [];
for group in grouped.groups {
    let bugs_in_group = group.bugIds
        .map(|id| bug_map[id])
        .filter(|b| b != ());
    let result = agent(
        `Classify these bugs for component "${group.component}" using P0-P3 severity.\n\n` +
        p_signals + `\n\nBugs:\n` +
        bugs_in_group.map(|b| `id: ${b.id}, labels: ${b.labels ?? "none"}, title: ${b.title}`).join("\n") +
        `\n\nReturn component name and each bug with id, title, priority (P0/P1/P2/P3), and one-line notes.`,
        #{ label: `classify:${group.component}`, schema: classified_schema }
    );
    if result != () {
        for bug in result.classified { all_bugs.push(bug); }
        log(`classify:${group.component} — done`);
    }
}

let p_ord = #{ P0: 0, P1: 1, P2: 2, P3: 3 };
all_bugs.sort(|a, b| {
    let pa = p_ord[a.priority] ?? 4;
    let pb = p_ord[b.priority] ?? 4;
    pa - pb
});

log(`Triage complete: ${all_bugs.len()} bugs prioritised (P0→P3). Returning list to skill.`);
return #{ bugs: all_bugs, totalCount: total_count };
