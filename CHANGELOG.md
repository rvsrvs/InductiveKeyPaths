# Changelog

## [Unreleased]

---

## [Plan 1 — Phase 1] — 2026-07-08

### Context

**Plan series:** Plan 1 (Prism Protocol Layer).
**Phase goal:** Add `AnyCasePath<Root, Value>`, `Case<Value>`, `CaseKeyPath`, and `PartialCaseKeyPath` to `TypeFamilies`.

### Added

- `Sources/TypeFamilies/AnyCasePath.swift` — Type-erased runtime case path (embed + extract closure pair). `@dynamicMemberLookup` attribute omitted in Phase 1; it will be added alongside the required subscript in Phase 2.
- `Sources/TypeFamilies/CasePathTypes.swift` — `Case<Value>` phantom wrapper, `CaseKeyPath<Root, Value>` typealias (`KeyPath<Case<Root>, Case<Value>>`), and `PartialCaseKeyPath<Root>` typealias. `@dynamicMemberLookup` attribute likewise deferred to Phase 2 when its subscript is defined.

### Notes

- `CaseKeyPath` equality validation (Phase 1, Step 1e) deferred to Phase 2 Step 2f, as it requires `CasePathable` + `AllCasePaths` to form comparable key path expressions.
- `@dynamicMemberLookup` requires at least one `subscript(dynamicMember:)` method; both types will gain the attribute in Phase 2 together with their respective subscripts.

### Build

- Clean build ✓ — all existing targets and the two new TypeFamilies files compile without errors or warnings.
