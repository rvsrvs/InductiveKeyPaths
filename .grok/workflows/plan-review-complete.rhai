// GENERATED FROM plan-review-complete.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: plan-lifecycle   spec sha: e45ccea
// degraded: parallel → sequential (Rhai has no parallel primitive)
let meta = #{
    name: "plan-review-complete",
    description: "Post-review completion: file design-concern bugs in parallel then (optionally) apply findings, sync to git-bug, import/reimport, and commit",
    whenToUse: "Invoked by /plan-lifecycle:plan-review after the user answers the consent gate (or automatically when --approve is set). Runs regardless of Yes/No: always files design bugs; applies findings only when apply:true.",
    phases: [
        #{ title: "File", detail: "file a design bug per designConcern (parallel fan-out)" },
        #{ title: "Apply", detail: "apply findings to the plan file, import/reimport into git-bug, update INDEX.md if new, and commit" },
    ],
};

let planFile = if args == () { () } else { args.planFile };
if planFile == () {
    complete(#{ error: "args.planFile is required" });
}

let plan = if args == () || args.plan == () { "" } else { args.plan };

let findings = if args == () || args.findings == () { [] } else { args.findings };

let designConcerns = if args == () || args.designConcerns == () { [] } else { args.designConcerns };

let apply = if args == () || args.apply == () { false } else { args.apply };

let file_concern_schema = #{
    "properties": #{ "bugId": #{ "type": "string" }, "filed": #{ "type": "boolean" }, "title": #{ "type": "string" } },
    "required": ["bugId", "title", "filed"],
    "type": "object",
};

let apply_findings_schema = #{
    "properties": #{
        "applied": #{ "items": #{ "type": "string" }, "type": "array" },
        "committed": #{ "type": "boolean" },
        "skipped": #{ "items": #{ "type": "string" }, "type": "array" },
    },
    "required": ["applied", "skipped", "committed"],
    "type": "object",
};

phase("File");

let filed_results = [];
for concern in designConcerns {
    let file_concern = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-review-file-design-bug.sh --plan \"" + plan + "\" --item \"" + concern.item + "\" --rationale \"" + concern.rationale + "\"'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
        label: "file:" + concern.item,
        phase: "File",
        capability_mode: "write",
        output_schema: file_concern_schema,
    });
    if !(file_concern == () || !file_concern.success || file_concern.output == ()) {
        filed_results.push(file_concern.output);
    }
}
let filed = #{ results: filed_results, count: filed_results.len() };

log("Filed " + filed.count + " design concern(s) as kind:bug entries.");

phase("Apply");

log("Apply requested: " + apply + ".");
if !apply {
    complete(#{ applied: "[]", committed: "false", designBugs: filed.results, skipped: "[]", status: "COMPLETE" });
}

let apply_findings = agent("You are completing a plan review for plan \"" + plan + "\", whose file is\n\"" + planFile + "\".\n\nFindings to apply (JSON — an EMPTY array means the caller already applied every finding\nbefore invoking this workflow, in which case skip the edit step entirely and return\napplied=[] and skipped=[]):\n" + findings + "\n\nStep 1 — the edit step. Apply each finding to the plan file. Skip any finding that\nrequires judgement the plan text alone cannot resolve, and list it in \"skipped\" rather\nthan guessing at it.\n\nStep 2 — sync to git-bug. Detect whether the plan is already registered:\n\n    eval \"$(harness exec plan-resolve.sh \"" + plan + "\")\"\n    # sets SOURCE (gitbug|file), PLAN_BUG_ID, PLAN_FILE\n\nIf SOURCE=gitbug, the plan is already in the store — reimport to sync its comments:\n\n    harness exec plan-reimport.sh --file \"" + planFile + "\"\n\nIf SOURCE=file, this is the initial import, and the index gains one additive row:\n\n    harness exec plan-import.sh import --file \"" + planFile + "\"\n    REPO=\"$(git rev-parse --show-toplevel)\"\n    if ! grep -qF \"" + plan + "\" \"$REPO/plans/INDEX.md\"; then\n      TITLE=$(grep -m1 '^# ' \"" + planFile + "\" | sed 's/^# //')\n      printf '| [" + plan + "](" + plan + ".md) | %s | — (pending) | in-progress | — |\\n' \"$TITLE\" >> \"$REPO/plans/INDEX.md\"\n      git diff --stat \"$REPO/plans/INDEX.md\"   # must show exactly 1 insertion\n    fi\n\nStep 3 — commit via /vcs:git-commit. Files: the plan file, plus plans/INDEX.md when a row\nwas added. Title the commit \"Plan " + plan + " — register reviewed plan (plan-review\npassed)\" when you applied findings in step 1, and \"plan-review: sync and commit\n" + plan + " (findings applied by caller)\" when the findings array was empty. In the body,\nlist the findings you applied (or note that they were pre-applied) and say whether the\nplan was newly imported or reimported.\n\nReturn the structured result.", #{
    label: "apply-sync-commit",
    phase: "Apply",
    capability_mode: "write",
    output_schema: apply_findings_schema,
});
if apply_findings == () || !apply_findings.success || apply_findings.output == () {
    complete(#{
        applied: "[]",
        committed: "false",
        designBugs: filed.results,
        skipped: "[]",
        status: "APPLY_ERROR",
    });
}

complete(#{
    applied: apply_findings.output.applied,
    committed: apply_findings.output.committed,
    designBugs: filed.results,
    skipped: apply_findings.output.skipped,
    status: "COMPLETE",
});
