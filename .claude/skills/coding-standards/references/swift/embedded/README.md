# `swift/embedded/` — Embedded Swift standards

The additional restrictions that apply when the project targets Embedded Swift: prohibited
type/runtime/type-system/advanced constructs and their Embedded-compatible replacements. These
are **mandatory** when Embedded is declared and **preferred practice** otherwise (see the
`SKILL.md` Step-1 capability detection).

Consult this subtree when editing a `.swift` source that compiles for an Embedded target, in
addition to `swift/core/`.

## Contents

| # | File | Covers |
|---|---|---|
| 01 | [`01-Overview.md`](01-Overview.md) | Environment target order, the compatibility principle, and the table of contents routing to each restriction chapter |
| 02 | [`02-TypeRestrictions.md`](02-TypeRestrictions.md) | Type-erased declarations, escaping closures, untyped throws, class instance creation |
| 03 | [`03-RuntimeRestrictions.md`](03-RuntimeRestrictions.md) | Reflection/runtime type inspection, Objective-C interop, dynamic features |
| 04 | [`04-TypeSystemRestrictions.md`](04-TypeSystemRestrictions.md) | Protocol existentials/type erasure, heap allocation, standard-library type and metatype restrictions |
| 05 | [`05-AdvancedRestrictions.md`](05-AdvancedRestrictions.md) | Unsafe pointer operations, concurrency/async patterns, Foundation and platform-specific types |

Files are numbered locally from `01` inside this subtree.
