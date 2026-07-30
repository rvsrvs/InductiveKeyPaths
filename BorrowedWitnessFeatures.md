# BorrowedWitness — Feature Coverage & Upgrade Plan — reclassified to the plan series

This document was a roadmap-in-disguise (a coverage table, a per-feature upgrade plan, and an
implementation order), not a reference doc. Its open upgrade items were reclassified into a queued
plan draft (Plan 3.6, Decision D3); that un-schedulable draft carried no valid plan label and was
retired by Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (Phase 5), so the
migration work-list is exactly the schedulable plans. The remaining open items (the by-design
`async` peer entry point plus the explicitly-unplanned init-factory / static-`StaticVTable` /
compiler-plugin-inheritance extensions) are recorded in the retired draft's git history and in the
Plan 3.6 Phase 4 CHANGELOG entry; re-file them as a scheduled plan via `/plan-create` when picked up.

Every catalogued feature except `async` (deferred by design) shipped in `0.2.10` (Plan 2.10) and
`0.3.1` (Plan 3.1). Kept as a stub so existing references resolve.
